import Foundation
import MSnipCore

/// 检查更新：版本号解析与比较、GitHub 发布信息解析（含不可信链接与预发布过滤）、检查间隔
func testUpdateCheck() {
    // 1) 版本号：允许 v 前缀，缺的段补 0，逐段按数字而不是按字符串比较
    check(AppVersion("v1.2.0")?.description == "1.2.0" && AppVersion("1.2")?.components == [1, 2], "应解析 v 前缀与两段版本号")
    check(AppVersion("1.2") == AppVersion("1.2.0"), "1.2 与 1.2.0 应视为同一版本")
    check(AppVersion("1.10.0")! > AppVersion("1.9.9")!, "1.10.0 应比 1.9.9 新（按数字而非字符串比较）")
    check(AppVersion("2.0")! > AppVersion("1.99.99")! && AppVersion("1.1.1")! > AppVersion("1.1")!, "主版本与补丁号比较应正确")
    for bad in ["", "v", "1.x", "1.2.0-beta", "+1.0", "1..2", "1.2.3.4.5", "nightly"] {
        check(AppVersion(bad) == nil, "不规范的版本号应解析失败: '\(bad)'")
    }

    // 2) GitHub releases/latest 响应
    func json(_ obj: [String: Any]) -> Data { try! JSONSerialization.data(withJSONObject: obj) }
    let ok = UpdateCheck.parseLatestRelease(json([
        "tag_name": "v1.2.0", "html_url": "https://github.com/xy-tuoren/MSnip/releases/tag/v1.2.0",
        "draft": false, "prerelease": false
    ]))
    check(ok?.version == AppVersion("1.2.0") && ok?.pageURL.absoluteString == "https://github.com/xy-tuoren/MSnip/releases/tag/v1.2.0",
          "正式版应解析出版本号与本仓库发布页")
    check(UpdateCheck.parseLatestRelease(json(["tag_name": "v1.3.0", "prerelease": true])) == nil, "预发布版不应提醒")
    check(UpdateCheck.parseLatestRelease(json(["tag_name": "v1.3.0", "draft": true])) == nil, "草稿不应提醒")
    check(UpdateCheck.parseLatestRelease(json(["tag_name": "nightly"])) == nil, "不规范的标签不应提醒")
    check(UpdateCheck.parseLatestRelease(Data("not json".utf8)) == nil && UpdateCheck.parseLatestRelease(json(["name": "x"])) == nil,
          "无法解析或缺少 tag_name 时应返回 nil")
    for untrusted in ["https://evil.example/xy-tuoren/MSnip/releases/tag/v9", "http://github.com/xy-tuoren/MSnip/releases/tag/v9",
                      "https://github.com/someone/MSnip/releases/tag/v9", "javascript:alert(1)"] {
        let r = UpdateCheck.parseLatestRelease(json(["tag_name": "v9.0.0", "html_url": untrusted]))
        check(r?.pageURL == UpdateCheck.releasesPage, "不可信的发布页链接应改用固定的最新发布页: \(untrusted)")
    }

    // 3) 是否比当前版本新：开发构建（读不到版本号）一律不提醒
    let release = ReleaseInfo(version: AppVersion("1.2.0")!, pageURL: UpdateCheck.releasesPage)
    check(UpdateCheck.isNewer(release, than: "1.1.0") && !UpdateCheck.isNewer(release, than: "1.2"), "只有更新的版本才提醒")
    check(!UpdateCheck.isNewer(release, than: "1.3.0") && !UpdateCheck.isNewer(release, than: nil) && !UpdateCheck.isNewer(release, than: "dev"),
          "已是更新版本或开发构建时不应提醒")

    // 4) 检查间隔：从没查过或满 24 小时才查，系统时间回拨时立即重查
    let now = Date()
    check(UpdateCheck.isDue(lastCheck: nil, now: now), "从没检查过应立即检查")
    check(!UpdateCheck.isDue(lastCheck: now.addingTimeInterval(-3600), now: now), "1 小时前刚查过不应再查")
    check(UpdateCheck.isDue(lastCheck: now.addingTimeInterval(-25 * 3600), now: now), "超过 24 小时应再查")
    check(UpdateCheck.isDue(lastCheck: now.addingTimeInterval(3600), now: now), "上次检查时间在未来（时间回拨）应立即检查")
}
