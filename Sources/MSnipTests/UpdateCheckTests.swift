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

    // 5) 安装包资产解析与安全边界（架构匹配、可信下载地址、64 位 SHA-256 摘要）
    let armSha = String(repeating: "a", count: 64)
    let x64Sha = String(repeating: "b", count: 64)
    let withAssets = json([
        "tag_name": "v1.2.0",
        "html_url": "https://github.com/xy-tuoren/MSnip/releases/tag/v1.2.0",
        "assets": [
            [
                "name": "MSnip-v1.2.0-macOS-arm64.zip",
                "browser_download_url": "https://github.com/xy-tuoren/MSnip/releases/download/v1.2.0/MSnip-v1.2.0-macOS-arm64.zip",
                "digest": "sha256:\(armSha.uppercased())",
                "size": 1_555_975
            ],
            [
                "name": "MSnip-v1.2.0-macOS-x86_64.zip",
                "browser_download_url": "https://github.com/xy-tuoren/MSnip/releases/download/v1.2.0/MSnip-v1.2.0-macOS-x86_64.zip",
                "digest": "sha256:\(x64Sha)",
                "size": 1_844_198
            ]
        ]
    ])
    let parsedArm = UpdateCheck.parseLatestRelease(withAssets, arch: "arm64")
    check(parsedArm?.asset?.name == "MSnip-v1.2.0-macOS-arm64.zip" && parsedArm?.asset?.sha256 == armSha && parsedArm?.asset?.size == 1_555_975,
          "应按 arm64 匹配对应安装包并规范化小写 SHA-256")
    let parsedX64 = UpdateCheck.parseLatestRelease(withAssets, arch: "x86_64")
    check(parsedX64?.asset?.name == "MSnip-v1.2.0-macOS-x86_64.zip" && parsedX64?.asset?.sha256 == x64Sha,
          "应按 x86_64 匹配对应安装包")

    let badAssetHost = json([
        "tag_name": "v1.2.0",
        "assets": [[
            "name": "MSnip-v1.2.0-macOS-arm64.zip",
            "browser_download_url": "https://evil.example/MSnip-v1.2.0-macOS-arm64.zip",
            "digest": "sha256:\(armSha)"
        ]]
    ])
    check(UpdateCheck.parseLatestRelease(badAssetHost, arch: "arm64")?.asset == nil, "不可信主机的安装包下载链接必须被拒绝")

    let badDigest = json([
        "tag_name": "v1.2.0",
        "assets": [[
            "name": "MSnip-v1.2.0-macOS-arm64.zip",
            "browser_download_url": "https://github.com/xy-tuoren/MSnip/releases/download/v1.2.0/MSnip-v1.2.0-macOS-arm64.zip",
            "digest": "sha256:short"
        ]]
    ])
    check(UpdateCheck.parseLatestRelease(badDigest, arch: "arm64")?.asset == nil, "缺少合法 64 位 SHA-256 摘要时必须拒绝自动安装")

    // 6) 原地替换路径校验、Team ID 解析与 Mach-O 架构魔数校验
    check(UpdateCheck.isSelfReplaceable(bundlePath: "/Applications/MSnip.app"), "/Applications/MSnip.app 应允许原地替换")
    check(UpdateCheck.isSelfReplaceable(bundlePath: "/Users/xy/Applications/MSnip.app"), "用户目录 Applications 应允许原地替换")
    check(!UpdateCheck.isSelfReplaceable(bundlePath: "/private/var/folders/xx/AppTranslocation/123/d/MSnip.app"), "App Translocation 路径应拒绝原地替换")
    check(!UpdateCheck.isSelfReplaceable(bundlePath: "/Volumes/MSnip/MSnip.app"), "挂载卷路径应拒绝原地替换")
    check(!UpdateCheck.isSelfReplaceable(bundlePath: "/Users/xy/code/MSnip/.build/debug/MSnip"), "非 .app 开发二进制应拒绝原地替换")

    check(UpdateCheck.parseTeamIdentifier(codesignOutput: "Format=app bundle\nTeamIdentifier=ABC1234567\n") == "ABC1234567", "应提取 Developer ID TeamIdentifier")
    check(UpdateCheck.parseTeamIdentifier(codesignOutput: "Signature=adhoc\nTeamIdentifier=not set\n") == nil, "ad-hoc / 本地签名 not set 应返回 nil")
    check(UpdateCheck.isAdHocSigned(codesignOutput: "Format=app bundle\nSignature=adhoc\nTeamIdentifier=not set\n"), "应识别 ad-hoc 签名")
    check(!UpdateCheck.isAdHocSigned(codesignOutput: "Authority=Developer ID Application: Foo\nTeamIdentifier=ABC1234567\n"), "Developer ID 不应判为 ad-hoc")
    check(!UpdateCheck.isAdHocSigned(codesignOutput: "Authority=MSnip Local Signer\nTeamIdentifier=not set\n"), "本地证书签名不应判为 ad-hoc")
    check(UpdateCheck.parseAdHocCDHash(codesignOutput: "CDHash=22d4a9bd47046e551ae99cc63e613ef60d6d7933\nSignature=adhoc\n") == "22d4a9bd47046e551ae99cc63e613ef60d6d7933", "应提取 ad-hoc 二进制 CDHash")
    check(UpdateCheck.parseAdHocCDHash(codesignOutput: "CDHash=22d4a9bd47046e551ae99cc63e613ef60d6d7933\nAuthority=MSnip Local Signer\n") == nil, "非 ad-hoc 签名不得返回需重置的 CDHash")

    let armHeader = Data([0xCF, 0xFA, 0xED, 0xFE, 0x0C, 0x00, 0x00, 0x01])
    let x64Header = Data([0xCF, 0xFA, 0xED, 0xFE, 0x07, 0x00, 0x00, 0x01])
    check(UpdateCheck.matchesMachOArchitecture(headerData: armHeader, arch: "arm64"), "应识别 arm64 64 位 Mach-O 头")
    check(!UpdateCheck.matchesMachOArchitecture(headerData: x64Header, arch: "arm64"), "arm64 不应接受 x86_64 二进制")
    check(UpdateCheck.matchesMachOArchitecture(headerData: x64Header, arch: "x86_64"), "应识别 x86_64 64 位 Mach-O 头")
    check(!UpdateCheck.matchesMachOArchitecture(headerData: Data([0x00, 0x01]), arch: "arm64"), "截断数据应校验失败")
}
