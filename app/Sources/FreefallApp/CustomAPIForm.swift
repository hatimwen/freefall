import FreefallClient
import FreefallCore
import SwiftUI

/// Keep edits local until Save. Typing a new hostname must never redirect a running session.
struct CustomAPIForm: View {
    @ObservedObject var state: AppState
    @Environment(\.onboardingStatic) var isStatic
    @ViewState private var draft: CustomAPI
    @ViewState private var key = KeychainDraft()
    @ViewState private var importing = false
    @ViewState private var importError: String?
    @ViewState private var providerModel: String?
    @ViewState private var importedURL: String?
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
            HStack {
                Button(action: importCurrent) {
                    Label(tr("Import from CC Switch"), systemImage: "square.and.arrow.down")
                }
                .buttonStyle(OBSecondaryButton())
                Text(tr(importError ?? (importedURL == nil ? "Current Codex provider" : "Imported. Check the URL before saving.")))
                    .font(.callout).foregroundStyle(importError == nil ? Color.secondary : Color.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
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
                    if isStatic {
                        OBFieldLook(text: draft.model, mono: true, menu: true)
                    } else {
                        ModelComboBox(text: $draft.model, choices: CustomAPI.modelChoices(
                            imported: providerModel, saved: state.customAPI.model))
                            .frame(maxWidth: .infinity, minHeight: 24)
                    }
                }
                GridRow {
                    Text(tr("API Key"))
                    if isStatic {
                        OBFieldLook(text: tr("Paste the key for this URL"), placeholder: true)
                    } else {
                        SecureField(saved ? tr("Saved in Keychain · paste to replace") : tr("Paste the key for this URL"),
                                    text: $key.value)
                            .labelsHidden().textFieldStyle(.roundedBorder).accessibilityLabel(tr("Custom API key"))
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
        .disabled(importing)
        .onChange(of: draft.baseURL) { _, url in
            // An imported key must never follow an edit to another server.
            if let importedURL, url != importedURL {
                key = KeychainDraft()
                self.importedURL = nil
                providerModel = nil
            }
        }
        .onChange(of: changed) { _, value in dirty = value }
    }

    @ViewBuilder private func field(_ hint: String, text: Binding<String>) -> some View {
        if isStatic {
            OBFieldLook(text: text.wrappedValue.isEmpty ? hint : text.wrappedValue, placeholder: text.wrappedValue.isEmpty, mono: true)
        } else {
            TextField(hint, text: text).labelsHidden().textFieldStyle(.roundedBorder).font(.system(.body, design: .monospaced))
        }
    }

    private func importCurrent() {
        importing = true
        importError = nil
        Task { @MainActor in
            defer { importing = false }
            do {
                let result = try await Task.detached { try CCSwitchImport.current() }.value
                draft = result.api
                providerModel = result.providerModel
                key = KeychainDraft()
                key.value = result.key
                importedURL = result.api.baseURL
            } catch CCSwitchImport.Failure.noProvider {
                importError = "Select a Codex provider in CC Switch first."
            } catch CCSwitchImport.Failure.noKey {
                importError = "The selected provider has no API key."
            } catch CCSwitchImport.Failure.invalid {
                importError = "Check the URL, model and API type in CC Switch."
            } catch {
                importError = "Could not read the local CC Switch database."
            }
        }
    }

    private func save() {
        guard let api = draft.normalized, importedURL == nil || api.baseURL == importedURL else { return }
        importError = nil
        if key.canSave {
            guard key.save(using: { KeychainStore.save($0, account: api.account) }) else { return }
            AppState.keyPresence.clear()
        } else if !saved { return }
        importedURL = nil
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
