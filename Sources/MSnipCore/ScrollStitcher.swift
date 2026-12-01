import CoreGraphics
import Foundation

/// 滚动长截图拼接方向（纵向向下 / 横向向右）
public enum ScrollStitchAxis: String, CaseIterable, Codable, Sendable {
    case vertical
    case horizontal
}

/// 纯原生滚动长截图拼接状态机（零外部依赖）：
/// - 「洁净中缝提交 + 动态尾段替换」消除悬浮按钮（如 `↓` 置底键）与固定底栏反复重影；
/// - 「关键帧步长 + 橡皮筋回弹撤消」杜绝高帧率微切片漂移与触控板触底多余空白；
/// - 停滚后严格检验上区纹丝不动再静默刷新尾段，既吸收淡出图标又不误吞稀疏页微滚动。
public final class ScrollStitcher: @unchecked Sendable {
    public enum StepResult: Equatable, Sendable {
        case initialized(widthPx: Int, heightPx: Int)
        case unchanged
        case scrolledBackward
        case appended(addedPx: Int, totalHeightPx: Int)
        case mismatchLostOverlap
        /// 往回滚到了开始截图的位置之前，跟丢的帧不会接到末尾；滚回已截范围后自动继续
        case lostWhileScrollingBack
        case reachedHeightLimit
    }

    public static let defaultMaxHeightPx = 24_000
    public let maxHeightPx: Int
    public private(set) var axis: ScrollStitchAxis
    public private(set) var widthPx: Int = 0
    public private(set) var frameHeightPx: Int = 0
    public private(set) var lockedTopFixed: Int = 0
    public private(set) var lockedBottomFixed: Int = 0

    private let lock = NSLock()
    private var firstFrame: CGImage?
    private var anchorDigest: ScrollFrameDigest?
    private var pendingDigest: ScrollFrameDigest?
    private var pendingDy: Int = 0
    private var canReboundPendingTail = false
    private var resyncDigest: ScrollFrameDigest?
    private var seamY: Int = 0
    private var canvas = ScrollStripCanvas()
    private var undoStack: [ScrollUndoSnapshot] = []
    private let maxOutputPixels: Int
    private let undoByteBudget: Int
    private var exportFinished = false
    /// 视口在长图中的位置跟踪。回看与对齐都只认预测位置附近的结果：一帧之内不可能跳过几千像素，
    /// 重复的列表、表格和终端输出因此不会被误认成回看或末端的新内容
    private struct ViewTrack {
        /// 上一帧视口顶边在长图中的位置；跟丢后是按相邻帧位移推算的值，nil 为未知
        var top: Int?
        var step = 0
        /// 最近一次视口移动的方向（1 向下，-1 向上，0 未知）
        var moveSign = 0
        var lost = false
        /// 跟丢前最后认出的位置与移动方向：往上滚跟丢时（方向未知，如刚撤回，不算），不能把后面的帧直接接到末尾
        var lostAt: Int?
        var lostSign = 0
        /// 跟丢后相邻帧之间对得上的位移之和；中间有一帧对不上，这个和就不可信（nil）
        var lostTravel: Int? = 0
        /// 回看认出的位置离预测超过一屏时，跳之前的位置与方向。下一帧接不上就当这一跳不成立（多半是重复内容）
        var jumpedFrom: (top: Int?, sign: Int)?
    }
    private var view = ViewTrack()

    public var totalHeightPx: Int { lock.lock(); defer { lock.unlock() }; return totalHeightPxUnlocked }
    private var totalHeightPxUnlocked: Int { canvas.isEmpty ? frameHeightPx : canvas.totalHeightPx }
    // 对已提交条带和最终 4 字节/像素位图按同一像素预算限长，首帧始终完整保留。
    private var lengthLimit: Int { max(frameHeightPx, min(maxHeightPx, maxOutputPixels / max(1, widthPx))) }
    public var outputSizePx: (width: Int, height: Int) {
        lock.lock(); defer { lock.unlock() }
        return axis == .horizontal ? (totalHeightPxUnlocked, widthPx) : (widthPx, totalHeightPxUnlocked)
    }
    public var hasScrolled: Bool { lock.lock(); defer { lock.unlock() }; return !canvas.isEmpty }
    public var canUndoAppend: Bool { lock.lock(); defer { lock.unlock() }; return !undoStack.isEmpty || pendingDy > 0 }

    public init(maxHeightPx: Int = ScrollStitcher.defaultMaxHeightPx, axis: ScrollStitchAxis = .vertical,
                undoByteBudget: Int = 64 * 1024 * 1024, maxOutputPixels: Int = 64 * 1024 * 1024) {
        self.maxOutputPixels = max(1, maxOutputPixels)
        self.maxHeightPx = max(1200, maxHeightPx)
        self.axis = axis
        self.undoByteBudget = max(0, undoByteBudget)
    }

    public func reset(axis newAxis: ScrollStitchAxis) {
        lock.lock(); defer { lock.unlock() }
        exportFinished = false
        axis = newAxis
        widthPx = 0; frameHeightPx = 0; lockedTopFixed = 0; lockedBottomFixed = 0; seamY = 0
        firstFrame = nil; anchorDigest = nil; pendingDigest = nil; pendingDy = 0; resyncDigest = nil
        canReboundPendingTail = false
        view = ViewTrack()
        canvas.removeAll(); undoStack.removeAll()
    }

