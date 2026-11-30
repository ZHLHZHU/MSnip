import CoreGraphics
import CoreText
import Foundation

/// 选区录屏交互回显合成器（零外部依赖）：
/// 在导出 GIF / MP4 的帧上实时叠加「鼠标点击扩散波纹」与「修饰快捷键胶囊角标」，
/// 无交互发生时走 O(1) 零拷贝直通，不额外分配任何位图缓冲。
public final class RecordingOverlayCompositor: @unchecked Sendable {
    public struct ClickRipple: Sendable {
        public let normalizedX: CGFloat // 0...1 相对选区宽度
        public let normalizedY: CGFloat // 0...1 相对选区顶部高度
        public let isRightClick: Bool
        public let timestamp: TimeInterval

        public init(normalizedX: CGFloat, normalizedY: CGFloat, isRightClick: Bool, timestamp: TimeInterval) {
            self.normalizedX = normalizedX
            self.normalizedY = normalizedY
            self.isRightClick = isRightClick
            self.timestamp = timestamp
        }
    }

    public struct KeyBadge: Sendable {
        public let label: String
        public let timestamp: TimeInterval

        public init(label: String, timestamp: TimeInterval) {
            self.label = label
            self.timestamp = timestamp
        }
    }

    public static let rippleDuration: TimeInterval = 0.46
    public static let keyBadgeDuration: TimeInterval = 1.15
    public static let laserStrokeDuration: TimeInterval = 2.6
    private static let sRGB = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    private let lock = NSLock()
    private var _isEnabled: Bool
    private var _logicalSize: CGSize = .zero
    private var ripples: [ClickRipple] = []
    private var latestKeyBadge: KeyBadge?
    private var liveAnnotations: [RecordingLiveAnnotation] = []

    public init(isEnabled: Bool = true) {
        self._isEnabled = isEnabled
    }

    public func setLogicalSize(_ size: CGSize) {
        lock.lock()
        _logicalSize = size
        lock.unlock()
    }

