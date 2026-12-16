import Foundation

/// Only non-secret settings are persisted here. Each full base URL owns its own Keychain item.
public struct CustomAPI: Codable, Equatable, Sendable {
    public enum Wire: String, Codable, CaseIterable, Sendable {
        case responses, chat
        public var title: String { self == .responses ? "Responses" : "Chat Completions" }
        public var path: String { self == .responses ? "/responses" : "/chat/completions" }
    }

    public static let defaultModel = "gpt-6.1-terra"
    public static func modelChoices(imported: String?, saved: String?) -> [String] {
        var choices = [defaultModel]
        for item in [imported, saved, "gpt-6-astra", "gpt-6-luna", "gpt-5.6-terra"].compactMap({ $0 }) {
            if !item.isEmpty && !choices.contains(item) { choices.append(item) }
        }
        return choices
    }

    public static let name = "Custom API"
    public static let keyVariable = "FREEFALL_CUSTOM_API_KEY"
    public var baseURL: String
    public var model: String
    public var wire: Wire

    public init(baseURL: String = "", model: String = CustomAPI.defaultModel, wire: Wire = .responses) {
        self.baseURL = baseURL
        self.model = model
        self.wire = wire
    }

    public var normalized: CustomAPI? {
        var base = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        guard !base.contains("\\"), !base.contains("%"),
              base.rangeOfCharacter(from: .whitespacesAndNewlines.union(.controlCharacters)) == nil,
              KeyCheck.brainAllows(baseURL: base),
              let parts = URLComponents(string: base), parts.url != nil,
              parts.query == nil, parts.fragment == nil,
              parts.port.map({ (1...65535).contains($0) }) ?? true,
              !parts.path.split(separator: "/").contains(where: { $0 == "." || $0 == ".." })
        else { return nil }
        for endpoint in Wire.allCases where base.hasSuffix(endpoint.path) {
            guard endpoint == wire else { return nil }
            base.removeLast(endpoint.path.count)
        }
        let id = model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !id.isEmpty, id.rangeOfCharacter(from: .controlCharacters) == nil else { return nil }
        return CustomAPI(baseURL: base, model: id, wire: wire)
    }

    public var account: String { Self.keyVariable + "@" + baseURL }

    public func environment(read: (String) -> String?) -> [String: String]? {
        guard normalized == self, let key = read(account), !key.isEmpty else { return nil }
        return [Self.keyVariable: key, "FREEFALL_CUSTOM_BASE_URL": baseURL, "FREEFALL_CUSTOM_WIRE_API": wire.rawValue]
    }
}
