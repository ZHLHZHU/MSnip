import CoreGraphics
import CoreVideo
import Foundation

/// 编码器接收的视频帧统计。封装时补的尾帧单独处理，不重复计入。
public struct MP4FrameStatistics: Sendable, Equatable {
    public private(set) var received = 0
    public private(set) var written = 0
    public private(set) var backpressureDrops = 0
    public private(set) var failures = 0

    enum Outcome { case written, backpressure, failed }

    mutating func record(_ outcome: Outcome) {
        received += 1
        switch outcome {
        case .written: written += 1
        case .backpressure: backpressureDrops += 1
        case .failed: failures += 1
        }
    }
}

/// 同尺寸 BGRA 帧只复制一次到编码池，再直接在目标缓冲上画波纹、笔迹和按键角标。
/// SCStream 的源帧可能仍被 WindowServer 复用，始终只读锁定。
enum MP4FramePipeline {
    private static let sRGB = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    static func draw(_ overlay: RecordingOverlayCompositor.Overlay, ontoCopyOf source: CVPixelBuffer,
                     from pool: CVPixelBufferPool) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess, let target = buffer else { return nil }
        let width = CVPixelBufferGetWidth(source), height = CVPixelBufferGetHeight(source)
        guard CVPixelBufferGetPixelFormatType(target) == kCVPixelFormatType_32BGRA,
              CVPixelBufferGetWidth(target) == width, CVPixelBufferGetHeight(target) == height else { return nil }
        guard CVPixelBufferLockBaseAddress(source, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(source, .readOnly) }
        guard CVPixelBufferLockBaseAddress(target, []) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(target, []) }
        let srcStride = CVPixelBufferGetBytesPerRow(source), dstStride = CVPixelBufferGetBytesPerRow(target)
        let rowBytes = width * 4
        guard let src = CVPixelBufferGetBaseAddress(source), let dst = CVPixelBufferGetBaseAddress(target),
              srcStride >= rowBytes, dstStride >= rowBytes else { return nil }
        if srcStride == rowBytes && dstStride == rowBytes {
            dst.copyMemory(from: src, byteCount: rowBytes * height)
        } else {
            for row in 0..<height {
                dst.advanced(by: row * dstStride).copyMemory(from: src.advanced(by: row * srcStride), byteCount: rowBytes)
            }
        }
        CVBufferRemoveAllAttachments(target)
        CVBufferPropagateAttachments(source, target)
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let ctx = CGContext(data: dst, width: width, height: height, bitsPerComponent: 8, bytesPerRow: dstStride,
                                  space: CVImageBufferGetColorSpace(source)?.takeUnretainedValue() ?? sRGB, bitmapInfo: bitmapInfo) else { return nil }
        RecordingOverlayCompositor.draw(overlay, in: ctx, width: width, height: height)
        return target
    }
}
