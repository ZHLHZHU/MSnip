import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// 屏幕大部分静止时，写入首帧和之后每帧的变化矩形。仅处理可无损调色的不透明画面。
/// 任一条件不满足，调用方用原来的逐帧 ImageIO 编码器从暂存文件重新导出。
enum SparseGIF {
    struct Frame {
        let rgba: Data
        let image: CGImage
        let properties: CFDictionary
    }

    /// 512 槽定长开放寻址调色板集合：不透明像素 alpha 恒为 0xFF（非零），零动态扩容且免除 `Set<UInt32>` 泛型膨胀
    private struct PaletteTable {
        private var slots = [UInt32](repeating: 0, count: 512)
        private(set) var count = 0

        mutating func insert(_ color: UInt32) -> Bool {
            var idx = Int((color &* 2_654_435_761) >> 23) & 511
            while true {
                let existing = slots[idx]
                if existing == color { return true }
                if existing == 0 {
                    guard count < 255 else { return false }
                    slots[idx] = color
                    count += 1
                    return true
                }
                idx = (idx + 1) & 511
            }
        }
    }

    @inline(never)
    static func encode(frameCount: Int, byteBudget: Int, read: (Int) -> Frame?) -> Data? {
        let buffer = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(buffer, UTType.gif.identifier as CFString, frameCount, nil) else { return nil }
        let properties: [CFString: Any] = [kCGImagePropertyGIFLoopCount: 0, kCGImagePropertyGIFHasGlobalColorMap: false]
        CGImageDestinationSetProperties(destination, [kCGImagePropertyGIFDictionary: properties] as CFDictionary)

        var previous: Data?
        var palette = PaletteTable()
        var regions: [CGRect] = []
        var remaining = byteBudget
        for i in 0..<frameCount {
            let added = autoreleasepool {
                guard let frame = read(i) else { return false }
                let w = frame.image.width, h = frame.image.height
                let rect = previous.map { difference(frame.rgba, $0, width: w, height: h) }
                    ?? CGRect(x: 0, y: 0, width: w, height: h)
                // 上限也约束内存中的编码结果；大范围变化直接走流式整帧编码。
                remaining -= Int(rect.width * rect.height) * 4
                guard remaining >= 0, acceptsColors(frame.rgba, width: w, rect: rect, palette: &palette),
                      let patch = frame.image.cropping(to: rect) else { return false }
                CGImageDestinationAddImage(destination, patch, frame.properties)
                regions.append(rect)
                previous = frame.rgba
                return true
            }
            guard added else { return nil }
        }
        guard CGImageDestinationFinalize(destination) else { return nil }
        var data = buffer as Data
        guard positionFrames(in: &data, regions: regions) else { return nil }
        return data
    }

    /// RGBA 行和 CGImage 裁切都从顶行起算。完全相同的帧仍写一个像素以保留帧数和独立时长。
    private static func difference(_ current: Data, _ previous: Data, width: Int, height: Int) -> CGRect {
        current.withUnsafeBytes { (a: UnsafeRawBufferPointer) in
            previous.withUnsafeBytes { (b: UnsafeRawBufferPointer) in
                var left = width, right = -1, top = height, bottom = -1
                for y in 0..<height {
                    let row = y * width * 4
                    guard memcmp(a.baseAddress! + row, b.baseAddress! + row, width * 4) != 0 else { continue }
                    func equal(_ x: Int) -> Bool {
                        let offset = row + x * 4
                        return a.loadUnaligned(fromByteOffset: offset, as: UInt32.self) == b.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
                    }
                    var x = 0
                    while x < left && equal(x) { x += 1 }
                    left = x
                    x = width - 1
                    while x > right && equal(x) { x -= 1 }
                    right = x
                    top = min(top, y)
                    bottom = y
                }
                if right < 0 { return CGRect(x: 0, y: 0, width: 1, height: 1) }
                return CGRect(x: left, y: top, width: right - left + 1, height: bottom - top + 1)
            }
        }
    }

    /// 检查首帧和变化区域的原色，给 ImageIO 预留一个透明索引。色数过多时整帧取色，避免恢复旧背景时留下色差。
    private static func acceptsColors(_ rgba: Data, width: Int, rect: CGRect, palette: inout PaletteTable) -> Bool {
        rgba.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
            var last: UInt32?
            for y in Int(rect.minY)..<Int(rect.maxY) {
                for x in Int(rect.minX)..<Int(rect.maxX) {
                    let offset = (y * width + x) * 4
                    let color = bytes.loadUnaligned(fromByteOffset: offset, as: UInt32.self)
                    if last == color { continue }
                    guard bytes[offset + 3] == 255, palette.insert(color) else { return false }
                    last = color
                }
            }
            return true
        }
    }

    /// ImageIO 能编码不同尺寸的帧，但把每帧放在 (0,0) 并清屏。只改自产 GIF 的图像位置和
    /// Graphic Control Extension 的 disposal 位；调色板、LZW、时长和循环全部沿用 ImageIO 输出。
    @inline(never)
    private static func positionFrames(in data: inout Data, regions: [CGRect]) -> Bool {
        let count = data.count
        guard count >= 13 else { return false }
        return data.withUnsafeMutableBytes { raw -> Bool in
            let b = raw.bindMemory(to: UInt8.self)
            guard b[0] == 0x47, b[1] == 0x49, b[2] == 0x46 else { return false } // "GIF"
            func tableByteCount(_ flags: UInt8) -> Int { flags & 0x80 == 0 ? 0 : 3 << (Int(flags & 7) + 1) }
            var offset = 13 + tableByteCount(b[10])
            var frameIndex = 0
            var controlOffset = -1
            while offset < count {
                switch b[offset] {
                case 0x3B: return frameIndex == regions.count && offset == count - 1
                case 0x21: // 扩展块，含循环次数和逐帧时长
                    guard offset + 2 < count else { return false }
                    if b[offset + 1] == 0xF9 {
                        guard b[offset + 2] == 4, offset + 7 < count else { return false }
                        controlOffset = offset + 3
                    }
                    offset += 2
                case 0x2C: // 图像描述符、可选局部色表、LZW 最小码宽
                    guard offset + 10 < count, frameIndex < regions.count, controlOffset >= 0 else { return false }
                    let rect = regions[frameIndex]
                    func word(_ n: Int) -> Int { Int(b[n]) | Int(b[n + 1]) << 8 }
                    guard word(offset + 1) == 0, word(offset + 3) == 0,
                          word(offset + 5) == Int(rect.width), word(offset + 7) == Int(rect.height) else { return false }
                    let x = Int(rect.minX), y = Int(rect.minY)
                    b[offset + 1] = UInt8(truncatingIfNeeded: x)
                    b[offset + 2] = UInt8(x >> 8)
                    b[offset + 3] = UInt8(truncatingIfNeeded: y)
                    b[offset + 4] = UInt8(y >> 8)
                    b[controlOffset] = (b[controlOffset] & ~0x1C) | 0x04 // disposal 1：保留画布
                    frameIndex += 1
                    controlOffset = -1
                    offset += 11 + tableByteCount(b[offset + 9])
                default: return false
                }
                // 扩展和图像数据均由连续的长度前缀子块组成，0 表示结束。
                while offset < count && b[offset] != 0 { offset += 1 + Int(b[offset]) }
                guard offset < count else { return false }
                offset += 1
            }
            return false
        }
    }
}