    @discardableResult
    public func undoLastAppend() -> Bool {
        lock.lock(); defer { lock.unlock() }
        // 撤回后末端退回，用户的视口位置不再可知，交给全局回看重新定位
        view = ViewTrack()
        if pendingDy > 0, let anchor = anchorDigest {
            pendingDy = 0; pendingDigest = nil; resyncDigest = nil
            if canvas.strips.count <= 1 && undoStack.isEmpty { canvas.removeAll(); seamY = 0 }
            else { canvas.updateLiveTail(from: anchor.image, topY: seamY, width: widthPx, frameHeight: frameHeightPx) }
            return true
        }
        guard let snap = undoStack.popLast() else { return false }
        canvas.restore(snap)
        seamY = snap.seamY; lockedTopFixed = snap.lockedTopFixed; lockedBottomFixed = snap.lockedBottomFixed
        anchorDigest = ScrollFrameDigest(image: snap.anchorImage, sampler: PixelSampler(cgImage: snap.anchorImage), rows: snap.rows)
        pendingDy = 0; pendingDigest = nil; resyncDigest = nil
        return true
    }

    @discardableResult
    public func trimTail(pixels: Int) -> Bool {
        lock.lock(); defer { lock.unlock() }
        let ok = canvas.trimTail(pixels: pixels, width: widthPx, frameHeight: frameHeightPx, lockedBottomFixed: lockedBottomFixed)
        if ok { pendingDy = 0; pendingDigest = nil; undoStack.removeAll(); view = ViewTrack() }
        return ok
    }

