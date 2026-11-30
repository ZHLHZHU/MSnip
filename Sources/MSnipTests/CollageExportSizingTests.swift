import CoreGraphics
import Foundation
import MSnipCore

/// 拼图导出缩放：宽高等比缩放、倍数范围、超大输出的上限，以及旧配置兼容
func testCollageExportSizing() {
    // 1) 等比缩放：宽高同一倍数；1× 与未设置保持原尺寸
    check(CollageExportSizing.scaledSize(width: 3172, height: 547, scale: 0.5) == (1586, 274), "0.5× 时宽高都减半（四舍五入）")
    check(CollageExportSizing.scaledSize(width: 3172, height: 547, scale: 2) == (6344, 1094), "2× 时宽高都翻倍")
    check(CollageExportSizing.scaledSize(width: 3172, height: 547, scale: 1) == (3172, 547), "1× 保持原尺寸")
    check(CollageExportSizing.scaledSize(width: 3172, height: 547, scale: nil) == (3172, 547), "未设置时按 1× 处理")
    check(CollageExportSizing.quickScales == [0.5, 1, 2], "快捷倍数为 0.5× / 1× / 2×")

    // 2) 倍数限制在 0.25–2；放大后最长边不超过 16384 像素
    check(CollageExportSizing.scaledSize(width: 1000, height: 400, scale: 0.1) == (250, 100), "低于 0.25× 按 0.25× 处理")
    check(CollageExportSizing.scaledSize(width: 1000, height: 400, scale: 5) == (2000, 800), "高于 2× 按 2× 处理")
    let huge = CollageExportSizing.scaledSize(width: 12_000, height: 3000, scale: 2)
    check(huge.width == 16_384 && huge.height == 4096, "放大超大图时最长边封顶 16384，仍保持比例，实际 \(huge)")
    check(CollageOptions(exportScale: 9).exportScale == 2 && CollageOptions(exportScale: 0.01).exportScale == 0.25, "保存的倍数也会被限制在 0.25–2")

    // 3) 实际重采样：输出尺寸与计算一致；1× 时返回同一张图，不重新绘制
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(data: nil, width: 400, height: 100, bitsPerComponent: 8, bytesPerRow: 0, space: cs,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.setFillColor(CGColor(srgbRed: 0.2, green: 0.4, blue: 0.8, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 400, height: 100))
    let img = ctx.makeImage()!
    let half = CollageExportSizing.resized(img, scale: 0.5), double = CollageExportSizing.resized(img, scale: 2)
    check(half.width == 200 && half.height == 50, "0.5× 重采样后为 200 × 50，实际 \(half.width) × \(half.height)")
    check(double.width == 800 && double.height == 200, "2× 重采样后为 800 × 200，实际 \(double.width) × \(double.height)")
    check(CollageExportSizing.resized(img, scale: 1) === img, "1× 时原样返回")

    // 4) 旧配置里没有 exportScale 也能读出来（按 1×）；新配置能往返
    var legacy = (try? JSONSerialization.jsonObject(with: JSONEncoder().encode(CollageOptions()))) as? [String: Any] ?? [:]
    legacy.removeValue(forKey: "exportScale")
    let decoded = try? JSONDecoder().decode(CollageOptions.self, from: JSONSerialization.data(withJSONObject: legacy))
    check(decoded != nil && decoded?.exportScale == nil, "旧版拼图配置能读取，导出按 1×")
    let roundTrip = try? JSONDecoder().decode(CollageOptions.self, from: JSONEncoder().encode(CollageOptions(exportScale: 0.5)))
    check(roundTrip?.exportScale == 0.5, "导出倍数会随配置保存")
}
