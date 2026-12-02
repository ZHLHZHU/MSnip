import AppKit
import ApplicationServices
import Foundation
import MSnipCore
import QuartzCore

/// 鼠标划词自动浮出悬浮译标控制器（零剪贴板触碰、关闭时零全局监听与零窗口常驻）
@MainActor
final class SelectionBubbleController: NSObject {
    var isSuppressed: (() -> Bool)?
    var onTranslateSelection: ((String, NSRunningApplication?, NSPoint) -> Void)?
    var onOpenSettings: (() -> Void)?
    var onDisableBubble: (() -> Void)?

    private var isFeatureEnabled = false
    private var dragMonitor: Any?
    private var dismissGlobalMonitor: Any?
    private var dismissLocalMonitor: Any?
    private var appSwitchObserver: NSObjectProtocol?
    private var appearanceObserver: NSObjectProtocol?

    private var downPoint: NSPoint?
    private var downUptime: TimeInterval = 0
    private var downPID: pid_t?
    private var downHadModifiers = false
    private var downOnChrome = false
    private var downExistingSelection: String?
    private var inspectWorkItem: DispatchWorkItem?

    private var panel: SelectionBubblePanel?
    private var autoHideWorkItem: DispatchWorkItem?
    private var pendingText: String?
    private weak var pendingApp: NSRunningApplication?
    private var pendingAnchor: NSPoint = .zero
    private var isContextMenuOpen = false

    func syncEnabled(_ enabled: Bool) {
        isFeatureEnabled = enabled
        let shouldMonitor = enabled && AXIsProcessTrusted()
        if shouldMonitor {
            installDragMonitorIfNeeded()
        } else {
            teardownAll()
        }
    }

    func dismissImmediate() {
        inspectWorkItem?.cancel(); inspectWorkItem = nil
        hideBubble()
    }

    func shutdown() {
        teardownAll()
    }

    // MARK: - Global Gesture Monitoring

