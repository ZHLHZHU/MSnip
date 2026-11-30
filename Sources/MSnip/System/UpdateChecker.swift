import AppKit
import Foundation
import MSnipCore

/// 检查更新：每次打开设置面板（或点击设置窗左上角版本号）时向 GitHub 查询最新正式版；平时后台不主动联网。
/// 只读取公开的发布信息，请求里除 MSnip 版本号（User-Agent）外不带任何数据；开发构建（读不到版本号）不联网。
@MainActor
final class UpdateChecker {
    enum Outcome {
        case upToDate
        case available(ReleaseInfo)
        case failed
    }

    /// 已知可用的新版本（启动时从上次检查结果恢复）；变化时回调 onAvailabilityChanged 同步菜单与设置窗顶栏
    private(set) var available: ReleaseInfo?
    var onAvailabilityChanged: (() -> Void)?

    let currentVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    private let defaults = UserDefaults.standard
    private var isChecking = false
    private var pendingCompletions: [(Outcome) -> Void] = []

    private enum Key {
        static let latestVersion = "MSnipUpdateLatestVersion"
        static let latestPage = "MSnipUpdateLatestPage"
        static let etag = "MSnipUpdateETag"
    }

    /// 用 Homebrew 安装的，更新时提示 `brew upgrade` 而不是让用户手动下载覆盖
    static var installedViaHomebrew: Bool {
        ["/opt/homebrew/Caskroom/msnip", "/usr/local/Caskroom/msnip"].contains { FileManager.default.fileExists(atPath: $0) }
    }
    static let homebrewUpgradeCommand = "brew upgrade --cask msnip"

    func start() {
        guard currentVersion != nil else { return }
        restoreLastResult()
    }

    /// 打开设置面板时静默检查一次；无弹窗打扰，发现新版本后直接点亮设置窗左上角版本胶囊与菜单入口
    func checkSilently() {
        guard currentVersion != nil else { return }
        check(userInitiated: false)
    }

    func check(userInitiated: Bool, completion: ((Outcome) -> Void)? = nil) {
        if let completion { pendingCompletions.append(completion) }
        guard !isChecking else { return }
        guard let currentVersion else { finish(.failed); return }
        isChecking = true

        var request = URLRequest(url: UpdateCheck.latestReleaseAPI, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.setValue("MSnip/\(currentVersion)", forHTTPHeaderField: "User-Agent")
        let cached = cachedRelease()
        if cached != nil, let etag = defaults.string(forKey: Key.etag), !etag.isEmpty {
            request.setValue(etag, forHTTPHeaderField: "If-None-Match")
        }
        let session = URLSession(configuration: .ephemeral)
        Task { @MainActor [weak self] in
            var outcome = Outcome.failed
            var parsedRelease: ReleaseInfo?
            var newETag: String?
            var clearCache = false
            do {
                let (data, response) = try await session.data(for: request)
                let http = response as? HTTPURLResponse
                let status = http?.statusCode ?? 0
                if status == 304, let cached {
                    outcome = UpdateCheck.isNewer(cached, than: currentVersion) ? .available(cached) : .upToDate
                } else if status == 200, let release = UpdateCheck.parseLatestRelease(data) {
                    parsedRelease = release
                    newETag = http?.value(forHTTPHeaderField: "ETag")
                    outcome = UpdateCheck.isNewer(release, than: currentVersion) ? .available(release) : .upToDate
                    MSnipLog.info(.app, "Update check: latest=\(release.version) installed=\(currentVersion)")
                } else if status == 404 {
                    clearCache = true
                    outcome = .upToDate // 仓库还没有正式发布
                } else {
                    MSnipLog.warning(.app, "Update check failed: HTTP \(status)")
                }
            } catch {
                MSnipLog.warning(.app, "Update check failed: URLError \((error as? URLError)?.code.rawValue ?? -1)")
            }
            session.finishTasksAndInvalidate()
            self?.finish(outcome, parsedRelease: parsedRelease, newETag: newETag, clearCache: clearCache)
        }
    }

    private func finish(_ outcome: Outcome, parsedRelease: ReleaseInfo? = nil, newETag: String? = nil, clearCache: Bool = false) {
        isChecking = false
        if clearCache {
            defaults.removeObject(forKey: Key.latestVersion)
            defaults.removeObject(forKey: Key.latestPage)
            defaults.removeObject(forKey: Key.etag)
        } else if let parsedRelease {
            defaults.set(parsedRelease.version.description, forKey: Key.latestVersion)
            defaults.set(parsedRelease.pageURL.absoluteString, forKey: Key.latestPage)
            if let newETag, !newETag.isEmpty {
                defaults.set(newETag, forKey: Key.etag)
            } else {
                defaults.removeObject(forKey: Key.etag)
            }
        }
        switch outcome {
        case .available(let release):
            setAvailable(release)
        case .upToDate:
            setAvailable(nil)
        case .failed:
            break
        }
        let completions = pendingCompletions
        pendingCompletions = []
        completions.forEach { $0(outcome) }
    }

    private func cachedRelease() -> ReleaseInfo? {
        guard let raw = defaults.string(forKey: Key.latestVersion), let version = AppVersion(raw) else { return nil }
        let page = defaults.string(forKey: Key.latestPage).flatMap(URL.init(string:)).flatMap { UpdateCheck.isTrustedReleasePage($0) ? $0 : nil }
        return ReleaseInfo(version: version, pageURL: page ?? UpdateCheck.releasesPage)
    }

    private func restoreLastResult() {
        guard let release = cachedRelease() else { return }
        setAvailable(UpdateCheck.isNewer(release, than: currentVersion) ? release : nil)
    }

    private func setAvailable(_ release: ReleaseInfo?) {
        guard release != available else { return }
        available = release
        onAvailabilityChanged?()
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