    public func ingest(frame rawFrame: CGImage) -> StepResult {
        lock.lock(); defer { lock.unlock() }
        guard !exportFinished else { return .unchanged }
        let frame: CGImage
        if axis == .horizontal {
            guard let rotated = ImageTransform.rotateClockwise90(rawFrame) else { return .unchanged }
            frame = rotated
        } else { frame = rawFrame }
        let w = frame.width, h = frame.height
        guard w >= 24, h >= 32 else { return .unchanged }

        if anchorDigest == nil || (canvas.isEmpty && (w != widthPx || h != frameHeightPx)) {
            widthPx = w; frameHeightPx = h
            let detached = ScrollFrameDigest.build(for: frame, detach: true)
            firstFrame = detached.image; anchorDigest = detached
            pendingDigest = nil; pendingDy = 0; resyncDigest = nil
            view = ViewTrack(top: 0, moveSign: 1)  // 长截图从开头往下滚
            let sz = axis == .horizontal ? (totalHeightPxUnlocked, widthPx) : (widthPx, totalHeightPxUnlocked)
            return .initialized(widthPx: sz.0, heightPx: sz.1)
        }
        guard let anchor = anchorDigest, w == widthPx, h == frameHeightPx else { return .unchanged }
        if totalHeightPxUnlocked >= lengthLimit { return .reachedHeightLimit }

        let digest = ScrollFrameDigest.build(for: frame, detach: false)
        let latest = pendingDigest ?? anchor
        let frontierOffset = totalHeightPxUnlocked - h
        var exactSame = true
        for y in 0..<h where latest.rows[y].fullDiff(to: digest.rows[y]) > 2 { exactSame = false; break }
        if exactSame {
            resyncDigest = nil
            // 行特征不看右缘，滚动条淡出前后的两帧会被当成完全相同；把尾段换成淡出后的干净帧
            if !canvas.isEmpty, ScrollFrameDigest.scrollerZoneDiffers(latest, digest) { refreshSettledTail(from: frame, digest: digest) }
            noteView(frontierOffset)
            return .unchanged
        }

        let anchorTop = frontierOffset - pendingDy
        let predicted = view.top.map { $0 + view.step }
        // 一帧之内视口移动有限：落点离预测位置超过一屏（再加一帧步长）的对齐只是内容碰巧相似，如终端里重复的输出、
        // 大片留白和同色代码块。跟丢后走了多远未知，只排除跟丢前移动方向反面、离跟丢处超过一屏的落点：
        // 越过开始截图的位置往上滚时，视口与末端的锚点也会这样「对上」；回到已截范围内会先由回看认出位置
        func plausible(_ top: Int) -> Bool {
            if view.lost {
                guard let lostAt = view.lostAt, view.lostSign != 0 else { return true }
                return (top - lostAt) * view.lostSign >= -h
            }
            guard let predicted else { return true }
            return abs(top - predicted) <= h + abs(view.step)
        }
        // 与锚点的局部位移只算一次，回看判断、尾段刷新与正向拼接共用
        var cachedMatch: ScrollOverlapVerifier.MatchResult??
        func localMatch() -> ScrollOverlapVerifier.MatchResult? {
            if let cached = cachedMatch { return cached }
            var m = ScrollOverlapVerifier.matchDisplacement(
                anchor: anchor, curr: digest, width: w, height: h, lockedTop: lockedTopFixed, lockedBottom: lockedBottomFixed
            )
            if let found = m, !plausible(anchorTop + found.dy) { m = nil }
            cachedMatch = .some(m)
            return m
        }
        func bridgeMatch(from pending: ScrollFrameDigest) -> ScrollOverlapVerifier.MatchResult? {
            guard let m = ScrollOverlapVerifier.matchDisplacement(
                anchor: pending, curr: digest, width: w, height: h, lockedTop: lockedTopFixed, lockedBottom: lockedBottomFixed
            ), plausible(frontierOffset + m.dy) else { return nil }
            return m
        }
        // 正在末端附近，或回看位置离预测位置偏远时，与局部位移比较：重复的列表和表格里，往下滚出的新内容
        // 也能在很早的已截正文里找到一模一样的一屏。局部位移须逐像素吻合且离预测位置更近才算数，
        // 一下跳回很远时附近的局部位移往往只是勉强对上
        func localMatchIsNearer(than past: Int) -> Bool {
            guard let predicted, predicted >= frontierOffset - 8 || abs(past - predicted) > 32,
                  let m = localMatch(), m.exactError <= 1.5 else { return false }
            return abs(anchorTop + m.dy - predicted) < abs(past - predicted)
        }
        // 回看核对时排除与最新帧逐行相同的上下边缘：开头是大片留白的页面，第一次滚动时认不出固定栏，
        // 锁定值为 0，帧里的工具栏和底栏会让整屏核对永远对不上已截正文
        let edges = ScrollFrameDigest.refineStaticMargins(
            ScrollFrameDigest.detectStaticMargins(a: latest.rows, b: digest.rows, height: h), a: latest, b: digest, height: h
        )
        let revisitTop = max(lockedTopFixed, edges.matchTop), revisitBottom = max(lockedBottomFixed, edges.matchBottom)
        // 重复表格和聊天气泡有时也能与末端局部对齐。整屏匹配已截正文时，以已知位置为准；
        // 一帧之内视口移动有限，只在预测位置附近找，避免整屏相同的远处内容被误认成回看
        if let past = canvas.revisitIndex.previousOffset(
            of: digest, frontier: latest, frontierOffset: frontierOffset, fixedTop: revisitTop, fixedBottom: revisitBottom,
            near: predicted, maxDistance: max(2 * h, 2400)
        ), !localMatchIsNearer(than: past) {
            resyncDigest = nil
            rollbackRubberBandIfBlank(matchDy: pendingDy + past - frontierOffset, frame: frame, digest: digest)
            noteRevisit(past, plausible: view.lost || plausible(past))
            return .scrolledBackward
        }
        // 上半屏静止的可能只是固定栏：局部位移也确认画面没动，才当作图标或滚动条淡出刷新尾段
        if !canvas.isEmpty, ScrollOverlapVerifier.isSettledTailRefresh(a: latest, b: digest, workTop: lockedTopFixed, seamY: seamY, height: h),
           localMatch().map({ $0.dy == pendingDy }) ?? true {
            resyncDigest = nil
            refreshSettledTail(from: frame, digest: digest)
            noteView(frontierOffset)
            return .unchanged
        }

        if let match = localMatch() {
            resyncDigest = nil
            if match.dy == pendingDy {
                if !canvas.isEmpty { refreshSettledTail(from: frame, digest: digest) }
                noteView(frontierOffset)
                return .unchanged
            }
            if match.dy < pendingDy {
                rollbackRubberBandIfBlank(matchDy: match.dy, frame: frame, digest: digest)
                noteView(anchorTop + match.dy)
                return .scrolledBackward
            }
            // 跟锚点只是勉强对上时，再跟最近的待定帧比一次，取更准的那个：
            // 快速甩动时与锚点的重叠区可能只剩一小段空白，而与待定帧还有大半屏可比
            if pendingDy > 0, match.exactError > 0.5 || match.score > 3, let pending = pendingDigest,
               let bridge = bridgeMatch(from: pending), bridge.dy > 0, bridge.isMoreAccurate(than: match) {
                commitPendingAsKeyframe()
                let result = processForwardMatch(frame: frame, digest: digest, dy: bridge.dy, margins: bridge.margins)
                noteView(totalHeightPxUnlocked - h)
                return result
            }
            let result = processForwardMatch(frame: frame, digest: digest, dy: match.dy, margins: match.margins)
            noteView(totalHeightPxUnlocked - h)
            return result
        }
        if let pending = pendingDigest, pendingDy > 0, let bridge = bridgeMatch(from: pending) {
            resyncDigest = nil
            if pendingDy + bridge.dy < 0 { canReboundPendingTail = false }
            if bridge.dy <= 0 { noteView(frontierOffset + bridge.dy); return bridge.dy == 0 ? .unchanged : .scrolledBackward }
            commitPendingAsKeyframe()
            let result = processForwardMatch(frame: frame, digest: digest, dy: bridge.dy, margins: bridge.margins)
            noteView(totalHeightPxUnlocked - h)
            return result
        }
        // 跟丢后按相邻两帧的位移继续推算视口位置；刚跟丢时沿用预测位置，相邻两帧也对不上时位置未知
        var lostEstimate = predicted
        if let resync = resyncDigest {
            var sameAsResync = 0
            for y in 0..<h where resync.rows[y].fullDiff(to: digest.rows[y]) <= 4 { sameAsResync += 1 }
            if sameAsResync * 100 >= h * 97 { return .unchanged }
            if let rec = ScrollOverlapVerifier.matchDisplacement(
                anchor: resync, curr: digest, width: w, height: h, lockedTop: lockedTopFixed, lockedBottom: lockedBottomFixed
            ) {
                if rec.dy == 0 { return .unchanged }
                lostEstimate = nil
                if let top = view.top { lostEstimate = top + rec.dy }
                if let travel = view.lostTravel { view.lostTravel = travel + rec.dy }
                // 跟丢前在往上滚（如越过了开始截图的位置）时，跟丢的帧在已截内容上方，不能当成新内容接到末尾；
                // 等视口回到已截范围内，由回看重新认出位置。逐帧都对得上、推算已越过末端半屏时（跟丢处是误认的），仍可接上
                var pastFrontier = false
                if let at = view.lostAt, let travel = view.lostTravel { pastFrontier = at + travel > frontierOffset + h / 2 }
                if rec.dy >= 24, view.lostSign >= 0 || pastFrontier {
                    resyncDigest = nil
                    let result = applySelfResync(resyncBase: resync, currFrame: frame, currDigest: digest, dy: rec.dy)
                    noteView(totalHeightPxUnlocked - h)
                    return result
                }
            } else {
                lostEstimate = nil; view.lostTravel = nil
            }
        }
        // 局部位移和附近的回看都对不上时，可能是一下跳回了很远（如按 Home 键回到开头），在全部已截正文里再找一遍
        if predicted != nil, let past = canvas.revisitIndex.previousOffset(
            of: digest, frontier: latest, frontierOffset: frontierOffset, fixedTop: revisitTop, fixedBottom: revisitBottom,
            near: nil, maxDistance: .max
        ) {
            resyncDigest = nil
            rollbackRubberBandIfBlank(matchDy: pendingDy + past - frontierOffset, frame: frame, digest: digest)
            noteRevisit(past, plausible: view.lost || plausible(past))
            return .scrolledBackward
        }
        resyncDigest = ScrollFrameDigest.build(for: frame, detach: true)
        if !view.lost {
            let from = view.jumpedFrom ?? (view.top, view.moveSign)
            view.lost = true; view.lostAt = from.top; view.lostSign = from.sign; view.lostTravel = 0
            if view.jumpedFrom != nil { lostEstimate = from.top }
        }
        view.top = lostEstimate; view.step = 0; view.jumpedFrom = nil
        return view.lostSign < 0 ? .lostWhileScrollingBack : .mismatchLostOverlap
    }

