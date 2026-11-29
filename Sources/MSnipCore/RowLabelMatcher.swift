import CoreGraphics
import Foundation

/// 设置页「行标签 → 控件」配对（纯几何，可单测）：开关、下拉、滑块、输入框本身没有文字，
/// 旁白要读出名称，就得从同一行左侧找到那条说明文字。
public enum RowLabelMatcher {
    public struct Candidate: Sendable, Equatable {
        public let frame: CGRect
        public let fontSize: CGFloat
        public init(frame: CGRect, fontSize: CGFloat) {
            self.frame = frame
            self.fontSize = fontSize
        }
    }

    /// 在控件左侧、与控件在竖直方向有重叠（上下各放宽 `slack`）的标签里选一个：
    /// 字号大的优先（主标题胜过副标题与单位小字），再取中线最接近、离控件最近的。
    /// 所有坐标须在同一坐标系；没有合适的标签时返回 nil。
    public static func bestLabel(for control: CGRect, among candidates: [Candidate], slack: CGFloat = 6, maxGap: CGFloat = 900) -> Int? {
        let band = control.insetBy(dx: 0, dy: -slack)
        let hits = candidates.indices.filter { i in
            let f = candidates[i].frame
            return f.width > 0 && f.height > 0
                && f.maxX <= control.minX + 4
                && control.minX - f.maxX <= maxGap
                && f.minY < band.maxY && f.maxY > band.minY
        }
        return hits.min { a, b in
            let fa = candidates[a], fb = candidates[b]
            if abs(fa.fontSize - fb.fontSize) > 0.25 { return fa.fontSize > fb.fontSize }
            let da = abs(fa.frame.midY - control.midY), db = abs(fb.frame.midY - control.midY)
            if abs(da - db) > 0.5 { return da < db }
            return control.minX - fa.frame.maxX < control.minX - fb.frame.maxX
        }
    }
}
