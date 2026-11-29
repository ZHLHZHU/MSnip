import CoreGraphics
import Foundation

/// 原位翻译的译文底色块排版（纯函数，可单测）。
/// 译文比原文长、按原字号放不下时（典型是中译英），底色块先向右、再向下扩进旁边的空白处，
/// 而不是把字号压小、挤在原文那么窄的框里折成好几行。
/// 只扩进原图上是纯底色的地方，不压住其他段落、图片或控件；坐标为左上角原点的像素坐标。
public enum TranslationPatchLayout {
    /// - Parameters:
    ///   - rect: 原文段落的底色块
    ///   - bounds: 可用范围（选区图像，已留边）
    ///   - obstacles: 不能压住的区域（其他段落的底色块）
    ///   - step: 每次向外看的一条有多宽（像素），也是与旁边内容保留的间距
    ///   - isBlank: 这一条在原图上是否只有底色
    ///   - heightNeeded: 底色块宽度为给定值时，译文按目标字号排版需要的高度
    public static func grow(
        _ rect: CGRect,
        within bounds: CGRect,
        avoiding obstacles: [CGRect],
        step: CGFloat,
        isBlank: (CGRect) -> Bool,
        heightNeeded: (CGFloat) -> CGFloat
    ) -> CGRect {
        guard step > 0, heightNeeded(rect.width) > rect.height + 0.5 else { return rect }
        func isFree(_ strip: CGRect) -> Bool {
            bounds.insetBy(dx: -0.5, dy: -0.5).contains(strip)
                && !obstacles.contains { $0.intersection(strip).width > 0.5 && $0.intersection(strip).height > 0.5 }
                && isBlank(strip)
        }

        // 1) 向右一条一条地看，遇到内容、其他段落或边缘就停；碰到的是内容时退回一条，留出间距
        var right = rect.maxX
        while isFree(CGRect(x: right, y: rect.minY, width: step, height: rect.height)) { right += step }
        if right + step <= bounds.maxX + 0.5 { right = max(rect.maxX, right - step) }
        let maxWidth = right - rect.minX

        // 2) 最宽能放下时，取刚好放下的最窄宽度，尽量保持原段落的形状
        if heightNeeded(maxWidth) <= rect.height + 0.5 {
            var lo = rect.width, hi = maxWidth
            for _ in 0..<12 {
                let mid = (lo + hi) * 0.5
                if heightNeeded(mid) <= rect.height + 0.5 { hi = mid } else { lo = mid }
            }
            return CGRect(x: rect.minX, y: rect.minY, width: min(maxWidth, ceil(hi)), height: rect.height)
        }

        // 3) 最宽也放不下：用最宽，再向下扩到放得下为止
        let need = heightNeeded(maxWidth)
        var bottom = rect.maxY
        while bottom - rect.minY < need, isFree(CGRect(x: rect.minX, y: bottom, width: maxWidth, height: step)) { bottom += step }
        if bottom - rect.minY < need, bottom + step <= bounds.maxY + 0.5 { bottom = max(rect.maxY, bottom - step) }
        return CGRect(x: rect.minX, y: rect.minY, width: maxWidth, height: max(rect.height, min(need, bottom - rect.minY)))
    }
}
