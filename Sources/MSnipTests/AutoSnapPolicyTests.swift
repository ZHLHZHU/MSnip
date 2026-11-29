import CoreGraphics
import Foundation
import MSnipCore

/// 自动吸附取舍规则：慢慢移到相邻元素时旧结果不能把高亮拉回去、缓存不能用祖先框或部分重叠框抢走已确认目标、缓存满了也要收新框
func testAutoSnapPolicy() {
    // 布局：面板 P 里并排两个按钮 A、B；窗口 W 包住一切
    let window = CGRect(x: 0, y: 0, width: 800, height: 600)
    let panel = CGRect(x: 100, y: 100, width: 400, height: 120)
    let a = CGRect(x: 120, y: 130, width: 100, height: 40)
    let b = CGRect(x: 230, y: 130, width: 100, height: 40)
    let inA = CGPoint(x: 219, y: 150), inB = CGPoint(x: 236, y: 150) // 相距 17pt：慢速移动常见的跨度，旧逻辑（移开 18pt 以上才丢弃）会把 A 的旧结果套回来

    // 1) 快表：光标还在当前目标里时，祖先框、部分重叠框都不能替换；更具体的子框可以；离开目标或还没目标时总能替换
    check(!AutoSnapPolicy.fastCacheMayReplace(current: b, fastInnermost: panel, point: inB), "光标仍在 B 里时，缓存里的祖先面板不能把高亮抢到外层")
    let overlapping = CGRect(x: 200, y: 125, width: 60, height: 50)
    check(!AutoSnapPolicy.fastCacheMayReplace(current: b, fastInnermost: overlapping, point: inB), "与当前目标部分重叠的旧缓存框不能替换当前目标")
    check(!AutoSnapPolicy.fastCacheMayReplace(current: b, fastInnermost: b, point: inB), "同一个框无需替换")
    check(AutoSnapPolicy.fastCacheMayReplace(current: window, fastInnermost: b, point: inB), "当前只框住窗口时，缓存里窗口内的卡片应立即接管（最大化窗口场景）")
    check(AutoSnapPolicy.fastCacheMayReplace(current: a, fastInnermost: panel, point: inB), "光标离开当前目标后应立即更新")
    check(AutoSnapPolicy.fastCacheMayReplace(current: nil, fastInnermost: nil, point: inB), "还没有目标时应立即显示")

    // 2) 后台结果：在 A 里发出的查询，回来时光标已慢慢移进 B（只移了 21pt）——结果作废，不能把高亮拉回 A
    check(!AutoSnapPolicy.refinedResultMayApply(target: a, queryPoint: inA, livePoint: inB, current: b),
          "光标已移进 B 时，A 处的旧查询结果不能把高亮拉回 A")
    check(!AutoSnapPolicy.refinedResultMayApply(target: a, queryPoint: inA, livePoint: CGPoint(x: 222, y: 150), current: panel),
          "哪怕只移开几点、已不在 A 里，A 的旧结果也要作废")
    check(AutoSnapPolicy.refinedResultMayApply(target: b, queryPoint: inB, livePoint: inB, current: panel), "光标没动时，新结果应正常落位")
    check(AutoSnapPolicy.refinedResultMayApply(target: panel, queryPoint: inB, livePoint: inB, current: b),
          "光标所在点的最新结果是权威的，即便比当前目标更大也要落位")
    check(!AutoSnapPolicy.refinedResultMayApply(target: panel, queryPoint: CGPoint(x: 236, y: 140), livePoint: inB, current: b),
          "旧查询点的结果比当前更具体的目标更大时，不倒退，等新位置的结果")
    check(AutoSnapPolicy.refinedResultMayApply(target: b, queryPoint: CGPoint(x: 240, y: 150), livePoint: inB, current: panel),
          "移动后结果仍覆盖光标且更具体时应落位")
    check(AutoSnapPolicy.refinedResultMayApply(target: a, queryPoint: inA, livePoint: nil, current: nil), "拿不到光标位置时按原逻辑落位")

    // 3) 缓存：在 B 处确认后，包含该点却没被确认的旧框被清掉；不含该点的保留；已有的移到末尾；满了淘汰最早的
    let stale = SnapCacheEntry(rect: overlapping, isLeaf: false)
    let keepA = SnapCacheEntry(rect: a, isLeaf: true)
    let pool = [stale, keepA, SnapCacheEntry(rect: panel, isLeaf: false)]
    let merged = AutoSnapPolicy.mergeVerifiedCache(pool, confirmed: [SnapCacheEntry(rect: b, isLeaf: true), SnapCacheEntry(rect: panel, isLeaf: false)], at: inB)
    check(!merged.contains(stale), "包含探测点却没被确认的旧框应被清掉")
    check(merged.contains(keepA), "不包含探测点的缓存框应保留")
    check(merged.map(\.rect) == [a, b, panel], "确认过的框去重后移到末尾（最近使用）")
    check(AutoSnapPolicy.mergeVerifiedCache(pool, confirmed: [], at: nil) == pool, "不下结论（贴边）时不删除任何缓存")

    var full: [SnapCacheEntry] = (0..<120).map { SnapCacheEntry(rect: CGRect(x: CGFloat($0) * 5, y: 500, width: 4, height: 4), isLeaf: true) }
    full = AutoSnapPolicy.mergeVerifiedCache(full, confirmed: [SnapCacheEntry(rect: b, isLeaf: true)], at: nil)
    check(full.count == 120 && full.last?.rect == b && full.first?.rect.minX == 5, "缓存满了应淘汰最早的一条并收下新框，而不是再也不收")
}
