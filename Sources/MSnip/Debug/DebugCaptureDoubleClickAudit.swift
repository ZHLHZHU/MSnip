#if DEBUG
import AppKit
import MSnipCore

/// 用合成图片和 AppKit 鼠标事件检查双击路由，不抓屏、不写剪贴板、不创建贴图或启动录屏。
@MainActor
enum DebugCaptureDoubleClickAudit {
    static func run() -> [String] {
        guard let screen = NSScreen.main,
              let context = CGContext(
                data: nil, width: Int(screen.frame.width * 2), height: Int(screen.frame.height * 2),
                bitsPerComponent: 8, bytesPerRow: 0, space: ColorSpaces.sRGB,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ), let image = context.makeImage() else { return ["Missing double-click fixture"] }
        let snapshot = ScreenSnapshot(screen: screen, displayID: 0, cgImage: image)
        let detector = RegionDetector(windows: [], chrome: .empty, primaryScreenHeight: screen.frame.height)
        let selection = CGRect(x: 20, y: 20, width: 200, height: 140)
        let blank = CGPoint(x: 100, y: 100)
        var failures: [String] = []
        func expect(_ ok: Bool, _ message: String) { if !ok { failures.append(message) } }
        func makeView(_ action: CaptureDoubleClickAction) -> OverlayView {
            let view = OverlayView(
                snapshot: snapshot, regionDetector: detector, initialColorIndex: 0, initialLineWidth: 3,
                colorCopyFormat: .hex, showShortcutTips: false, lastHistorySelection: nil, pinHint: ""
            )
            view.autoSnapEnabled = false
            view.captureDoubleClickAction = action
            view.selection = selection
            return view
        }
        func click(_ view: OverlayView, at point: CGPoint = CGPoint(x: 100, y: 100), count: Int = 2, flags: NSEvent.ModifierFlags = []) {
            guard let event = NSEvent.mouseEvent(
                with: .leftMouseDown, location: view.convert(point, to: nil), modifierFlags: flags,
                timestamp: 0, windowNumber: 0, context: nil, eventNumber: 1, clickCount: count, pressure: 1
            ) else { failures.append("Missing synthetic mouse event"); return }
            view.mouseDown(with: event)
        }
        for action in CaptureDoubleClickAction.allCases {
            autoreleasepool {
                let view = makeView(action)
                var deliveries: [String] = []
                view.onFinishCopy = { image, scale, rect in
                    deliveries.append("copy")
                    expect(image.width == 400 && image.height == 280 && scale == 2 && rect == selection,
                           "Double-click copy must preserve Retina pixels and selection bounds")
                }
                view.onFinishPin = { image, scale, origin, _, rect, _ in
                    deliveries.append("pin")
                    expect(image.width == 400 && image.height == 280 && scale == 2 && origin == selection.origin && rect == selection,
                           "Double-click pin must preserve Retina pixels, bounds and placement")
                }
                click(view, at: blank)
                expect(deliveries == [action.rawValue], "Blank-space double-click must deliver the configured action exactly once")
                view.toolbar.rebuildItems()
                let copyTip = view.toolbar.items.first { if case .confirmCopy = $0.action { return true }; return false }?.tooltip
                let pinTip = view.toolbar.items.first { if case .pin = $0.action { return true }; return false }?.tooltip
                let hint = L("复制到剪贴板 (%@ / ↩ / 双击选区空白处)", view.keyUpper(.copy))
                expect((copyTip == hint) == (action == .copy), "Copy tooltip must follow the selected double-click action")
                let pinHint = L("贴到桌面 (%@ / 双击选区空白处)", view.keyUpper(.pin))
                expect((pinTip == pinHint) == (action == .pin), "Pin tooltip must follow the selected double-click action")
                deliveries.removeAll()
                if let enter = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
                                               windowNumber: 0, context: nil, characters: "\r", charactersIgnoringModifiers: "\r",
                                               isARepeat: false, keyCode: 36) {
                    view.keyDown(with: enter)
                    expect(deliveries == ["copy"], "Enter must copy regardless of the double-click preference")
                } else { failures.append("Missing Enter event") }
                deliveries.removeAll()
                view.handleToolbarAction(.confirmCopy)
                view.handleToolbarAction(.pin)
                expect(deliveries == ["copy", "pin"], "Toolbar copy and pin must remain independent of the double-click preference")
                view.clearSessionCallbacks()
            }
            for scenario in ["single", "outside", "annotation", "handle", "text", "step", "eraser", "option", "recording", "editText"] {
                autoreleasepool {
                    let view = makeView(action)
                    var outputs: [String] = []
                    view.onFinishCopy = { _, _, _ in outputs.append("copy") }
                    view.onFinishPin = { _, _, _, _, _, _ in outputs.append("pin") }
                    view.onStartRecording = { _, _, _ in outputs.append("recording") }
                    var point = blank
                    switch scenario {
                    case "annotation", "handle":
                        view.doc.append(Annotation(payload: .line(from: CGPoint(x: 40, y: 40), to: CGPoint(x: 150, y: 40)), style: AnnotationStyle()))
                        point = CGPoint(x: scenario == "handle" ? 40 : 80, y: 40)
                        if scenario == "handle" { view.selectedObjectIndex = 0 }
                    case "text": view.activeTool = .text
                    case "step": view.activeTool = .step
                    case "eraser": view.activeTool = .eraser
                    case "recording": view.toolbar.isRecordingMode = true
                    case "outside": point = CGPoint(x: 300, y: 200)
                    case "editText":
                        view.doc.append(Annotation(payload: .text(origin: CGPoint(x: 40, y: 40), content: "Fixture", measuredSize: CGSize(width: 80, height: 24)), style: AnnotationStyle()))
                        point = CGPoint(x: 60, y: 50)
                    default: break
                    }
                    click(view, at: point, count: scenario == "single" ? 1 : 2, flags: scenario == "option" ? .option : [])
                    expect(outputs == (scenario == "recording" ? ["recording"] : []),
                           "Double-click preference must preserve \(scenario) interaction")
                    if scenario == "editText" { expect(view.editingExistingIndex == 0, "Double-click text must reopen the existing annotation") }
                    view.cancelTextEditing()
                    view.clearSessionCallbacks()
                }
            }
        }
        if failures.isEmpty { print("[double-click-audit] Defaults, copy/pin routing, Retina output, tooltips and editing/recording interactions passed.") }
        return failures
    }
}
#endif
