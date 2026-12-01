/// 已拼入正文的逐行特征。每行 32 字节，与切片同增同减，不持有截图或撤回快照。
struct ScrollRevisitIndex {
    private struct Row {
        let luma: SIMD16<UInt8>
        let chroma: SIMD16<Int8>

        init(_ row: ScrollRowSig) {
            // 逐分区限幅。标准库的 SIMD16(clamping:) 在 -Osize 下每种类型会特化出约 50 KB 代码，结果与这里完全一致
            var l = SIMD16<UInt8>(), c = SIMD16<Int8>()
            for i in 0..<16 {
                l[i] = UInt8(min(255, max(0, Int(row.bands[i]) >> 2)))
                c[i] = Int8(min(127, max(-128, Int(row.chroma[i]) >> 2)))
            }
            luma = l
            chroma = c
        }

        func difference(from other: Row, band: Int) -> Int {
            abs(Int(luma[band]) - Int(other.luma[band])) + abs(Int(chroma[band]) - Int(other.chroma[band]))
        }
    }

    private var committed: [Row] = []

    mutating func append(_ rows: ArraySlice<ScrollRowSig>) {
        for row in rows { committed.append(Row(row)) }
    }

    mutating func truncate(to height: Int) {
        if committed.count > height { committed.removeLast(committed.count - height) }
    }

    /// 正文末段仍在变化，直接取自最新视口。
    /// 给出 `near` 时只在它前后 `maxDistance` 以内找，返回离它最近的位置；为 nil 时从头找（位置未知，如刚失配）。
    func previousOffset(of frame: ScrollFrameDigest, frontier: ScrollFrameDigest, frontierOffset: Int,
                        fixedTop: Int, fixedBottom: Int, near: Int?, maxDistance: Int) -> Int? {
        let tailY = committed.count - frontierOffset
        // 行特征经过上下平滑，避开紧贴固定栏的像素。
        let top = fixedTop + 2, bottom = frame.rows.count - fixedBottom - 2
        guard frontierOffset > 0, tailY >= 0, tailY <= frame.rows.count, bottom - top >= 16 else { return nil }
        let body = top..<bottom
        let activeMask = ScrollFrameDigest.detectActiveBands(a: frontier.rows, b: frame.rows,
                                                             workTop: body.lowerBound, workBottom: body.upperBound).mask
        let bands = (0..<16).filter { activeMask & (1 << $0) != 0 }
        let query = frame.rows.map(Row.init)
        let probes = Self.edgeProbes(in: query, body: body, bands: bands)
        guard !probes.isEmpty else { return nil }
        let tail = frontier.rows[tailY...].map(Row.init)
        func stored(_ y: Int) -> Row { y < committed.count ? committed[y] : tail[y - committed.count] }

        // 先找分散在正文中的纵向边缘，再核对整个视口。白底、重复分隔线或固定侧栏本身不足以证明回滚。
        let allowedMisses = probes.count / 4
        // 只有一两行文字时，边缘只用来找候选；逐行核对能区分留白相同、内容不同的页面。
        let sparse = probes.count < 3
        let rowStep = sparse ? 1 : max(1, body.count / 96)
        let allowedChanged = sparse ? 0 : (body.count + rowStep - 1) / rowStep / 8
        func matches(at offset: Int) -> Bool {
            var misses = 0
            for (y, band) in probes {
                if stored(offset + y).difference(from: query[y], band: band) > 6 ||
                    stored(offset + y + 3).difference(from: query[y + 3], band: band) > 6 {
                    misses += 1
                    if misses > allowedMisses { return false }
                }
            }
            let checkRows = stride(from: body.lowerBound, to: body.upperBound, by: rowStep)
            var changed = 0
            for y in checkRows {
                let past = stored(offset + y)
                if bands.contains(where: { past.difference(from: query[y], band: $0) > 8 }) {
                    changed += 1
                    if changed > allowedChanged { return false }
                }
            }
            return true
        }
        // 位置未知时从头找；否则由近及远：从预测位置（限制在可回看范围内）向两侧交替展开。只有一处调用 matches，避免被内联成多份
        let lo = near.map { max(0, $0 > Int.min + maxDistance ? $0 - maxDistance : 0) } ?? 0
        let hi = near.map { min(frontierOffset - 1, $0 < Int.max - maxDistance ? $0 + maxDistance : frontierOffset - 1) } ?? frontierOffset - 1
        guard lo <= hi else { return nil }
        let start = near.map { min(max($0, lo), hi) } ?? lo
        var k = 0
        while true {
            // 第 k 个候选：从头找时依次往后；否则 start、start-1、start+1、start-2……越界的一侧跳过
            let offset: Int
            if near == nil {
                offset = lo + k
                guard offset <= hi else { return nil }
            } else {
                let step = (k + 1) / 2, candidate = k % 2 == 1 ? start - step : start + step
                guard start - step >= lo || start + step <= hi else { return nil }
                if candidate < lo || candidate > hi { k += 1; continue }
                offset = candidate
            }
            if matches(at: offset) { return offset }
            k += 1
        }
    }

    private static func edgeProbes(in rows: [Row], body: Range<Int>, bands: [Int]) -> [(Int, Int)] {
        var probes: [(Int, Int)] = []
        let end = body.upperBound - 3, span = end - body.lowerBound
        for part in 0..<12 {
            let lo = body.lowerBound + span * part / 12, hi = body.lowerBound + span * (part + 1) / 12
            var best: (row: Int, band: Int)?, contrast = 7
            for y in lo..<hi {
                for band in bands {
                    let difference = rows[y].difference(from: rows[y + 3], band: band)
                    if difference > contrast { contrast = difference; best = (y, band) }
                }
            }
            if let best { probes.append(best) }
        }
        return probes
    }
}
