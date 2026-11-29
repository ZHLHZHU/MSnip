import AppKit
import Foundation
import MSnipCore

/// 检查更新：每天最多向 GitHub 查询一次最新正式版。只读取公开的发布信息，请求里除 MSnip 版本号（User-Agent）外不带任何数据；
/// 有新版本时在状态栏菜单顶部显示入口，并对每个新版本弹一次通知。开发构建（读不到版本号）不联网。
@MainActor
final class UpdateChecker {
    enum Outcome {
        case upToDate
        case available(ReleaseInfo)
        case failed
    }

    /// 已知可用的新版本（启动时从上次检查结果恢复）；变化时回调 onAvailabilityChanged 刷新菜单
    private(set) var available: ReleaseInfo?
    var isAutoCheckEnabled: () -> Bool = { true }
    /// 截图、长截图或录屏进行中时返回 false：先不弹通知，稍后再试
    var canNotifyNow: () -> Bool = { true }
    var onAvailabilityChanged: (() -> Void)?

    let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    private let defaults = UserDefaults.standard
    private var scheduler: NSBackgroundActivityScheduler?
    private var isChecking = false
    private var pendingCompletions: [(Outcome) -> Void] = []

    private enum Key {
        static let lastCheck = "MSnipUpdateLastCheck"
        static let latestVersion = "MSnipUpdateLatestVersion"
        static let latestPage = "MSnipUpdateLatestPage"
        static let notifiedVersion = "MSnipUpdateNotifiedVersion"
    }

    /// 用 Homebrew 安装的，更新时提示 `brew upgrade` 而不是让用户手动下载覆盖
    static var installedViaHomebrew: Bool {
        ["/opt/homebrew/Caskroom/msnip", "/usr/local/Caskroom/msnip"].contains { FileManager.default.fileExists(atPath: $0) }
    }
    static let homebrewUpgradeCommand = "brew upgrade --cask msnip"

    func start() {
        guard currentVersion != nil, scheduler == nil else { return }
        restoreLastResult()
        // 开机自启时网络可能还没就绪：启动 1 分钟后再补一次到期检查
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in self?.checkIfDue() }
        // 长时间不退出时交给系统在合适的时机（联网、非低电量）每天唤醒一次，不自建常驻定时器
        let s = NSBackgroundActivityScheduler(identifier: "top.xy.msnip.update-check")
        s.repeats = true
        s.interval = UpdateCheck.checkInterval
        s.tolerance = 2 * 3600
        s.qualityOfService = .utility
        s.schedule { [weak self] completion in
            completion(.finished)
            Task { @MainActor in self?.checkIfDue() }
        }
        scheduler = s
    }

    /// 自动检查：开关打开且距上次成功检查满 24 小时才真正发请求
    func checkIfDue() {
        guard currentVersion != nil, isAutoCheckEnabled(),
              UpdateCheck.isDue(lastCheck: defaults.object(forKey: Key.lastCheck) as? Date, now: Date()) else { return }
        check(userInitiated: false)
    }

    func check(userInitiated: Bool, completion: ((Outcome) -> Void)? = nil) {
        if let completion { pendingCompletions.append(completion) }
        guard !isChecking else { return }
        guard let currentVersion else { finish(.failed, userInitiated: userInitiated); return }
        isChecking = true

        var request = URLRequest(url: UpdateCheck.latestReleaseAPI, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("MSnip/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        let session = URLSession(configuration: .ephemeral)
        Task { @MainActor [weak self] in
            var outcome = Outcome.failed
            do {
                let (data, response) = try await session.data(for: request)
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                if status == 200, let release = UpdateCheck.parseLatestRelease(data) {
                    outcome = UpdateCheck.isNewer(release, than: currentVersion) ? .available(release) : .upToDate
                    MSnipLog.info(.app, "Update check: latest=\(release.version) installed=\(currentVersion)")
                } else if status == 404 {
                    outcome = .upToDate // 仓库还没有正式发布
                } else {
                    MSnipLog.warning(.app, "Update check failed: HTTP \(status)")
                }
            } catch {
                MSnipLog.warning(.app, "Update check failed: URLError \((error as? URLError)?.code.rawValue ?? -1)")
            }
            session.finishTasksAndInvalidate()
            self?.finish(outcome, userInitiated: userInitiated)
        }
    }

    private func finish(_ outcome: Outcome, userInitiated: Bool) {
        isChecking = false
        switch outcome {
        case .available(let release):
            defaults.set(Date(), forKey: Key.lastCheck)
            defaults.set(release.version.description, forKey: Key.latestVersion)
            defaults.set(release.pageURL.absoluteString, forKey: Key.latestPage)
            setAvailable(release)
            // 手动检查时由调用方给出结果提示，并视为已经通知过这个版本
            if userInitiated { defaults.set(release.version.description, forKey: Key.notifiedVersion) } else { notifyIfNeeded(retries: 6) }
        case .upToDate:
            defaults.set(Date(), forKey: Key.lastCheck)
            defaults.removeObject(forKey: Key.latestVersion)
            defaults.removeObject(forKey: Key.latestPage)
            setAvailable(nil)
        case .failed:
            break // 不记录检查时间：下次启动或系统下次唤醒时重试
        }
        let completions = pendingCompletions
        pendingCompletions = []
        completions.forEach { $0(outcome) }
    }

    private func restoreLastResult() {
        guard let raw = defaults.string(forKey: Key.latestVersion), let version = AppVersion(raw) else { return }
        let page = defaults.string(forKey: Key.latestPage).flatMap(URL.init(string:)).flatMap { UpdateCheck.isTrustedReleasePage($0) ? $0 : nil }
        let release = ReleaseInfo(version: version, pageURL: page ?? UpdateCheck.releasesPage)
        if UpdateCheck.isNewer(release, than: currentVersion) {
            setAvailable(release)
        } else {
            defaults.removeObject(forKey: Key.latestVersion) // 已经装上这个版本或更新的版本了
            defaults.removeObject(forKey: Key.latestPage)
        }
    }

    private func setAvailable(_ release: ReleaseInfo?) {
        guard release != available else { return }
        available = release
        onAvailabilityChanged?()
    }

    /// 每个新版本只通知一次；正在截图或录屏时每 5 分钟再试，最多试 6 次，之后只保留菜单入口
    private func notifyIfNeeded(retries: Int) {
        guard isAutoCheckEnabled(), let release = available,
              defaults.string(forKey: Key.notifiedVersion) != release.version.description else { return }
        guard canNotifyNow() else {
            if retries > 0 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 300) { [weak self] in self?.notifyIfNeeded(retries: retries - 1) }
            }
            return
        }
        defaults.set(release.version.description, forKey: Key.notifiedVersion)
        ToastHUD.show(message: L("MSnip %@ 已发布", release.version.description),
                      subtitle: L("当前版本 %@", currentVersion ?? "-"),
                      actionTitle: L("查看更新 ›")) { [weak self] in self?.openReleasePage() }
    }

    /// 打开发布页；Homebrew 安装的同时把升级命令复制到剪贴板
    func openReleasePage() {
        if Self.installedViaHomebrew {
            ClipboardAndSave.copyText(Self.homebrewUpgradeCommand)
            ToastHUD.show(message: L("已复制更新命令，粘贴到终端运行"), subtitle: Self.homebrewUpgradeCommand)
        }
        NSWorkspace.shared.open(available?.pageURL ?? UpdateCheck.releasesPage)
    }
}
