#if DEBUG
import AppKit
import MSnipCore

/// 通过实际窗口和表单事件核对持久化次数，所有凭据和文件操作都由内存替身承接。
@MainActor
enum DebugSettingsPersistenceAudit {
    static func run() -> [String] {
        var profile = TranslationProviderProfile.makePreset(.openAICompatible)
        profile.isEnabled = false
        profile.apiKey = " fixture-key "
        var translation = TranslationSettingsConfig(profiles: [profile])
        var ocr = OCRRecognitionConfig(), latex = LatexRecognitionConfig()
        ocr.baiduSecretKey = " fixture-ocr "
        latex.simpleTexToken = " fixture-latex "
        var writes: [String] = [], notifications = 0
        var failOCR = false, readModes: [Bool] = []
        let settings = TranslationSettingsWindow()
        settings.persistence = SettingsPersistence(
            loadTranslation: { translation },
            loadOCR: { readModes.append(translation.preferKeychainStorage); return ocr },
            loadLatex: { readModes.append(translation.preferKeychainStorage); return latex },
            saveTranslation: { translation = $0; writes.append("translation"); return true },
            saveOCR: { config, keychain in
                writes.append(keychain ? "ocr.keychain" : "ocr.file")
                guard !failOCR else { return false }
                ocr = config
                return true
            },
            saveLatex: { config, keychain in latex = config; writes.append(keychain ? "latex.keychain" : "latex.file"); return true },
            notify: { notifications += 1 })
        var appConfig = AppConfig()
        appConfig.hotKeysEnabled = false  // 扫描页不向 Carbon 注册任何热键
        settings.appConfigProvider = { appConfig }
        settings.onAppConfigMutated = { $0(&appConfig); writes.append("app") }
        let event = Notification(name: NSWindow.didResignKeyNotification)
        var failures: [String] = []
        func expect(_ ok: Bool, _ message: String) { if !ok { failures.append(message) } }
        func expectEvents(_ expected: [String], _ count: Int, _ message: String) {
            expect(writes == expected && notifications == count, "\(message) (writes=\(writes), notifications=\(notifications))")
            writes.removeAll(); notifications = 0
        }

        settings.prepareToShow(tab: .general)
        for tab in TranslationSettingsWindow.SettingsTab.allCases {
            settings.switchTab(tab)
            settings.windowDidResignKey(event)
        }
        settings.windowWillClose(event)
        expectEvents([], 0, "Browsing, losing focus and closing must not save")
        expect(translation.profiles == [profile], "Browsing must preserve disabled services and their original fields")

        settings.prepareToShow(tab: .translation)
        settings.nameField.stringValue = "Renamed fixture"
        settings.controlTextDidEndEditing(Notification(name: NSText.didEndEditingNotification, object: settings.nameField))
        settings.switchTab(.ocrAndLatex)
        expectEvents(["translation"], 1, "Editing a service must save and notify once")
        expect(translation.profiles[0].name == "Renamed fixture" && translation.profiles[0].apiKey == profile.apiKey,
               "Renaming must preserve the original credential")

        settings.ocrLatex.ocrVisionModelField?.stringValue = "fixture-model"
        settings.switchTab(.general)
        settings.windowDidResignKey(event)
        expect(ocr.visionModelOverride == "fixture-model", "Leaving the OCR tab must commit its active field")
        expectEvents(["ocr.file"], 1, "An OCR edit must not write translation or LaTeX")

        settings.switchTab(.ocrAndLatex)
        settings.ocrLatex.ocrVisionModelField?.stringValue = "second-model"
        settings.ocrLatex.latexVisionModelField?.stringValue = "formula-model"
        settings.switchTab(.general)
        expectEvents(["ocr.file", "latex.file"], 1, "One form commit must coalesce two changed domains into one notification")

        readModes.removeAll()
        failOCR = true
        settings.changeCredentialStorage(to: true)
        expect(readModes == [false, false] && translation.preferKeychainStorage, "Migration must read both domains in their original mode")
        expectEvents(["translation", "ocr.keychain", "latex.keychain"], 1, "Enabling keychain must migrate both domains")
        failOCR = false
        settings.windowDidResignKey(event)
        expectEvents(["ocr.keychain"], 1, "Retry only the recognition domain whose save failed")
        readModes.removeAll()
        failOCR = true
        settings.changeCredentialStorage(to: false)
        expect(translation.preferKeychainStorage && readModes == [true, true], "Failed migration must keep the former read mode")
        expectEvents(["ocr.file", "latex.file", "latex.keychain"], 0, "A partial migration out must restore the previously committed domain")
        failOCR = false
        settings.changeCredentialStorage(to: false)
        expectEvents(["ocr.file", "latex.file", "translation"], 1, "Disable vault reads after durable file writes")
        expect(!translation.preferKeychainStorage && ocr.baiduSecretKey == " fixture-ocr " && latex.simpleTexToken == " fixture-latex ",
               "Migrating both ways must preserve recognition credentials")
        settings.windowWillClose(event)
        expectEvents([], 0, "Closing after migration must not write again")
        return failures
    }
}
#endif