    public var isEnabled: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _isEnabled }
        set {
            lock.lock()
            _isEnabled = newValue
            if !newValue {
                ripples.removeAll()
                latestKeyBadge = nil
            }
            lock.unlock()
        }
    }

    public func recordClick(normalizedX: CGFloat, normalizedY: CGFloat, isRightClick: Bool, at timestamp: TimeInterval) {
        guard (0.0...1.0).contains(normalizedX), (0.0...1.0).contains(normalizedY) else { return }
        lock.lock()
        defer { lock.unlock() }
        guard _isEnabled else { return }
        ripples.removeAll { timestamp - $0.timestamp > Self.rippleDuration }
        if ripples.count >= 12 { ripples.removeFirst() }
        ripples.append(ClickRipple(
            normalizedX: normalizedX,
            normalizedY: normalizedY,
            isRightClick: isRightClick,
            timestamp: timestamp
        ))
    }

    public func recordKeyBadge(_ label: String, at timestamp: TimeInterval) {
        guard !label.isEmpty else { return }
        lock.lock()
        defer { lock.unlock() }
        guard _isEnabled else { return }
        latestKeyBadge = KeyBadge(label: label, timestamp: timestamp)
    }

    /// 用当前标注快照原子替换合成层列表（预览与编码共用同一时间轴，天然同步撤销 / 重做 / 清空）
    public func setAnnotations(_ items: [RecordingLiveAnnotation]) {
        lock.lock()
        liveAnnotations = items
        lock.unlock()
    }

    public func beginLiveStroke(normalizedPoint pt: CGPoint, isLaser: Bool, at timestamp: TimeInterval) {
        lock.lock()
        defer { lock.unlock() }
        if liveAnnotations.count >= 80 { liveAnnotations.removeFirst() }
        liveAnnotations.append(RecordingLiveAnnotation(
            kind: .pen([pt]),
            color: RGBAColor(245, 59, 89),
            lineWidth: 3.2,
            isAutoFade: isLaser,
            updatedAt: timestamp
        ))
    }

    public func appendLiveStrokePoint(_ pt: CGPoint, at timestamp: TimeInterval) {
        lock.lock()
        defer { lock.unlock() }
        guard !liveAnnotations.isEmpty else { return }
        let idx = liveAnnotations.count - 1
        if case .pen(var pts) = liveAnnotations[idx].kind {
            pts.append(pt)
            liveAnnotations[idx].kind = .pen(pts)
            liveAnnotations[idx].updatedAt = timestamp
        }
    }

    public func clearLiveStrokes() {
        lock.lock()
        liveAnnotations.removeAll()
        lock.unlock()
    }

    /// 快速探测当前时间点是否存在活跃点击波纹、按键角标或实时标注（用于 MP4 无特效帧零拷贝 CVPixelBuffer 直通）
    public func hasActiveVisuals(at timestamp: TimeInterval) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if liveAnnotations.contains(where: { $0.isVisible(at: timestamp, fadeDuration: Self.laserStrokeDuration) }) {
            return true
        }
        guard _isEnabled else { return false }
        if ripples.contains(where: { timestamp >= $0.timestamp && (timestamp - $0.timestamp) <= Self.rippleDuration }) {
            return true
        }
        if let b = latestKeyBadge, timestamp >= b.timestamp, (timestamp - b.timestamp) <= Self.keyBadgeDuration {
            return true
        }
        return false
    }

    /// 检查点击波纹或快捷键角标是否正在动画或刚刚过期消退（用于静止画面录屏定时刷新并清除残影）
    public func pollTransientHUD(at timestamp: TimeInterval) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard _isEnabled else { return false }
        let beforeRipples = ripples.count
        ripples.removeAll { timestamp - $0.timestamp > Self.rippleDuration }
        var changedOrActive = (ripples.count != beforeRipples) || !ripples.isEmpty
        if let b = latestKeyBadge {
            if timestamp - b.timestamp > Self.keyBadgeDuration {
                latestKeyBadge = nil
                changedOrActive = true
            } else if timestamp >= b.timestamp {
                changedOrActive = true
            }
        }
        return changedOrActive
    }

    struct Overlay {
        let ripples: [ClickRipple]
        let badge: KeyBadge?
        let annotations: [RecordingLiveAnnotation]
        let logicalSize: CGSize
        let timestamp: TimeInterval
    }

    /// 一次取出同一时间点的可见元素，绘制期间不占用交互事件锁。
    func activeOverlay(at timestamp: TimeInterval) -> Overlay? {
        lock.lock(); defer { lock.unlock() }
        liveAnnotations.removeAll { $0.isAutoFade && !$0.isDraft && timestamp - $0.updatedAt > Self.laserStrokeDuration }
        ripples.removeAll { timestamp - $0.timestamp > Self.rippleDuration }
        let visibleRipples = _isEnabled ? ripples.filter { timestamp >= $0.timestamp } : []
        let badge = latestKeyBadge.flatMap { _isEnabled && (0...Self.keyBadgeDuration).contains(timestamp - $0.timestamp) ? $0 : nil }
        guard !visibleRipples.isEmpty || badge != nil || !liveAnnotations.isEmpty else { return nil }
        return Overlay(ripples: visibleRipples, badge: badge, annotations: liveAnnotations, logicalSize: _logicalSize, timestamp: timestamp)
    }

    public func compositeIfNeeded(onto frame: CGImage, at timestamp: TimeInterval) -> CGImage {
        guard let overlay = activeOverlay(at: timestamp) else { return frame }
        let w = frame.width
        let h = frame.height
        guard w >= 16, h >= 16,
              let ctx = CGContext(
                  data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                  space: Self.sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else { return frame }

        ctx.interpolationQuality = .none
        ctx.draw(frame, in: CGRect(x: 0, y: 0, width: w, height: h))

        Self.draw(overlay, in: ctx, width: w, height: h)
        return ctx.makeImage() ?? frame
    }

    static func draw(_ snapshot: Overlay, in ctx: CGContext, width w: Int, height h: Int) {
        let timestamp = snapshot.timestamp
        ctx.saveGState()
        defer { ctx.restoreGState() }
        // 切换至左上角原点像素坐标系绘制叠加层
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        let uiScale = max(1.0, min(2.4, CGFloat(min(w, h)) / 360.0))

        // 1) 渲染扩散鼠标点击波纹（左键亮青/珊瑚红双环，右键琥珀橙环）
        for r in snapshot.ripples {
            let progress = CGFloat(min(1.0, max(0.0, (timestamp - r.timestamp) / Self.rippleDuration)))
            let eased = 1.0 - pow(1.0 - progress, 2.4)
            let alpha = (1.0 - progress) * 0.88
            let cx = r.normalizedX * CGFloat(w)
            let cy = r.normalizedY * CGFloat(h)
            let radius = (8.0 + eased * 24.0) * uiScale

            ctx.saveGState()
            let stroke = r.isRightClick
                ? CGColor(srgbRed: 1.0, green: 0.62, blue: 0.08, alpha: alpha)
                : CGColor(srgbRed: 0.06, green: 0.78, blue: 1.0, alpha: alpha)
            let fill = r.isRightClick
                ? CGColor(srgbRed: 1.0, green: 0.62, blue: 0.08, alpha: alpha * 0.22)
                : CGColor(srgbRed: 0.06, green: 0.78, blue: 1.0, alpha: alpha * 0.22)
            let box = CGRect(x: cx - radius, y: cy - radius, width: radius * 2, height: radius * 2)
            ctx.setFillColor(fill)
            ctx.fillEllipse(in: box)
            ctx.setStrokeColor(stroke)
            ctx.setLineWidth(max(2.0, 2.6 * uiScale))
            ctx.strokeEllipse(in: box)
            ctx.restoreGState()
        }

        // 2) 渲染录屏实时演示标注（画笔 / 激光 / 荧光笔 / 箭头 / 矩形 / 椭圆 / 步骤序号 / 文字 / 聚光灯）
        if !snapshot.annotations.isEmpty {
            let drawScale = snapshot.logicalSize.width > 1.0 ? (CGFloat(w) / snapshot.logicalSize.width) : uiScale
            RecordingAnnotationRenderer.draw(
                snapshot.annotations,
                at: timestamp,
                fadeDuration: Self.laserStrokeDuration,
                in: ctx,
                size: CGSize(width: w, height: h),
                scale: drawScale
            )
        }

        // 3) 渲染底部居中的修饰快捷键回显胶囊（如 `⌘C` / `⇧⌘P`）
        if let badge = snapshot.badge {
            let age = timestamp - badge.timestamp
            let fadeStart = Self.keyBadgeDuration - 0.26
            let alpha: CGFloat = age > fadeStart
                ? CGFloat(max(0.0, (Self.keyBadgeDuration - age) / 0.26))
                : 1.0
            drawKeyBadge(badge.label, alpha: alpha, width: CGFloat(w), height: CGFloat(h), scale: uiScale, in: ctx)
        }
    }

    private static func drawKeyBadge(_ text: String, alpha: CGFloat, width: CGFloat, height: CGFloat, scale: CGFloat, in ctx: CGContext) {
        let fontPt = round(15.0 * scale)
        let ctFont = CTFontCreateWithName("Menlo-Bold" as CFString, fontPt, nil)
        let fgColor = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: alpha)
        let attrs: [CFString: Any] = [kCTFontAttributeName: ctFont, kCTForegroundColorAttributeName: fgColor]
        guard let attrStr = CFAttributedStringCreate(kCFAllocatorDefault, text as CFString, attrs as CFDictionary) else { return }
        let line = CTLineCreateWithAttributedString(attrStr)
        var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
        let textW = CGFloat(CTLineGetTypographicBounds(line, &ascent, &descent, &leading))
        let textH = ascent + descent

        let padX = 12.0 * scale, padY = 6.0 * scale
        let bw = ceil(textW + padX * 2), bh = ceil(textH + padY * 2)
        let bx = (width - bw) * 0.5, by = max(8.0, height - bh - 14.0 * scale)
        let path = CGPath(roundedRect: CGRect(x: bx, y: by, width: bw, height: bh), cornerWidth: 8.0 * scale, cornerHeight: 8.0 * scale, transform: nil)

        ctx.saveGState()
        ctx.setFillColor(CGColor(srgbRed: 0.08, green: 0.09, blue: 0.12, alpha: 0.86 * alpha))
        ctx.addPath(path); ctx.fillPath()
        ctx.setStrokeColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 0.24 * alpha))
        ctx.setLineWidth(max(1.0, 1.0 * scale))
        ctx.addPath(path); ctx.strokePath()
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: bx + (bw - textW) * 0.5, y: by + (bh + ascent - descent) * 0.5)
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }
}