    /// 回看认出位置。一帧跳出一屏以外（如按 Home 键）先照认，记下跳之前的状态，下一帧接不上再作废
    private func noteRevisit(_ past: Int, plausible: Bool) {
        let from = (view.top, view.moveSign)
        noteView(past)
        if !plausible { view.jumpedFrom = from; view.step = 0 }
    }

    /// 记下本帧视口顶边在长图中的位置，并按与上一帧的差估计下一帧大致落点
    private func noteView(_ top: Int) {
        if let previous = view.top, !view.lost {
            view.step = max(-frameHeightPx, min(frameHeightPx, top - previous))
            if top != previous { view.moveSign = top > previous ? 1 : -1 }
        } else {
            view.step = 0
        }
        view.top = top; view.lost = false; view.lostAt = nil; view.lostSign = 0; view.jumpedFrom = nil
    }

    private func refreshSettledTail(from frame: CGImage, digest: ScrollFrameDigest) {
        canvas.updateLiveTail(from: frame, topY: max(lockedTopFixed, seamY - pendingDy), width: widthPx, frameHeight: frameHeightPx)
        if let det = digest.detachedCopy() {
            if pendingDigest != nil { pendingDigest = det } else { anchorDigest = det }
        }
    }

    /// 检测并撤消 macOS 触控板触底橡皮筋回弹：仅当多拉出的底段确为纯空白且随即自动弹回时回退 `pendingDy`
    private func rollbackRubberBandIfBlank(matchDy: Int, frame: CGImage, digest: ScrollFrameDigest) {
        // 已经回到旧关键帧之前，随后再接近末端属于回看，不能把正文里的留白当成触底回弹。
        if matchDy < 0 { canReboundPendingTail = false; return }
        guard canReboundPendingTail, let pending = pendingDigest else { return }
        let rebound = pendingDy - matchDy
        guard ScrollFrameDigest.isBlankRubberBand(rows: pending.rows, workBottom: frameHeightPx - lockedBottomFixed, depth: rebound) else { return }
        pendingDy = matchDy
        pendingDigest = matchDy > 0 ? digest.detachedCopy() : nil
        canvas.updateLiveTail(from: frame, topY: max(lockedTopFixed, seamY - matchDy), width: widthPx, frameHeight: frameHeightPx)
    }

    private func processForwardMatch(
        frame: CGImage, digest: ScrollFrameDigest, dy: Int,
        margins: (matchTop: Int, matchBottom: Int, stickyTop: Int, stickyBottom: Int)
    ) -> StepResult {
        guard let anchor = anchorDigest else { return .unchanged }
        let w = widthPx, h = frameHeightPx
        let previousHeight = totalHeightPxUnlocked
        let delta = dy - pendingDy
        guard delta > 0 else { return .unchanged }
        canReboundPendingTail = true

        let isFirstScroll = canvas.isEmpty
        if isFirstScroll {
            lockedTopFixed = margins.stickyTop; lockedBottomFixed = margins.stickyBottom
            seamY = ScrollFrameDigest.pickCleanSeamY(
                anchor: anchor.rows, curr: digest.rows, dy: dy,
                workTop: lockedTopFixed, workBottom: h - lockedBottomFixed
            )
            canvas.appendBodyStrip(from: anchor, y: 0, height: seamY, width: w, alternate: digest, alternateShift: -dy,
                                   alternateBody: lockedTopFixed..<(h - lockedBottomFixed))
        } else if margins.matchTop < lockedTopFixed {
            lockedTopFixed = min(lockedTopFixed, margins.stickyTop)
        }

        let workBottom = h - lockedBottomFixed
        let workH = max(32, workBottom - lockedTopFixed)
        // 有浮层滚动条时步长要超过滑块高度，前后两帧的滑块才不会盖住同一批正文行
        let minCommitDy = max(24, min(workH * 22 / 100, 160), min(canvas.scrollerThumbHeight + 8, workH / 2))

        // 若此前已挂起真实正文、而本次新增恰好是纯空白橡皮筋拉出且跨过步长，先固化真实正文，将空白留在 pending 等待回弹
        if dy >= minCommitDy, pendingDy > 0,
           ScrollFrameDigest.isBlankRubberBand(rows: digest.rows, workBottom: workBottom, depth: delta),
           delta <= max(1, seamY - lockedTopFixed) {
            commitPendingAsKeyframe()
            pendingDy = delta; pendingDigest = digest.detachedCopy()
            canvas.updateLiveTail(from: frame, topY: seamY - pendingDy, width: w, frameHeight: h)
            return finishAppend(previousHeight: previousHeight)
        }

        if dy < minCommitDy && dy <= max(1, seamY - lockedTopFixed) {
            pendingDy = dy; pendingDigest = digest.detachedCopy()
            canvas.updateLiveTail(from: frame, topY: seamY - pendingDy, width: w, frameHeight: h)
            return finishAppend(previousHeight: previousHeight)
        }

        pushUndoSnapshot(baseIsInitial: isFirstScroll)
        commitInteriorDelta(anchor: anchor, current: digest, dy: dy, currentMatchTop: margins.matchTop)
        if let det = digest.detachedCopy() { anchorDigest = det }
        pendingDy = 0; pendingDigest = nil
        canvas.updateLiveTail(from: frame, topY: seamY, width: w, frameHeight: h)
        return finishAppend(previousHeight: previousHeight)
    }

