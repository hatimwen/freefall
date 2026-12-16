import Foundation
import FreefallCore
import Testing
@testable import FreefallApp

@Suite struct CustomAPITests {
    @Test func newEndpointsDefaultToTerraAndKeepExplicitModels() {
        #expect(CustomAPI().model == "gpt-6.1-terra")
        #expect(BrainLaunch.provider(named: CustomAPI.name).defaultModel == CustomAPI().model)
        #expect(CustomAPI(baseURL: "https://example.org", model: "vision").normalized?.model == "vision")
    }

    @Test func normalizeAndRejectAmbiguousURLs() {
        let api = CustomAPI(baseURL: " https://example.org/proxy/v1/responses/ ", model: " vision ")
        #expect(api.normalized == CustomAPI(baseURL: "https://example.org/proxy/v1", model: "vision"))
        let local = CustomAPI(baseURL: "http://127.0.0.1:8000/v1/chat/completions", model: "m", wire: .chat)
        #expect(local.normalized?.baseURL == "http://127.0.0.1:8000/v1")
        for invalid in ["", "https://", "http://example.org", "https://example.org/v1?token=x",
                        "https://example.org:99999", "https://example.org/v1#part", "https://example.org/../x",
                        "https://u" + "@example.org", "https://example.org/chat/completions"] {
            #expect(CustomAPI(baseURL: invalid, model: "m").normalized == nil)
        }
        #expect(CustomAPI(baseURL: "https://example.org", model: " ").normalized == nil)
    }

    @Test func scopedKeysAndConsent() throws {
        let api = CustomAPI(baseURL: "https://example.org/v1", model: "vision", wire: .chat)
        let other = CustomAPI(baseURL: "https://example.org/other", model: "vision")
        let read: (String) -> String? = { $0 == api.account ? "fixture" : nil }
        let env = try #require(api.environment(read: read))
        #expect(env["FREEFALL_CUSTOM_API_KEY"] == "fixture")
        #expect(env["FREEFALL_CUSTOM_BASE_URL"] == api.baseURL)
        #expect(env["FREEFALL_CUSTOM_WIRE_API"] == "chat")
        #expect(env["OPENAI_API_KEY"] == nil)
        #expect(other.environment(read: read) == nil)
        let consent = Disclosure.Consent(accepted: [api.baseURL])
        let names = Disclosure.recipients(provider: CustomAPI.name, liveProvider: nil, openAIKey: false, customURL: other.baseURL)
        #expect(!consent.covers(names))
    }

    @MainActor @Test func persistsSettingsAndRestoresCustomModel() throws {
        let suite = "ai.freefall.custom-test." + UUID().uuidString
        let store = try #require(UserDefaults(suiteName: suite))
        defer { store.removePersistentDomain(forName: suite) }
        let state = AppState(store: store)
        let api = CustomAPI(baseURL: "https://example.org/v1", model: "vision")
        state.customAPI = api
        state.chooseModel(CustomAPI.name)
        let restored = AppState(store: store)
        #expect(restored.customAPI == api)
        #expect(restored.providerSpec == "custom:vision")
        restored.keyIsSaved = { _ in false }
        #expect(restored.missingKey != nil)
        restored.keyIsSaved = { $0 == api.account }
        #expect(restored.missingKey == nil)
        restored.chooseModel("Local")
        restored.chooseModel(CustomAPI.name)
        #expect(restored.model == api.model)
        #expect(restored.notesRecipient == api.baseURL)
    }
}
