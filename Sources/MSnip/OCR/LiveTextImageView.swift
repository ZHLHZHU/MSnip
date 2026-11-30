import AppKit
import CoreGraphics
import Foundation
import ImageIO
import MSnipCore
import VisionKit

/// 原生实况文本（Live Text）图像容器：
/// - 自动挂载系统 `ImageAnalysisOverlayView`，直接支持原图 `I` 光标划词复制与链接点击；
/// - 强制开启 `isSupplementaryInterfaceHidden = true` 隐藏右下角系统自带的「翻译/实况文本」冗余悬浮角标；
/// - 自己告诉系统原图实际画在哪（`contentsRect(for:)`）：按比例缩放留白时，高亮字块与拖选才能对准文字。
@MainActor
final class LiveTextImageView: NSView, ImageAnalysisOverlayViewDelegate {
    let imageView = NSImageView()
    private var overlay: ImageAnalysisOverlayView?
    private var analysisTask: Task<Void, Never>?

    var highlightBlocks: Bool = false {
        didSet {
            if let ov = overlay {
                ov.selectableItemsHighlighted = highlightBlocks
            }
        }
    }

    /// 原位识字模式开启后隐藏自身 `NSImageView` 绘制（`alphaValue = 0`），仅保留精确坐标追踪与实况划词交互，确保底层冻结截图 0 像素变化
    var hidesImageContent: Bool = false {
        didSet {
            imageView.alphaValue = hidesImageContent ? 0.0 : 1.0
        }
    }

    var hasSelection: Bool {
        if let ov = overlay {
            return ov.hasActiveTextSelection
        }
        return false
    }

    var selectedText: String {
        if let ov = overlay {
            return ov.selectedText
        }
        return ""
    }

    @discardableResult
    func copySelectionIfActive() -> Bool {
        guard hasSelection else { return false }
        if let ov = overlay, !ov.selectedText.isEmpty {
            ClipboardAndSave.copyText(ov.selectedText)
            return true
        }
        return NSApp.sendAction(#selector(NSText.copy(_:)), to: nil, from: nil)
    }

    init(scaling: NSImageScaling) {
        super.init(frame: .zero)
        imageView.frame = bounds
        imageView.autoresizingMask = [.width, .height]
        imageView.imageScaling = scaling
        imageView.imageAlignment = .alignCenter
        imageView.isEditable = false
        imageView.allowsCutCopyPaste = false
        addSubview(imageView)

        if ImageAnalyzer.isSupported {
            let ov = ImageAnalysisOverlayView(frame: bounds)
            ov.autoresizingMask = [.width, .height]
            ov.trackingImageView = imageView
            ov.preferredInteractionTypes = [.textSelection, .dataDetectors]
            ov.isSupplementaryInterfaceHidden = true
            ov.delegate = self
            addSubview(ov)
            overlay = ov
        }
    }

    @available(*, unavailable)
    required convenience init?(coder: NSCoder) { fatalError() }

    deinit {
        analysisTask?.cancel()
    }

    /// 系统图层即使设置了 `trackingImageView`，也按「原图铺满整个视图」换算字块位置（`contentsRect` 恒为整块）。
    /// 识字窗口左栏按比例缩放、上下或左右留白时，高亮框和拖选会整体偏进留白里，所以按 NSImageView 的缩放方式
    /// 算出原图实际所占区域（单位坐标，原图始终居中）。拉伸铺满时返回整块，与系统默认一致。
    func contentsRect(for overlayView: ImageAnalysisOverlayView) -> CGRect {
        let imageSize = imageView.image?.size ?? .zero
        switch imageView.imageScaling {
        case .scaleAxesIndependently:
            return CGRect(x: 0, y: 0, width: 1, height: 1)
        case .scaleProportionallyUpOrDown:
            return Geometry.aspectFitUnitRect(content: imageSize, container: overlayView.bounds.size)
        default:
            return Geometry.aspectFitUnitRect(content: imageSize, container: overlayView.bounds.size, allowUpscale: false)
        }
    }

    override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        overlay?.setContentsRectNeedsUpdate()
    }

    func setPreviewImageOnly(cgImage: CGImage, logicalSize: NSSize, highlightBlocks: Bool = false) {
        analysisTask?.cancel()
        self.highlightBlocks = highlightBlocks
        imageView.image = NSImage(cgImage: cgImage, size: logicalSize)
        if let ov = overlay {
            ov.analysis = nil
            ov.isSupplementaryInterfaceHidden = true
            ov.setContentsRectNeedsUpdate()
        }
    }

    /// 直接复用 `VisionTextExtractor` 已经跑完的 `ImageAnalysis`，零重复推理开销
    func applyPrecomputedAnalysis(_ analysisObj: AnyObject?, highlightBlocks: Bool) {
        self.highlightBlocks = highlightBlocks
        if let ov = overlay, let analysis = analysisObj as? ImageAnalysis {
            ov.analysis = analysis
            ov.isSupplementaryInterfaceHidden = true
            ov.selectableItemsHighlighted = highlightBlocks
            ov.setContentsRectNeedsUpdate()
        }
    }

    /// 供桌面贴图窗 (`PinWindow`) 独立异步挂载实况文本图层
    func configure(cgImage: CGImage, logicalSize: NSSize, highlightBlocks: Bool = false) {
        setPreviewImageOnly(cgImage: cgImage, logicalSize: logicalSize, highlightBlocks: highlightBlocks)
        guard ImageAnalyzer.isSupported, let ov = overlay else { return }

        analysisTask = Task { @MainActor [weak self, weak ov] in
            var cfg = ImageAnalyzer.Configuration([.text, .machineReadableCode])
            cfg.locales = ["zh-Hans", "zh-Hant", "en-US", "ja-JP"]
            guard let analysis = try? await SharedLiveAnalyzer.analyze(cgImage, configuration: cfg),
                  !Task.isCancelled,
                  let self, let ov else { return }
            ov.analysis = analysis
            ov.isSupplementaryInterfaceHidden = true
            ov.selectableItemsHighlighted = self.highlightBlocks
            ov.setContentsRectNeedsUpdate()
        }
    }

    func hasInteractiveItem(atWindowPoint windowPoint: NSPoint) -> Bool {
        guard let ov = overlay, ov.analysis != nil else { return false }
        let localPt = ov.convert(windowPoint, from: nil)
        guard ov.bounds.contains(localPt) else { return false }
        return ov.hasInteractiveItem(at: localPt)
    }

    func clearSelection() {
        if let ov = overlay {
            ov.resetSelection()
        }
    }

    #if DEBUG
    /// 仅供对位检查：`point` 的 y 从视图顶部量起（与系统图层 `hasText(at:)` 的约定一致，见 `LiveTextAlignmentAudit`）
    func debugHasText(atPointFromTop point: CGPoint) -> Bool {
        overlay?.hasText(at: point) ?? false
    }
    #endif

    func clearAll() {
        analysisTask?.cancel()
        analysisTask = nil
        highlightBlocks = false
        imageView.image = nil
        if let ov = overlay {
            ov.resetSelection()
            ov.analysis = nil
        }
    }
}