    private func commitPendingAsKeyframe() {
        guard pendingDy > 0, let anchor = anchorDigest, let pending = pendingDigest else { return }
        pushUndoSnapshot(baseIsInitial: false)
        commitInteriorDelta(anchor: anchor, current: pending, dy: pendingDy, currentMatchTop: lockedTopFixed)
        anchorDigest = pending; pendingDy = 0; pendingDigest = nil
        canvas.updateLiveTail(from: pending.image, topY: seamY, width: widthPx, frameHeight: frameHeightPx)
    }

    private func commitInteriorDelta(anchor: ScrollFrameDigest, current: ScrollFrameDigest, dy: Int, currentMatchTop: Int) {
        let w = widthPx, workBottom = frameHeightPx - lockedBottomFixed
        // 新正文在两帧里都有：当前帧第 y 行就是锚点第 y + dy 行。条带右缘被滚动条滑块盖住的行改取另一帧
        let body = lockedTopFixed..<workBottom
        let workH = max(32, workBottom - lockedTopFixed)
        let topFloor = max(lockedTopFixed, min(seamY - 24, currentMatchTop))
        let topPad = (workH >= 220) ? min(48, workH / 12) : 0
        let safeTop = max(topFloor, min(seamY - 8, min(topFloor + topPad, workBottom - dy)))

        if seamY - dy >= safeTop {
            canvas.appendBodyStrip(from: current, y: seamY - dy, height: dy, width: w, alternate: anchor, alternateShift: dy, alternateBody: body)
        } else {
            let currSpan = max(0, seamY - safeTop), anchorSpan = dy - currSpan
            if anchorSpan > 0 {
                canvas.appendBodyStrip(from: anchor, y: seamY, height: min(anchorSpan, max(0, workBottom - seamY)), width: w,
                                       alternate: current, alternateShift: -dy, alternateBody: body)
            }
            if currSpan > 0 {
                canvas.appendBodyStrip(from: current, y: safeTop, height: currSpan, width: w, alternate: anchor, alternateShift: dy, alternateBody: body)
            }
        }
    }

    private func applySelfResync(resyncBase: ScrollFrameDigest, currFrame: CGImage, currDigest: ScrollFrameDigest, dy: Int) -> StepResult {
        if pendingDy > 0 { commitPendingAsKeyframe() }
        guard let oldAnchor = anchorDigest else { return .unchanged }
        let w = widthPx, h = frameHeightPx, workBottom = h - lockedBottomFixed
        let previousHeight = totalHeightPxUnlocked, isFirst = canvas.isEmpty
        if isFirst {
            seamY = max(lockedTopFixed + 16, lockedTopFixed + (workBottom - lockedTopFixed) * 43 / 100)
            canvas.appendBodyStrip(from: oldAnchor, y: 0, height: seamY, width: w)
        }
        pushUndoSnapshot(baseIsInitial: isFirst)
        canvas.appendBodyStrip(from: oldAnchor, y: seamY, height: workBottom - seamY, width: w)
        canvas.appendBodyStrip(from: resyncBase, y: lockedTopFixed, height: seamY - lockedTopFixed, width: w)
        commitInteriorDelta(anchor: resyncBase, current: currDigest, dy: dy, currentMatchTop: lockedTopFixed)
        if let det = currDigest.detachedCopy() { anchorDigest = det }
        canvas.updateLiveTail(from: currFrame, topY: seamY, width: w, frameHeight: h)
        return finishAppend(previousHeight: previousHeight)
    }

    private func finishAppend(previousHeight: Int) -> StepResult {
        let height = totalHeightPxUnlocked, limit = lengthLimit
        // 必须先按匹配到的真实位移拼接，再从正文末端裁掉超出的行，否则中缝会跳过内容。
        if height > limit {
            _ = canvas.trimTail(pixels: height - limit, width: widthPx, frameHeight: frameHeightPx, lockedBottomFixed: lockedBottomFixed)
        }
        return height >= limit ? .reachedHeightLimit : .appended(addedPx: max(0, height - previousHeight), totalHeightPx: height)
    }

    private func pushUndoSnapshot(baseIsInitial: Bool) {
        guard let anchor = anchorDigest else { return }
        let snapshotBytes = anchor.image.bytesPerRow * anchor.image.height + anchor.rows.count * MemoryLayout<ScrollRowSig>.stride
        // 同一会话的锚点尺寸固定。大选区仍保留最近一次撤回，小选区最多保留 12 次。
        let capacity = max(1, min(12, undoByteBudget / max(1, snapshotBytes)))
        if undoStack.count >= capacity { undoStack.removeFirst(undoStack.count - capacity + 1) }
        undoStack.append(ScrollUndoSnapshot(
            stripCount: baseIsInitial ? 0 : canvas.strips.count, bodyHeightPx: baseIsInitial ? 0 : canvas.bodyHeightPx,
            seamY: baseIsInitial ? 0 : seamY, lockedTopFixed: baseIsInitial ? 0 : lockedTopFixed,
            lockedBottomFixed: baseIsInitial ? 0 : lockedBottomFixed, anchorImage: anchor.image, rows: anchor.rows
        ))
    }

