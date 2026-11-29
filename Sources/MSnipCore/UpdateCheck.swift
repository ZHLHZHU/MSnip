import Foundation

/// 应用版本号（`1.2.0`、`v1.2`）：逐段按数字比较，缺的段视为 0（`1.2` 与 `1.2.0` 相等）。
/// 只接受纯数字段，`1.2.0-beta` 这类预发布写法解析失败，因此不会触发更新提醒。
public struct AppVersion: Comparable, Sendable, CustomStringConvertible {
    public let components: [Int]

    public init?(_ text: String) {
        var s = Substring(text.trimmingCharacters(in: .whitespaces))
        if s.first == "v" || s.first == "V" { s = s.dropFirst() }
        let parts = s.split(separator: ".", omittingEmptySubsequences: false)
        guard (1...4).contains(parts.count) else { return nil }
        var comps: [Int] = []
        for part in parts {
            guard !part.isEmpty, part.count <= 6, part.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(part) else { return nil }
            comps.append(n)
        }
        components = comps
    }

    public var description: String { components.map(String.init).joined(separator: ".") }

    private func padded(to count: Int) -> [Int] { components + Array(repeating: 0, count: max(0, count - components.count)) }

    public static func == (a: AppVersion, b: AppVersion) -> Bool {
        let n = max(a.components.count, b.components.count)
        return a.padded(to: n) == b.padded(to: n)
    }

    public static func < (a: AppVersion, b: AppVersion) -> Bool {
        let n = max(a.components.count, b.components.count)
        return a.padded(to: n).lexicographicallyPrecedes(b.padded(to: n))
    }
}

/// GitHub 上的一个正式发布版本
public struct ReleaseInfo: Equatable, Sendable {
    public let version: AppVersion
    public let pageURL: URL

    public init(version: AppVersion, pageURL: URL) {
        self.version = version
        self.pageURL = pageURL
    }
}

/// 检查更新的纯逻辑：解析 GitHub `releases/latest` 响应、比较版本、判断是否到了检查时间（零网络与全局状态，可单测）
public enum UpdateCheck {
    public static let latestReleaseAPI = URL(string: "https://api.github.com/repos/xy-tuoren/MSnip/releases/latest")!
    public static let releasesPage = URL(string: "https://github.com/xy-tuoren/MSnip/releases/latest")!
    public static let checkInterval: TimeInterval = 24 * 3600

    /// 解析 `releases/latest` 的 JSON；草稿、预发布或版本号不规范时返回 nil。
    /// 发布页地址只接受本仓库在 github.com 下的 https 链接，否则改用固定的最新发布页，绝不打开响应里的任意网址。
    public static func parseLatestRelease(_ data: Data) -> ReleaseInfo? {
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let tag = obj["tag_name"] as? String,
              let version = AppVersion(tag),
              obj["draft"] as? Bool != true,
              obj["prerelease"] as? Bool != true else { return nil }
        var page = releasesPage
        if let raw = obj["html_url"] as? String, let url = URL(string: raw), isTrustedReleasePage(url) { page = url }
        return ReleaseInfo(version: version, pageURL: page)
    }

    public static func isTrustedReleasePage(_ url: URL) -> Bool {
        url.scheme == "https" && url.host == "github.com" && url.path.hasPrefix("/xy-tuoren/MSnip/releases/")
    }

    /// 距上次成功检查满 24 小时才再查；从没查过，或系统时间被往回调过（上次时间在未来）时立即检查
    public static func isDue(lastCheck: Date?, now: Date) -> Bool {
        guard let lastCheck else { return true }
        let elapsed = now.timeIntervalSince(lastCheck)
        return elapsed >= checkInterval || elapsed < 0
    }

    /// 只有比当前版本新的正式版才提醒；当前版本号读不出来（开发构建）时一律不提醒
    public static func isNewer(_ release: ReleaseInfo, than current: String?) -> Bool {
        guard let current, let installed = AppVersion(current) else { return false }
        return release.version > installed
    }
}
