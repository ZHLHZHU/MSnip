import CoreGraphics

extension VisualDetector {
    /// 窄高面板的长边独立探测。普通射线只收最近的 16 条边，一个有多排按钮的面板可能两端都排不进去。
    /// 从光标所在行沿长竖边跟到两端，仅在端点附近找横向封口。贯穿竖边的工具栏分隔线不是面板端点。
    public static func enclosingPanel(at point: CGPoint, within bounds: CGRect, sampler: PixelSampler, scale: CGFloat,
                                      semanticFrames: [CGRect] = []) -> CGRect? {
        guard scale > 0, bounds.contains(point), bounds.height >= 160, bounds.width >= 96 else { return nil }
        let probe = PanelFrameProbe(bounds: bounds, sampler: sampler, scale: scale)
        // 内嵌网页/弹出面板的页眉和宿主同色时，采用系统给的上下界；窗口内部仍须有可见侧边。
        let panes = semanticFrames.filter {
            $0.contains(point) && bounds.contains($0) && isPanelShape($0) && $0.width <= bounds.width * 0.75
        }.compactSorted { $0.width * $0.height < $1.width * $1.height }
        var panel = probe.frame(at: point)
        for pane in panes where probe.hasVisibleSides(pane) {
            guard let current = panel else { panel = pane; continue }
            let sameColumn = abs(pane.minX - current.minX) <= 3 && abs(pane.maxX - current.maxX) <= 3
            // 同一列的网页有时只报告聊天区；取包住该分区的完整外框。独立的嵌套面板仍取内层。
            if sameColumn ? pane.insetBy(dx: -2, dy: -2).contains(current) : current.insetBy(dx: -2, dy: -2).contains(pane) {
                panel = pane
            }
        }
        return panel
    }

    public static func isPanelShape(_ rect: CGRect) -> Bool {
        rect.width >= 96 && rect.height >= 160 && rect.height >= rect.width * 1.5
    }
}

private struct PanelFrameProbe {
    let sampler: PixelSampler
    let scale: CGFloat
    // 像素边界为半开区间，最右/最下可以等于位图宽高，贴边面板不会少选一像素。
    let x0: Int, x1: Int, y0: Int, y1: Int
    let step: Int, corner: Int
    static let minContrast = 5 // 长边和两端都通过连续性校验后，才接受浅底色之间的弱边界。

    init(bounds: CGRect, sampler: PixelSampler, scale: CGFloat) {
        self.sampler = sampler
        self.scale = scale
        x0 = max(0, Int((bounds.minX * scale).rounded()))
        x1 = min(sampler.width, Int((bounds.maxX * scale).rounded()))
        y0 = max(0, Int((bounds.minY * scale).rounded()))
        y1 = min(sampler.height, Int((bounds.maxY * scale).rounded()))
        step = max(1, Int((8 * scale).rounded()))
        corner = max(1, Int((22 * scale).rounded())) + step
    }

    private struct Side {
        let x: Int
        /// 采到连续竖边的首末行。窗口外框由系统提供，不参与估计横向封口的位置。
        let span: ClosedRange<Int>?
    }

    func hasVisibleSides(_ rect: CGRect) -> Bool {
        let left = Int((rect.minX * scale).rounded()), right = Int((rect.maxX * scale).rounded())
        let top = Int(((rect.minY + rect.height / 3) * scale).rounded())
        let bottom = Int(((rect.maxY - rect.height / 3) * scale).rounded())
        let tolerance = Int((3 * scale).rounded())
        let innerSides = [left, right].filter { $0 > x0 + tolerance && $0 < x1 - tolerance }
        return !innerSides.isEmpty && innerSides.allSatisfy { verified(x: $0, top: top, bottom: bottom) }
    }

    func frame(at point: CGPoint) -> CGRect? {
        let px = Int(floor(point.x * scale)), py = Int(floor(point.y * scale))
        guard px >= x0, px < x1, py >= y0, py < y1 else { return nil }
        let lefts = sides(from: px, at: py, direction: -1)
        let rights = sides(from: px + 1, at: py, direction: 1)
        var best: CGRect?
        for left in lefts {
            for right in rights {
                let width = CGFloat(right.x - left.x) / scale
                guard width >= 96, let span = left.span ?? right.span else { continue }
                if let a = left.span, let b = right.span,
                   max(abs(a.lowerBound - b.lowerBound), abs(a.upperBound - b.upperBound)) > corner { continue }
                guard CGFloat(span.count + 2 * corner) / scale >= max(160, width * 1.5),
                      let top = cap(near: span.lowerBound, direction: -1, left: left, right: right),
                      let bottom = cap(near: span.upperBound, direction: 1, left: left, right: right) else { continue }
                let rect = CGRect(x: CGFloat(left.x) / scale, y: CGFloat(top) / scale,
                                  width: width, height: CGFloat(bottom - top) / scale)
                guard VisualDetector.isPanelShape(rect), rect.contains(point),
                      best.map({ rect.width * rect.height < $0.width * $0.height }) ?? true,
                      left.span == nil || verified(x: left.x, top: top, bottom: bottom),
                      right.span == nil || verified(x: right.x, top: top, bottom: bottom) else { continue }
                best = rect
            }
        }
        return best
    }