    /// 结束采样后消费最终图像。先释放撤回、预览和匹配状态，再在锁外合成；迟到帧直接忽略。
    public func finishAndRender() -> CGImage? {
        lock.lock()
        guard !exportFinished else { lock.unlock(); return nil }
        exportFinished = true
        let direction = axis, width = widthPx, height = totalHeightPxUnlocked
        let initial = canvas.isEmpty ? firstFrame : nil
        var strips: [CGImage] = []
        swap(&strips, &canvas.strips)
        if let tail = canvas.liveTailStrip { strips.append(tail) }
        canvas.removeAll(); undoStack.removeAll()
        firstFrame = nil; anchorDigest = nil; pendingDigest = nil; resyncDigest = nil; pendingDy = 0
        widthPx = 0; frameHeightPx = 0
        lock.unlock()

        if let initial { return direction == .horizontal ? ImageTransform.rotateCounterClockwise90(initial) : initial }
        return ScrollStripCanvas.consumeStrips(&strips, width: width, height: height, axis: direction)
    }

    public func renderFinalImage() -> CGImage? { renderImage(previewMaxSide: nil) }
    public func renderPreviewImage(maxSidePx: Int = 680) -> CGImage? { renderImage(previewMaxSide: maxSidePx) }

    private func renderImage(previewMaxSide: Int?) -> CGImage? {
        lock.lock(); defer { lock.unlock() }
        let composed: CGImage?
        if canvas.isEmpty { composed = firstFrame }
        else if let maxSide = previewMaxSide { composed = canvas.composeTailPreview(widthPx: widthPx, maxSidePx: maxSide) }
        else { composed = canvas.compose(widthPx: widthPx, scaleDownToMaxSide: nil, usePreviewSlices: false) }
        guard let img = composed else { return nil }
        return axis == .horizontal ? ImageTransform.rotateCounterClockwise90(img) : img
    }
}

// MARK: - 滚动重叠区二次精度校验器

/// 滚动长截图位移搜索与 2D 纹理像素精确验证引擎（抗暗色模式纯背景误配、重复表格干扰及局部悬浮按钮干扰）
enum ScrollOverlapVerifier {
    struct MatchResult {
        let dy: Int
        let margins: (matchTop: Int, matchBottom: Int, stickyTop: Int, stickyBottom: Int)
        /// 纹理像素逐点核对的平均误差（每通道 0–255），0 表示重叠区逐像素吻合
        let exactError: Double
        /// 逐行特征的加权差异，越小越吻合
        let score: Double

        func isMoreAccurate(than other: MatchResult) -> Bool {
            exactError + 0.05 < other.exactError || (abs(exactError - other.exactError) <= 0.05 && score < other.score)
        }
    }

    static func matchDisplacement(
        anchor: ScrollFrameDigest,
        curr: ScrollFrameDigest,
        width w: Int,
        height h: Int,
        lockedTop: Int,
        lockedBottom: Int
    ) -> MatchResult? {
        let margins = ScrollFrameDigest.refineStaticMargins(
            ScrollFrameDigest.detectStaticMargins(a: anchor.rows, b: curr.rows, height: h), a: anchor, b: curr, height: h
        )
        let workTop = min(h * 32 / 100, max(lockedTop, margins.matchTop))
        let workBottom = h - min(h * 32 / 100, max(lockedBottom, margins.matchBottom))
        let workH = workBottom - workTop
        guard workH >= 32 else { return nil }

        let minOverlap = max(20, workH * 12 / 100)
        let maxForwardDy = workH - minOverlap
        let minBackwardDy = -min(workH / 2, 260)
        guard maxForwardDy >= 2 else { return nil }

        let activeBands = ScrollFrameDigest.detectActiveBands(
            a: anchor.rows, b: curr.rows, workTop: workTop, workBottom: workBottom
        )

        // 不内联：粗扫、精扫与核对三处调用各展开一份会多出 1KB 左右，函数调用开销相对逐行循环可以忽略
        @inline(never) func score1D(at dy: Int, rowStep: Int) -> Double {
            let ovS = max(workTop, workTop - dy), ovE = min(workBottom, workBottom - dy)
            if ovE - ovS < minOverlap { return .greatestFiniteMagnitude }
            var wDiff = 0.0, wSum = 0.0, textured = 0, cy = ovS
            while cy < ovE {
                let ra = anchor.rows[cy + dy], rc = curr.rows[cy]
                let d = Double(ra.maskedDiff(to: rc, activeMask: activeBands.mask, activeCount: activeBands.count))
                let isTex = ra.grad >= 3 || rc.grad >= 3
                let wgt = isTex ? 4.0 : 0.18
                if isTex { textured += 1 }
                wDiff += d * wgt
                wSum += wgt
                cy += rowStep
            }
            // 重叠区几乎没有文字和边缘时，任何位移都能对上，不能作为证据；
            // 否则留白多的页面会选中一个空白对空白的随意位移，把同一行文字拼两遍。隔 3 行粗扫时细线只采到一两行，门槛相应放低
            guard wSum > 0, textured >= (rowStep >= 3 ? 2 : 3) else { return .greatestFiniteMagnitude }
            return (wDiff / wSum) * (1.0 + Double(abs(dy)) / Double(workH * 10))
        }

        // 粗扫保留前 5 个候选波谷，避免重复表格分隔线干扰主峰。每个波谷只留一个代表（相距至少 8px）：
        // 留白多的页面上，一个错误的宽波谷能占满全部名额；真实位移为奇数时粗扫差 1px，细字错开得分偏高，会被挤出候选
        var coarse: [(dy: Int, sc: Double)] = []
        var cDy = minBackwardDy
        while cDy <= maxForwardDy {
            let sc = score1D(at: cDy, rowStep: 3)
            if sc < .greatestFiniteMagnitude { coarse.append((cDy, sc)) }
            cDy += 1
        }
        coarse.compactSort { $0.sc < $1.sc }
        var topCands: [(dy: Int, sc: Double)] = []
        for cand in coarse where !topCands.contains(where: { abs($0.dy - cand.dy) < 8 }) {
            topCands.append(cand)
            if topCands.count == 5 { break }
        }

        // 围绕候选峰进行逐像素 1D 精扫，保留前 2 个独立峰交由 2D 纹理验证最终裁决
        var fineCands: [(dy: Int, sc: Double)] = []
        for cand in topCands {
            var localBestDy = cand.dy, localBestSc = Double.greatestFiniteMagnitude
            for dy in max(minBackwardDy, cand.dy - 3)...min(maxForwardDy, cand.dy + 3) {
                let sc = score1D(at: dy, rowStep: 1)
                if sc < localBestSc { localBestSc = sc; localBestDy = dy }
            }
            if localBestSc <= 20.0 && !fineCands.contains(where: { abs($0.dy - localBestDy) <= 2 }) {
                fineCands.append((localBestDy, localBestSc))
            }
        }
        fineCands.compactSort { $0.sc < $1.sc }
        guard !fineCands.isEmpty else { return nil }

        // 2D 纹理像素精校：用 ±1px 亚像素容差做准入核验，再用无模糊精确误差 exactErr（辅以全行 1D 分数破平）锁定 0px 峰值
        var verifiedDy: Int?
        var verifiedExact = Double.greatestFiniteMagnitude
        var verified1D = Double.greatestFiniteMagnitude
        for cand in fineCands.prefix(3) {
            let lo = max(minBackwardDy, cand.dy - 1)
            let hi = min(maxForwardDy, cand.dy + 1)
            for dy in lo...hi {
                if let exactErr = verify2DTextured(
                    anchor: anchor, curr: curr, width: w, height: h,
                    workTop: workTop, workBottom: workBottom, dy: dy, activeMask: activeBands.mask
                ) {
                    let s1d = score1D(at: dy, rowStep: 1)
                    let isBetter = exactErr + 0.05 < verifiedExact
                        || (abs(exactErr - verifiedExact) <= 0.05 && s1d < verified1D)
                    if isBetter {
                        verifiedExact = exactErr
                        verified1D = s1d
                        verifiedDy = dy
                    }
                }
            }
        }
        guard let bestDy = verifiedDy else { return nil }
        return MatchResult(dy: bestDy, margins: margins, exactError: verifiedExact, score: verified1D)
    }