    private func installDragMonitorIfNeeded() {
        guard dragMonitor == nil else { return }
        dragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .leftMouseUp]) { [weak self] event in
            MainActor.assumeIsolated {
                self?.handleGlobalMouseEvent(event)
            }
        }
    }

    private func teardownAll() {
        inspectWorkItem?.cancel(); inspectWorkItem = nil
        hideBubble()
        if let m = dragMonitor { NSEvent.removeMonitor(m); dragMonitor = nil }
        resetMouseDownState()
    }

    private func resetMouseDownState() {
        downPoint = nil; downUptime = 0; downPID = nil
        downHadModifiers = false; downOnChrome = false; downExistingSelection = nil
    }

    private func handleGlobalMouseEvent(_ event: NSEvent) {
        guard isFeatureEnabled, AXIsProcessTrusted() else { teardownAll(); return }
        if isSuppressed?() == true {
            dismissImmediate()
            resetMouseDownState()
            return
        }

        let mouseLoc = NSEvent.mouseLocation
        switch event.type {
        case .leftMouseDown:
            hideBubble()
            inspectWorkItem?.cancel(); inspectWorkItem = nil
            guard let frontApp = SelectionTextGrabber.currentExternalFrontmostApp(),
                  !TextTranslationPipeline.isSensitiveBundleID(frontApp.bundleIdentifier) else {
                resetMouseDownState()
                return
            }
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            let hasMod = !flags.intersection([.command, .control, .option]).isEmpty
            let pid = frontApp.processIdentifier
            downPoint = mouseLoc
            downUptime = ProcessInfo.processInfo.systemUptime
            downPID = pid
            downHadModifiers = hasMod
            downOnChrome = hasMod ? true : SelectionTextGrabber.isChromeElement(pid: pid, atScreenPoint: mouseLoc)
            downExistingSelection = (hasMod || downOnChrome) ? nil : SelectionTextGrabber.peekSelectedTextViaAX(pid: pid, atScreenPoint: mouseLoc)

        case .leftMouseUp:
            guard let startPt = downPoint, let startPID = downPID else { return }
            let duration = ProcessInfo.processInfo.systemUptime - downUptime
            let dist = hypot(mouseLoc.x - startPt.x, mouseLoc.y - startPt.y)
            let clickCount = event.clickCount
            let hadMod = downHadModifiers
            let onChrome = downOnChrome
            let beforeSel = downExistingSelection
            resetMouseDownState()

            guard !onChrome,
                  SelectionGestureFilter.shouldInspect(
                      dragDistance: dist,
                      durationSeconds: duration,
                      clickCount: clickCount,
                      hasDisqualifyingModifiers: hadMod
                  ) else { return }

            inspectWorkItem?.cancel()
            let work = DispatchWorkItem { [weak self] in
                MainActor.assumeIsolated {
                    self?.inspectSelectionAfterMouseUp(
                        expectedPID: startPID,
                        cursorPoint: mouseLoc,
                        isMultiClick: clickCount >= 2,
                        beforeSelection: beforeSel
                    )
                }
            }
            inspectWorkItem = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: work)

        default:
            break
        }
    }

    private func inspectSelectionAfterMouseUp(
        expectedPID: pid_t,
        cursorPoint: NSPoint,
        isMultiClick: Bool,
        beforeSelection: String?
    ) {
        inspectWorkItem = nil
        guard isFeatureEnabled, isSuppressed?() != true, !SelectionTextGrabber.isBusy else { return }
        // 若用户刚松手就按下 ⌘/⌃/⌥（例如立刻 ⌘C 复制），直接跳过以免图标闪烁打扰
        let liveFlags = NSEvent.modifierFlags.intersection(.deviceIndependentFlagsMask)
        guard liveFlags.intersection([.command, .control, .option]).isEmpty else { return }
        guard let frontApp = SelectionTextGrabber.currentExternalFrontmostApp(),
              frontApp.processIdentifier == expectedPID,
              !TextTranslationPipeline.isSensitiveBundleID(frontApp.bundleIdentifier) else { return }

        guard let raw = SelectionTextGrabber.peekSelectedTextViaAX(pid: expectedPID, atScreenPoint: cursorPoint),
              SelectionGestureFilter.isValidBubbleSelection(raw) else { return }

        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !isMultiClick, let before = beforeSelection?.trimmingCharacters(in: .whitespacesAndNewlines), before == trimmed {
            return
        }
        showBubble(text: trimmed, sourceApp: frontApp, near: cursorPoint)
    }

    // MARK: - Bubble Window Lifecycle

    private func showBubble(text: String, sourceApp: NSRunningApplication, near cursor: NSPoint) {
        hideBubble()
        pendingText = text
        pendingApp = sourceApp
        pendingAnchor = cursor

        let screen = NSScreen.screens.first(where: { $0.frame.contains(cursor) }) ?? NSScreen.main ?? NSScreen.screens.first
        let vf = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let bubbleFrame = SelectionBubblePlacement.frame(near: cursor, screenVisibleFrame: vf, bubbleSize: SelectionBubbleView.preferredSize)

        let p = SelectionBubblePanel(
            contentRect: bubbleFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 3)
        p.isFloatingPanel = true
        p.hidesOnDeactivate = false
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        p.appearance = NSAppearance(named: ResultWindowChrome.prefersDarkAppearance ? .darkAqua : .aqua)

        let bubbleView = SelectionBubbleView(frame: NSRect(origin: .zero, size: SelectionBubbleView.preferredSize))
        bubbleView.onTrigger = { [weak self] in self?.triggerPendingTranslation() }
        bubbleView.onHoverChanged = { [weak self] hovering in
            guard let self else { return }
            if hovering {
                self.autoHideWorkItem?.cancel(); self.autoHideWorkItem = nil
            } else if !self.isContextMenuOpen {
                self.scheduleAutoHide(after: 1.8)
            }
        }
        bubbleView.onContextMenu = { [weak self, weak bubbleView] event in
            guard let self, let view = bubbleView else { return }
            self.presentContextMenu(for: view, event: event)
        }
        p.contentView = bubbleView
        bubbleView.wantsLayer = true
        p.alphaValue = 0
        p.orderFrontRegardless()
        if let layer = bubbleView.layer {
            let scaleAnim = CABasicAnimation(keyPath: "transform.scale")
            scaleAnim.fromValue = 0.88
            scaleAnim.toValue = 1.0
            scaleAnim.duration = 0.11
            scaleAnim.timingFunction = CAMediaTimingFunction(name: .easeOut)
            layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
            layer.position = CGPoint(x: bubbleView.bounds.midX, y: bubbleView.bounds.midY)
            layer.add(scaleAnim, forKey: "bubblePop")
        }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.11
            p.animator().alphaValue = 1
        }
        self.panel = p
        installDismissMonitors()
        scheduleAutoHide(after: 4.5)
    }

    private func triggerPendingTranslation() {
        let text = pendingText
        let app = pendingApp
        let anchor = pendingAnchor
        hideBubble()
        guard let text, !text.isEmpty else { return }
        onTranslateSelection?(text, app, anchor)
    }

    private func presentContextMenu(for view: NSView, event: NSEvent) {
        autoHideWorkItem?.cancel(); autoHideWorkItem = nil
        isContextMenuOpen = true
        let menu = NSMenu()
        let transItem = NSMenuItem(title: L("立即翻译"), action: #selector(menuTranslateClicked), keyEquivalent: "")
        transItem.target = self
        menu.addItem(transItem)

        let settingsItem = NSMenuItem(title: L("划词翻译设置…"), action: #selector(menuSettingsClicked), keyEquivalent: "")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let disableItem = NSMenuItem(title: L("关闭悬浮译标"), action: #selector(menuDisableClicked), keyEquivalent: "")
        disableItem.target = self
        menu.addItem(disableItem)

        NSMenu.popUpContextMenu(menu, with: event, for: view)
        isContextMenuOpen = false
        if panel != nil { scheduleAutoHide(after: 1.5) }
    }

    @objc private func menuTranslateClicked() { triggerPendingTranslation() }
    @objc private func menuSettingsClicked() { hideBubble(); onOpenSettings?() }
    @objc private func menuDisableClicked() { hideBubble(); onDisableBubble?() }

    private func installDismissMonitors() {
        dismissGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.rightMouseDown, .scrollWheel, .keyDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.hideBubble() }
        }
        dismissLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .keyDown]) { [weak self] event in
            guard let self, let p = self.panel else { return event }
            if event.window !== p { self.hideBubble() }
            return event
        }
        appSwitchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in self?.hideBubble() }
        }
        appearanceObserver = NotificationCenter.default.addObserver(
            forName: .msnipAppearanceDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let p = self?.panel else { return }
                p.appearance = NSAppearance(named: ResultWindowChrome.prefersDarkAppearance ? .darkAqua : .aqua)
                p.contentView?.needsDisplay = true
            }
        }
    }

    private func scheduleAutoHide(after seconds: TimeInterval) {
        autoHideWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated { self?.hideBubble() }
        }
        autoHideWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func hideBubble() {
        autoHideWorkItem?.cancel(); autoHideWorkItem = nil
        if let m = dismissGlobalMonitor { NSEvent.removeMonitor(m); dismissGlobalMonitor = nil }
        if let m = dismissLocalMonitor { NSEvent.removeMonitor(m); dismissLocalMonitor = nil }
        if let obs = appSwitchObserver { NSWorkspace.shared.notificationCenter.removeObserver(obs); appSwitchObserver = nil }
        if let obs = appearanceObserver { NotificationCenter.default.removeObserver(obs); appearanceObserver = nil }
        if let p = panel {
            if let v = p.contentView { FloatingTooltipHUD.hide(for: v) }
            p.orderOut(nil)
            p.contentView = nil
            panel = nil
        }
        pendingText = nil
        pendingApp = nil
    }
}

