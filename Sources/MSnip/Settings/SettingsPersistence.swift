import Foundation
import MSnipCore

/// 设置窗的存储边界。离屏交互测试用内存替换这些操作，避免触碰用户的配置和钥匙串。
@MainActor
struct SettingsPersistence {
    var loadTranslation = { TranslationService.shared.settings }
    var loadOCR = { OCRRecognitionConfig.load() }
    var loadLatex = { LatexRecognitionConfig.load() }
    var saveTranslation: (TranslationSettingsConfig) -> Bool = { config in TranslationService.shared.updateSettings { $0 = config } }
    var saveOCR: (OCRRecognitionConfig, Bool) -> Bool = { $0.save(useKeychain: $1) }
    var saveLatex: (LatexRecognitionConfig, Bool) -> Bool = { $0.save(useKeychain: $1) }
    var notify = { NotificationCenter.default.post(name: .msnipOCRLatexConfigChanged, object: nil) }
    var saveWindowSize: (NSSize) -> Void = { size in
        UserDefaults.standard.set(NSStringFromSize(size), forKey: TranslationSettingsWindow.savedSizeDefaultsKey)
    }
}
