import Foundation

/// 单份非泛型稳定归并排序索引算法：
/// Swift 标准库的 `Array.sort` / `sorted` 为 `@inlinable` Timsort，在 `-Osize` + CMO 下
/// 每个 `(Element, 比较闭包)` 调用点都会各自特化出 2–5 KB 代码（全工程累计 ~53 KB）。
/// 这里将核心排序收敛为一份非泛型 `@inline(never)` 索引归并，保持 O(n log n) 与稳定性，
/// 让所有排序调用点共享同一份不足 1 KB 的机器码。
public enum CompactSort {
    @inline(never)
    public static func sortedIndices(count: Int, by less: (Int, Int) -> Bool) -> [Int] {
        guard count > 1 else { return count == 1 ? [0] : [] }
        var src = [Int]()
        src.reserveCapacity(count)
        for i in 0..<count { src.append(i) }
        var dst = src
        var width = 1
        while width < count {
            var left = 0
            while left < count {
                let mid = min(left + width, count)
                let right = min(left + width * 2, count)
                var i = left
                var j = mid
                var k = left
                while i < mid && j < right {
                    if less(src[j], src[i]) {
                        dst[k] = src[j]
                        j += 1
                    } else {
                        dst[k] = src[i]
                        i += 1
                    }
                    k += 1
                }
                while i < mid { dst[k] = src[i]; i += 1; k += 1 }
                while j < right { dst[k] = src[j]; j += 1; k += 1 }
                left = right
            }
            swap(&src, &dst)
            width *= 2
        }
        return src
    }
}

public extension Array {
    /// 稳定排序并返回新数组（复用单份非泛型归并排序内核，避免 Timsort 泛型膨胀）
    func compactSorted(by areInIncreasingOrder: (Element, Element) -> Bool) -> [Element] {
        guard count > 1 else { return self }
        let order = CompactSort.sortedIndices(count: count) { areInIncreasingOrder(self[$0], self[$1]) }
        var out: [Element] = []
        out.reserveCapacity(count)
        for idx in order { out.append(self[idx]) }
        return out
    }

    /// 原地稳定排序（复用单份非泛型归并排序内核）
    mutating func compactSort(by areInIncreasingOrder: (Element, Element) -> Bool) {
        guard count > 1 else { return }
        self = compactSorted(by: areInIncreasingOrder)
    }
}

public extension Array where Element: Comparable {
    func compactSorted() -> [Element] { compactSorted(by: <) }
    mutating func compactSort() { compactSort(by: <) }
}
