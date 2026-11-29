import CoreGraphics
import Foundation

/// 截图界面自动吸附的一条已校验缓存：屏幕坐标下的框，以及它是不是紧凑控件或图片这类叶子元素
public struct SnapCacheEntry: Equatable, Sendable {
    public let rect: CGRect
    public let isLeaf: Bool
    public let isPanel: Bool

    public init(rect: CGRect, isLeaf: Bool, isPanel: Bool = false) {
        self.rect = rect
        self.isLeaf = isLeaf
        self.isPanel = isPanel
    }
}

/// 层级仍按面积排列，滚轮可以选中通栏分区。自动档在面板留白处默认选择完整面板。
public struct AutoSnapHierarchy: Sendable {
    public let rects: [CGRect]
    public let preferredIndex: Int
    public var preferredRect: CGRect? { rects.isEmpty ? nil : rects[preferredIndex] }

    public init(_ candidates: [CGRect], panel: CGRect? = nil, leaves: [CGRect] = []) {
        guard let panel else {
            rects = VisualDetector.normalizeHierarchy(candidates)
            preferredIndex = 0
            return
        }
        // 单独插入已确认的外框，不能让高重叠率的正文区吞掉只有几十点高的标题栏或输入栏。
        var stack = VisualDetector.normalizeHierarchy(candidates.filter { !AutoSnapPolicy.isSameRegion($0, panel) })
        let area = panel.width * panel.height
        let panelIndex = stack.firstIndex { $0.width * $0.height >= area } ?? stack.endIndex
        stack.insert(panel, at: panelIndex)
        rects = stack
        let interior = panel.insetBy(dx: -2, dy: -2)
        preferredIndex = stack[..<panelIndex].firstIndex { rect in
            guard interior.contains(rect) else { return false }
            let fullWidth = abs(rect.minX - panel.minX) <= 3 && abs(rect.maxX - panel.maxX) <= 3
            return !fullWidth || leaves.contains { AutoSnapPolicy.isSameRegion($0, rect) }
        } ?? panelIndex
    }

    public func index(forManualTier tier: Int?) -> Int {
        tier.map { min(max(0, $0), max(0, rects.count - 1)) } ?? preferredIndex
    }
}

/// 自动吸附的取舍规则（纯函数，可单测）：内存快表与后台探测结果什么时候能替换当前高亮框，以及已校验缓存如何更新。
/// 目标只有一个——高亮框始终是光标所在的那个元素，不会先跳到别处、再被拉回原来的框。
public enum AutoSnapPolicy {
    /// 点下时可以直接使用手选层级或在该点已确认的高亮；扫入后立即点击的窗口级预览须按点击位置补查。
    public static func clickTarget(preview: CGRect?, at point: CGPoint, confirmedAt: CGPoint?, manualAnchor: CGPoint?) -> CGRect? {
        guard let preview, preview.contains(point) else { return nil }
        if let anchor = manualAnchor, hypot(anchor.x - point.x, anchor.y - point.y) <= 14 { return preview }
        guard let confirmedAt, hypot(confirmedAt.x - point.x, confirmedAt.y - point.y) <= 0.5 else { return nil }
        return preview
    }

    /// 光标仍在当前目标里时，快表只有给出比当前目标更具体（被它包含且更小）的框才替换。
    /// 更大的祖先、或与当前目标只是部分重叠的旧缓存框，都不能抢走后台刚确认的目标，否则会在两个框之间来回跳。
    /// 光标已离开当前目标（或还没有目标）时总是立即替换。
    public static func fastCacheMayReplace(current: CGRect?, fastInnermost: CGRect?, point: CGPoint) -> Bool {
        guard let current, current.contains(point) else { return true }
        guard let inner = fastInnermost else { return false }
        return isStrictlyInside(inner, current)
    }

    /// 后台探测结果能否落位。探测在后台排队，结果回来时光标可能已经移开：
    /// - 结果选中的框必须仍覆盖光标，否则就是旧位置的结果，直接作废（新位置的探测已在排队或由尾随计时器补发）；
    /// - 光标移动过、且当前目标仍覆盖光标并比结果更具体时，也不倒退回更大的框，等新位置的结果。
    public static func refinedResultMayApply(target: CGRect, queryPoint: CGPoint, livePoint: CGPoint?, current: CGRect?) -> Bool {
        guard let live = livePoint else { return true }
        guard target.insetBy(dx: -1, dy: -1).contains(live) else { return false }
        let moved = hypot(live.x - queryPoint.x, live.y - queryPoint.y) > 0.5
        if moved, let current, current.contains(live), isStrictlyInside(current, target) { return false }
        return true
    }

    /// 把一次后台探测确认的框并入窗口的缓存：
    /// - 包含探测点、却没被这次探测确认的旧缓存框删掉（它们在这一点上是错的，留着会让快表反复给出错误的框）；
    ///   `point` 传 nil 表示这次探测不足以下结论（如光标贴着窗口边缘），只追加不删除；
    /// - 已有的框移到末尾表示最近用过；超过容量时淘汰最早的，而不是满了就再也不收新框。
    public static func mergeVerifiedCache(_ pool: [SnapCacheEntry], confirmed: [SnapCacheEntry], at point: CGPoint?, capacity: Int = 120) -> [SnapCacheEntry] {
        var result = pool
        if let point {
            result.removeAll { entry in
                entry.rect.contains(point) && !confirmed.contains { isSameRegion($0.rect, entry.rect) }
            }
        }
        for item in confirmed {
            result.removeAll { isSameRegion($0.rect, item.rect) }
            result.append(item)
        }
        if result.count > capacity { result.removeFirst(result.count - capacity) }
        return result
    }

    /// `inner` 落在 `outer` 里（容差 1pt）且明显更小
    public static func isStrictlyInside(_ inner: CGRect, _ outer: CGRect) -> Bool {
        outer.insetBy(dx: -1, dy: -1).contains(inner) && inner.width * inner.height < outer.width * outer.height * 0.98
    }

    static func isSameRegion(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) <= 2 && abs(a.minY - b.minY) <= 2 && abs(a.width - b.width) <= 2 && abs(a.height - b.height) <= 2
    }
}
