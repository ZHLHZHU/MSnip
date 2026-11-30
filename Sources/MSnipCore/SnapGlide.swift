import CoreGraphics
import Foundation

/// 自动吸附高亮框的切换过渡（纯函数，可单测）。
/// 只影响画面上的框：点击、尺寸标注与截取始终用真实目标框，过渡结束时一定精确落在目标边界上。
public enum SnapGlide {
    public enum Kind: Sendable {
        /// 鼠标移到同一窗口里的另一个目标
        case hover
        /// 滚轮或 `[` `]` 切换层级（控件 ↔ 区域 ↔ 窗口 ↔ 全屏），放大缩小本身就是要表达的变化
        case tierChange
    }

    /// 过渡时长；返回 nil 表示直接到位。
    /// 悬停切换在移动过远（超过约半屏）或面积相差 64 倍以上（如从按钮直接到整个窗口）时不播：飞过去的框反而难跟。
    /// 时长 70–120 ms，随移动距离略增，固定时长内一定到位，没有指数衰减那种末段拖尾。
    public static func duration(from: CGRect, to: CGRect, kind: Kind, reduceMotion: Bool) -> TimeInterval? {
        guard !reduceMotion, !from.isEmpty, !to.isEmpty else { return nil }
        let travel = max(abs(to.minX - from.minX), abs(to.minY - from.minY),
                         abs(to.maxX - from.maxX), abs(to.maxY - from.maxY))
        guard travel >= 1.5 else { return nil }
        if kind == .hover {
            let ratio = (to.width * to.height) / max(1, from.width * from.height)
            guard travel <= 720, ratio <= 64, ratio >= 1.0 / 64 else { return nil }
        }
        return min(0.12, 0.07 + Double(travel) * 0.0001)
    }

    /// 过渡中第 `progress`（0…1）处的框：四条边各自按三次缓出从起点移向目标，前段快、末段平稳停住
    public static func frame(from: CGRect, to: CGRect, progress: Double) -> CGRect {
        guard progress < 1 else { return to }
        let p = max(0, progress)
        let e = CGFloat(1 - pow(1 - p, 3))
        func lerp(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * e }
        let minX = lerp(from.minX, to.minX), minY = lerp(from.minY, to.minY)
        let maxX = lerp(from.maxX, to.maxX), maxY = lerp(from.maxY, to.maxY)
        return CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
    }
}