    /// 严格逐行校验上洁净区 `[workTop ..< seamY]` 是否纹丝不动、且仅下尾段发生局部渐隐变化：
    /// - 只要上区存在任何纹理行移动（即便是极稀疏页面上仅 2 行文字微滚 4px），立即返回 false，绝不误吞滚动；
    /// - 仅当上区静止且下区有局部变化（如 ChatGPT `↓` 按钮或系统滚动条淡出）时返回 true。
    static func isSettledTailRefresh(
        a: ScrollFrameDigest,
        b: ScrollFrameDigest,
        workTop: Int,
        seamY: Int,
        height: Int
    ) -> Bool {
        guard seamY - workTop >= 16, height > seamY else { return false }
        var upperChanged = 0, hasStationaryDetail = false
        for y in workTop..<seamY {
            let d = a.rows[y].fullDiff(to: b.rows[y])
            if d > 3 {
                upperChanged += 1
                if a.rows[y].grad >= 3 || b.rows[y].grad >= 3 || upperChanged > 1 { return false }
            } else if a.rows[y].grad >= 3 {
                hasStationaryDetail = true
            }
        }
        guard hasStationaryDetail else { return false }
        let tailSpan = height - seamY
        var lowerChanged = 0
        for y in seamY..<height where a.rows[y].fullDiff(to: b.rows[y]) > 3 {
            lowerChanged += 1
        }
        return lowerChanged > 0 && lowerChanged * 100 <= tailSpan * 48
    }