private final class SelectionBubblePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// 轻巧的 24×24 圆形悬浮译标徽章（深浅外观自适应，左键直翻、右键快捷设置/关闭）
final class SelectionBubbleView: NSView {
    static let preferredSize = NSSize(width: 24, height: 24)

    var onTrigger: (() -> Void)?
    var onHoverChanged: ((Bool) -> Void)?
    var onContextMenu: ((NSEvent) -> Void)?

    private var hovered = false { didSet { needsDisplay = true } }
    private var pressed = false { didSet { needsDisplay = true } }

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .pointingHand) }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach { removeTrackingArea($0) }
        addTrackingArea(NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        ))
    }

    override func mouseEntered(with event: NSEvent) {
        hovered = true
        onHoverChanged?(true)
        FloatingTooltipHUD.show(L("翻译选中文字（右键可关闭悬浮译标）"), anchorRectInView: bounds, of: self)
    }

    override func mouseExited(with event: NSEvent) {
        hovered = false
        pressed = false
        onHoverChanged?(false)
        FloatingTooltipHUD.hide(for: self)
    }

    override func mouseDown(with event: NSEvent) {
        pressed = true
        FloatingTooltipHUD.hide(for: self)
    }

    override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        pressed = false
        if inside { onTrigger?() }
    }

    override func rightMouseDown(with event: NSEvent) {
        FloatingTooltipHUD.hide(for: self)
        onContextMenu?(event)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { hovered = false; pressed = false; FloatingTooltipHUD.hide(for: self) }
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let r = bounds.insetBy(dx: 0.75, dy: 0.75)
        let path = CGPath(ellipseIn: r, transform: nil)
        ctx.saveGState()
        let bg = (pressed || hovered) ? ResultTheme.activeSoftFill : ResultTheme.cardSolid.withAlphaComponent(0.96)
        let border = (pressed || hovered) ? ResultTheme.accent.withAlphaComponent(0.65) : ResultTheme.borderStrong
        ctx.setFillColor(bg.cgColor)
        ctx.addPath(path); ctx.fillPath()
        ctx.setStrokeColor(border.cgColor)
        ctx.setLineWidth(1.0)
        ctx.addPath(path); ctx.strokePath()
        GeekTheme.drawSymbol("character.bubble", pointSize: 11.5, weight: .semibold, in: bounds, alpha: 0.98, tint: ResultTheme.accent)
        ctx.restoreGState()
    }
}
