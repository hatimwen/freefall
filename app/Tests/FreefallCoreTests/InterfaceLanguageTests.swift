import Foundation
import Testing
@testable import FreefallCore

@Suite struct InterfaceLanguageTests {
    @Test func automaticAndExplicitLanguage() {
        #expect(InterfaceLanguage.system.translate("Models", preferred: ["zh-Hans-CN"]) == "模型")
        #expect(InterfaceLanguage.system.translate("Models", preferred: ["en-US", "zh-Hans"]) == "Models")
        #expect(InterfaceLanguage.chinese.translate("Custom API", preferred: ["en"]) == "自定义 API")
        #expect(InterfaceLanguage.english.translate("Custom API", preferred: ["zh"]) == "Custom API")
        #expect(InterfaceLanguage.chinese.translate("my-vision-model-1") == "my-vision-model-1")
    }

    @Test func settingsPersistWithoutChangingSpeechOrProvider() {
        for language in InterfaceLanguage.allCases {
            #expect(InterfaceLanguage(rawValue: language.rawValue) == language)
        }
        #expect(BrainLaunch.spec(provider: CustomAPI.name, model: "vision") == "custom:vision")
        #expect(BrainLaunch.Voice(local: false, language: "zh").serveArguments == ["--stt-language", "zh"])
    }
}