    /// 二维纹理像素鲁棒验证（直方图 85% 截断均值）：
    /// - 重点考核具备局部边缘/对比度的纹理像素，杜绝暗色模式 88% 纯黑底稀释误差导致的错行误配；
    /// - 截断最差 15% 离群点，天然吸收 ChatGPT 悬浮 `↓` 按钮、闪烁光标或动图引起的局部差异。
    private static func verify2DTextured(
        anchor: ScrollFrameDigest,
        curr: ScrollFrameDigest,
        width: Int,
        height: Int,
        workTop: Int,
        workBottom: Int,
        dy: Int,
        activeMask: UInt16
    ) -> Double? {
        let startY = max(workTop, workTop - dy)
        let endY = min(workBottom, workBottom - dy)
        guard endY - startY >= 16 else { return nil }

        let rightMargin = ScrollFrameDigest.scrollerZoneWidth(forWidth: width)
        let x0 = min(4, width / 16)
        let span = max(16, max(x0 + 16, width - rightMargin) - x0)

        var xs: [Int] = []
        xs.reserveCapacity(32)
        for b in 0..<16 where (activeMask & (1 << b)) != 0 {
            let cx = min(width - 2, x0 + (span * (b * 2 + 1)) / 32)
            xs.append(cx)
            if activeMask.nonzeroBitCount <= 8 {
                xs.append(min(width - 2, cx + max(2, span / 48)))
            }
        }
        if xs.isEmpty { xs = [width * 30 / 100, width * 50 / 100, width * 70 / 100] }

        // 优先采样真实包含文字/边缘的纹理行（绝不被固定步长跳过 5px 细字行），不足时再用均匀网格补足
        var sampleYs: [Int] = []
        sampleYs.reserveCapacity(52)
        var texRows: [Int] = []
        for y in startY..<endY where curr.rows[y].grad >= 2 || anchor.rows[y + dy].grad >= 2 {
            texRows.append(y)
        }
        if !texRows.isEmpty {
            let tStep = max(1, texRows.count / 44)
            var idx = 0
            while idx < texRows.count { sampleYs.append(texRows[idx]); idx += tStep }
        }
        if sampleYs.count < 24 {
            let stepY = max(1, (endY - startY) / 32)
            var y = startY
            while y < endY { sampleYs.append(y); y += stepY }
        }

        // 三张 256 档直方图首尾相接：纹理点 ±1px 误差（texBase）、纹理点逐像素误差（exactBase）、全部点 ±1px 误差（allBase）
        let texBase = 0, exactBase = 256, allBase = 512
        typealias Tally = (hist: [Int], exactAllSum: Int, texTotal: Int, texAgreed: Int, allTotal: Int)
        let dxProbe = max(1, min(3, span / 64))
        func tally(xs: [Int], ys: [Int]) -> Tally {
            var t: Tally = ([Int](repeating: 0, count: 768), 0, 0, 0, 0)
            for cy in ys {
                let ay = cy + dy
                let ayPrev = max(0, ay - 1)
                let ayNext = min(height - 1, ay + 1)
                for x in xs {
                    let pc = samplePixel(curr.sampler, x, cy)
                    let p0 = samplePixel(anchor.sampler, x, ay)
                    let e0 = rgbDistance(p0, pc)

                    let err3: Int
                    if e0 <= 9 {
                        err3 = e0
                    } else {
                        let pPrev = samplePixel(anchor.sampler, x, ayPrev)
                        let pNext = samplePixel(anchor.sampler, x, ayNext)
                        let ePrev = rgbDistance(pPrev, pc) + 3
                        let eNext = rgbDistance(pNext, pc) + 3
                        let eMid = abs(((p0.0 + pNext.0) >> 1) - pc.0)
                            + abs(((p0.1 + pNext.1) >> 1) - pc.1)
                            + abs(((p0.2 + pNext.2) >> 1) - pc.2) + 2
                        err3 = min(min(e0, eMid), min(ePrev, eNext))
                    }
                    let perCh = min(255, err3 / 3)
                    let exactCh = min(255, e0 / 3)
                    t.hist[allBase + perCh] += 1
                    t.exactAllSum += exactCh
                    t.allTotal += 1

                    let pcR = samplePixel(curr.sampler, min(width - 1, x + dxProbe), cy)
                    let p0R = samplePixel(anchor.sampler, min(width - 1, x + dxProbe), ay)
                    let cGrad = rgbDistance(pc, pcR)
                    let aGrad = rgbDistance(p0, p0R)
                    let p0D = samplePixel(anchor.sampler, x, ayNext)
                    let vGrad = rgbDistance(p0, p0D)
                    if cGrad >= 24 || aGrad >= 24 || vGrad >= 24 {
                        t.hist[texBase + perCh] += 1
                        t.hist[exactBase + exactCh] += 1
                        t.texTotal += 1
                        if perCh <= 22 { t.texAgreed += 1 }
                    }
                }
            }
            return t
        }

        func trimmedMean(_ hist: [Int], base: Int, total: Int, keepPercent: Int) -> Double {
            let keep = max(1, total * keepPercent / 100)
            var rem = keep, acc = 0
            for v in 0..<256 where hist[base + v] > 0 {
                let take = min(rem, hist[base + v])
                acc += take * v
                rem -= take
                if rem == 0 { break }
            }
            return Double(acc) / Double(keep)
        }

        var t = tally(xs: xs, ys: sampleYs)
        guard t.allTotal > 0 else { return nil }
        var minTextured = 20
        // 文字很少时（如 1x 屏上只有一两个字的短行），每个分区只抽一两列几乎碰不到笔画，错开几像素也会「通过」：
        // 在有文字的行上按列加密再核对一次，笔画对不上就否决
        if t.texTotal < minTextured, !texRows.isEmpty {
            var denseXs: [Int] = [], denseYs: [Int] = []
            var x = x0, i = 0
            while x < x0 + span { denseXs.append(x); x += max(2, span / 320) }
            while i < texRows.count { denseYs.append(texRows[i]); i += max(1, texRows.count / 48) }
            let dense = tally(xs: denseXs, ys: denseYs)
            if dense.texTotal >= 8 { t = dense; minTextured = 8 }
        }
        let allTrim = trimmedMean(t.hist, base: allBase, total: t.allTotal, keepPercent: 85)
        if t.texTotal >= minTextured {
            let texTrim = trimmedMean(t.hist, base: texBase, total: t.texTotal, keepPercent: 85)
            let agreeRatio = Double(t.texAgreed) / Double(t.texTotal)
            let exactShare = Double(t.hist[exactBase] + t.hist[exactBase + 1] + t.hist[exactBase + 2] + t.hist[exactBase + 3]) / Double(t.texTotal)
            guard texTrim <= 18.0 && agreeRatio >= 0.66 && allTrim <= 16.0 else { return nil }
            // 逐像素吻合的纹理点不到六成时，只有误差都在 ±1px 以内（亚像素渲染差异）才算数，
            // 否则多半是横向色块边缘碰巧对上；真实位移超出搜索范围时，范围边上的位移常这样蒙混过关
            guard exactShare >= 0.6 || (texTrim <= 6 && agreeRatio >= 0.9) else { return nil }
            let exact = trimmedMean(t.hist, base: exactBase, total: t.texTotal, keepPercent: 95)
            // 只有零星几行文字或边时，±1px 的容差会让色块横边错开一行也「对上」：这时须逐像素吻合
            if (minTextured < 20 || texRows.count < 6) && exact > 6 { return nil }
            return exact
        }
        guard allTrim <= 12.0 else { return nil }
        return Double(t.exactAllSum) / Double(t.allTotal)
    }
}