    private func sides(from start: Int, at y: Int, direction: Int) -> [Side] {
        let limit = direction < 0 ? x0 : x1
        // 已知面板高宽比，无需扫到比整个窗口高度还远的列。只收长边，文字与按钮不占名额。
        let distance = min(abs(limit - start), Int(CGFloat(y1 - y0) / 1.5))
        var result: [Side] = []
        for offset in 0..<distance {
            let x = start + offset * direction
            guard x > x0, x < x1, straightVerticalEdge(x, y) else { continue }
            if let previous = result.last, abs(x - previous.x) <= 2 { continue }
            var top = y, bottom = y
            while top - step >= y0 && straightVerticalEdge(x, top - step) { top -= step }
            while bottom + step < y1 && straightVerticalEdge(x, bottom + step) { bottom += step }
            guard CGFloat(bottom - top + 2 * corner) >= 160 * scale else { continue }
            result.append(Side(x: x, span: top...bottom))
            if result.count == 6 { break }
        }
        result.append(Side(x: limit, span: nil))
        return result
    }

    @inline(__always)
    private func contrast(_ x: Int, _ y: Int, _ dx: Int, _ dy: Int) -> Int {
        let a = sampler.sampleRGB(px: x, py: y), b = sampler.sampleRGB(px: x - dx, py: y - dy)
        return abs(a.0 - b.0) + abs(a.1 - b.1) + abs(a.2 - b.2)
    }

    private func verticalEdge(_ x: Int, _ y: Int) -> Bool {
        contrast(x, y, 1, 0) >= Self.minContrast
    }

    /// 照片里相邻像素往往都有色差。至少一侧沿竖向局部平滑，才让该列占用长边候选名额。
    private func straightVerticalEdge(_ x: Int, _ y: Int) -> Bool {
        guard verticalEdge(x, y) else { return false }
        if y > y0, contrast(x, y, 0, 1) <= 24 || contrast(x - 1, y, 0, 1) <= 24 { return true }
        return y + 1 < y1 && (contrast(x, y + 1, 0, 1) <= 24 || contrast(x - 1, y + 1, 0, 1) <= 24)
    }

    private func verified(x: Int, top: Int, bottom: Int) -> Bool {
        VisualDetector.checkVerticalEdgeAdaptive(x: x, ty: top, by: bottom,
            sharp: max(1, Int(scale.rounded())), wide: max(2, Int((1.5 * scale).rounded())), scale: scale,
            sampler: sampler, topIsLimit: top == y0, bottomIsLimit: bottom == y1, minStrength: Self.minContrast)
    }

    private func cap(near end: Int, direction: Int, left: Side, right: Side) -> Int? {
        let limit = direction < 0 ? y0 : y1
        let first = min(y1 - 1, max(y0 + 1, end + direction * corner))
        let last = min(y1 - 1, max(y0 + 1, end - direction * step))
        let middle = (left.x + right.x) / 2
        let sharp = max(1, Int(scale.rounded())), wide = max(2, Int((1.5 * scale).rounded()))
        for y in stride(from: first, through: last, by: -direction) {
            guard contrast(middle, y, 0, 1) >= Self.minContrast,
                  VisualDetector.checkHorizontalEdgeAdaptive(y: y, lx: left.x, rx: right.x, sharp: sharp, wide: wide,
                      scale: scale, sampler: sampler, leftIsLimit: left.span == nil, rightIsLimit: right.span == nil,
                      minStrength: Self.minContrast) else { continue }
            return y
        }
        // 最后一列/行之外没有像素。只在竖边（含圆角内缩）确实延伸到窗口边界时借用该边。
        guard abs(end - limit) <= corner else { return nil }
        let lastRow = direction < 0 ? y0 : y1 - 1
        let inset = min(corner - step, (right.x - left.x) / 4)
        let leftReaches = left.span == nil || (0...inset).contains { verticalEdge(left.x + $0, lastRow) }
        let rightReaches = right.span == nil || (0...inset).contains { verticalEdge(right.x - $0, lastRow) }
        return leftReaches && rightReaches ? limit : nil
    }
}
