import Foundation

/// Pure logic for "is the selected model able to do real work, and if not,
/// what do we tell the user and what do we offer". The Demo model plans and
/// never acts; a user who lands on it (or on a provider with no key) must be
/// told so in plain words, with a one-click way to a model that works.
public enum ModelChoice {
    /// Shown wherever the Demo model is selected.
    public static let demoNotice =
        "This is the Demo model. It is a scripted demo: it shows a plan and where it would act, but it never clicks or types. Pick a real model to get work done."

    /// What the popover offers when the selected model cannot do real work.
    public struct Offer: Equatable, Sendable {
        /// The provider to switch to, nil when there is none ready: open Settings > Models.
        public var provider: String?
        /// The button.
        public var title: String
        /// One plain sentence above the button.
        public var note: String
        public init(provider: String?, title: String, note: String) {
            self.provider = provider
            self.title = title
            self.note = note
        }
    }

    /// True when the selected provider cannot do real work as it stands:
    /// the Demo model, or a provider whose key is not saved.
    public static func needsRealModel(provider name: String, keySaved: (String) -> Bool) -> Bool {
        let p = BrainLaunch.provider(named: name)
        if p.scripted { return true }
        if let account = p.keyAccount { return !keySaved(account) }
        return false
    }

    /// The offer for the selected provider, nil when it can already work.
    /// A Codex CLI signed in with ChatGPT comes first (no key to paste), then
    /// a provider whose key is already saved, then Settings.
    public static func offer(provider name: String, chatgpt: ChatGPTPlan.SignIn,
                             keySaved: (String) -> Bool) -> Offer? {
        guard needsRealModel(provider: name, keySaved: keySaved) else { return nil }
        let p = BrainLaunch.provider(named: name)
        if InterfaceLanguage.isChinese {
            let message = p.scripted ? "演示模型只展示操作计划，不会点击或输入。" : "\(p.name) 需要 API 密钥。"
            if chatgpt.usable {
                return Offer(provider: ChatGPTPlan.providerName, title: "使用我的 ChatGPT 套餐",
                             note: message + "已在 Codex CLI 登录，可直接使用。")
            }
            if let ready = BrainLaunch.providers.first(where: { q in q.keyAccount.map(keySaved) ?? false }) {
                return Offer(provider: ready.name, title: "使用 " + ready.name, note: message + ready.name + " 的密钥已保存。")
            }
            return Offer(provider: nil, title: "选择模型", note: message + "请在“设置 → 模型”中配置。")
        }
        let why = p.scripted ? demoNotice : "\(p.name) needs a key before it can work."
        if chatgpt.usable {
            return Offer(provider: ChatGPTPlan.providerName, title: "Use my ChatGPT plan",
                         note: why + " You are signed in to ChatGPT in the Codex CLI, so Freefall can use that plan with no API key.")
        }
        if let ready = BrainLaunch.providers.first(where: { q in q.keyAccount.map(keySaved) ?? false }) {
            return Offer(provider: ready.name, title: "Use \(ready.name)",
                         note: why + " Your \(ready.name) key is already saved.")
        }
        return Offer(provider: nil, title: "Pick a real model",
                     note: why + (p.scripted ? "" : " Paste it in Settings > Models, or pick another model."))
    }

    /// Saving a key while the Demo model is selected selects that key's
    /// provider: Demo never silently stays on after the user set up a real
    /// model. Any other selection is the user's own choice and is kept.
    public static func providerAfterSavingKey(current name: String, account: String) -> String? {
        guard BrainLaunch.provider(named: name).scripted else { return nil }
        return BrainLaunch.providers.first { $0.keyAccount == account }?.name
    }

    /// Turning "Use my ChatGPT plan" off restores the provider from before,
    /// but never the Demo model (the user already chose a real one).
    public static func providerAfterChatGPTOff(previous: String?) -> String {
        guard let previous, BrainLaunch.providers.contains(where: { $0.name == previous }),
              !BrainLaunch.provider(named: previous).scripted, previous != ChatGPTPlan.providerName
        else { return "OpenAI" }
        return previous
    }
}
