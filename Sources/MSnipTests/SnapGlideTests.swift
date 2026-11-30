import CoreGraphics
import Foundation
import MSnipCore

/// 吸附高亮框过渡：何时播、播多久、每一帧的框，以及结束时必须精确落在真实边界上
func testSnapGlide() {
    let a = CGRect(x: 100, y: 100, width: 90, height: 30)      // 按钮 A
    let b = CGRect(x: 200, y: 100, width: 90, height: 30)      // 相邻按钮 B
    let panel = CGRect(x: 80, y: 80, width: 420, height: 300)  // 所在面板
    let window = CGRect(x: 0, y: 0, width: 1400, height: 900)  // 整个窗口

    // 1) 何时播：相邻控件、按钮到面板播；减弱动态效果、几乎不动、移动过远、面积差距过大不播
    let hoverAB = SnapGlide.duration(from: a, to: b, kind: .hover, reduceMotion: false)
    check(hoverAB.map { $0 >= 0.07 && $0 <= 0.12 } == true, "相邻按钮之间应有 70–120 ms 的过渡，实际 \(String(describing: hoverAB))")
    check(SnapGlide.duration(from: a, to: panel, kind: .hover, reduceMotion: false) != nil, "从按钮到所在面板应有过渡")
    check(SnapGlide.duration(from: a, to: b, kind: .hover, reduceMotion: true) == nil, "打开「减弱动态效果」后不播过渡")
    check(SnapGlide.duration(from: a, to: a.offsetBy(dx: 1, dy: 0), kind: .hover, reduceMotion: false) == nil, "只差 1 点时直接到位")
    check(SnapGlide.duration(from: a, to: a.offsetBy(dx: 900, dy: 0), kind: .hover, reduceMotion: false) == nil, "悬停时移动超过半屏直接到位")
    check(SnapGlide.duration(from: a, to: window, kind: .hover, reduceMotion: false) == nil, "悬停时从按钮直接到整个窗口不播过渡")
    check(SnapGlide.duration(from: a, to: window, kind: .tierChange, reduceMotion: false) != nil, "滚轮切层放大到窗口时保留过渡")
    check(SnapGlide.duration(from: .zero, to: a, kind: .hover, reduceMotion: false) == nil, "没有起点框时直接到位")

    // 2) 时长随距离略增，但有上限
    let near = SnapGlide.duration(from: a, to: b, kind: .hover, reduceMotion: false) ?? 0
    let far = SnapGlide.duration(from: a, to: a.offsetBy(dx: 600, dy: 0), kind: .hover, reduceMotion: false) ?? 0
    check(near < far && far <= 0.12, "移动越远过渡略长，且不超过 120 ms（近 \(near)，远 \(far)）")

    // 3) 每一帧：起点、终点精确；中途单调前进且前段快（缓出）
    check(SnapGlide.frame(from: a, to: b, progress: 0) == a, "进度 0 时就是起点框")
    check(SnapGlide.frame(from: a, to: b, progress: 1) == b && SnapGlide.frame(from: a, to: b, progress: 1.3) == b,
          "进度到 1（含超出）时精确落在目标框上")
    let xs = stride(from: 0.0, through: 1.0, by: 0.1).map { SnapGlide.frame(from: a, to: b, progress: $0).minX }
    check(zip(xs, xs.dropFirst()).allSatisfy { $0.0 <= $0.1 }, "过渡中左边单调移向目标，不来回晃")
    check(SnapGlide.frame(from: a, to: b, progress: 0.5).minX - a.minX > (b.minX - a.minX) * 0.8, "缓出：一半时间已走完八成以上的距离")
    let mid = SnapGlide.frame(from: a, to: panel, progress: 0.4)
    check(mid.contains(a) && panel.contains(mid), "从按钮放大到面板时，中间每一帧都介于两者之间")
}
