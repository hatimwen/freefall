import FreefallClient
import FreefallCore
import SwiftUI

/// Keep edits local until Save. Typing a new hostname must never redirect a running session.
struct CustomAPIForm: View {
    @ObservedObject var state: AppState
    @Environment(\.onboardingStatic) var isStatic
    @ViewState private var draft: CustomAPI
    @ViewState private var key = KeychainDraft()
    @Binding private var dirty: Bool

    init(state: AppState, dirty: Binding<Bool> = .constant(false)) {
        self.state = state
        _dirty = dirty
        _draft = State(initialValue: state.customAPI)
    }

    private var saved: Bool {
        guard let api = draft.normalized else { return false }
        return state.keyIsSaved(api.account)
    }

    private var changed: Bool { draft.normalized != state.customAPI || !key.value.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                GridRow {
                    Text(tr("API type"))
                    OBSegments(label: tr("API type"), options: CustomAPI.Wire.allCases.map { ($0, $0.title) },
                               selection: $draft.wire)
                }
                GridRow {
                    Text(tr("Base URL"))
                    field("https://api.example.com/v1", text: $draft.baseURL)
                }
                GridRow {
                    Text(tr("Model"))
                    field(tr("Vision model ID"), text: $draft.model)
                }
                GridRow {
                    Text(tr("API Key"))
                    if isStatic {
                        OBFieldLook(text: tr("Paste the key for this URL"), placeholder: true)
                    } else {
                        SecureField(saved ? tr("Saved in Keychain · paste to replace") : tr("Paste the key for this URL"),
                                    text: $key.value)
                            .textFieldStyle(.roundedBorder).accessibilityLabel(tr("Custom API key"))
                    }
                }
            }
            if let api = draft.normalized {
                Text(tr("Requests go to ") + api.baseURL + api.wire.path)
                    .textSelection(.enabled).font(.callout).fixedSize(horizontal: false, vertical: true)
            } else {
                Text(tr("Enter a model ID and an HTTPS base URL including any version path. HTTP works on localhost."))
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if key.saveFailed {
                    Text(tr("Could not save to Keychain. Try again.")).foregroundStyle(.red)
                } else if saved && !changed {
                    Label(tr("Saved in Keychain"), systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Text(tr("Keys are saved separately for each URL.")).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button(tr("Save API settings"), action: save)
                    .buttonStyle(OBSecondaryButton())
                    .disabled(draft.normalized == nil || !changed || !(key.canSave || (key.value.isEmpty && saved)))
            }
        }
        .onChange(of: changed) { _, value in dirty = value }
    }

    @ViewBuilder private func field(_ hint: String, text: Binding<String>) -> some View {
        if isStatic {
            OBFieldLook(text: text.wrappedValue.isEmpty ? hint : text.wrappedValue, placeholder: text.wrappedValue.isEmpty, mono: true)
        } else {
            TextField(hint, text: text).textFieldStyle(.roundedBorder).font(.system(.body, design: .monospaced))
        }
    }

    private func save() {
        guard let api = draft.normalized else { return }
        if key.canSave {
            guard key.save(using: { KeychainStore.save($0, account: api.account) }) else { return }
            AppState.keyPresence.clear()
        } else if !saved { return }
        draft = api
        state.customAPI = api
        state.model = api.model
        dirty = false
        if state.onboarded && state.session == nil && !state.brain.running {
            state.connect()
        } else {
            state.applyBrainSettings()
        }
    }
}
