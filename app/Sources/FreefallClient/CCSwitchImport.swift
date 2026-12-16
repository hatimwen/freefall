import Foundation
import FreefallCore

/// One user-initiated read of the selected Codex provider. Never read Codex's
/// login files. The API key travels only through a private pipe into the form.
public struct CCSwitchImport: Sendable {
    public let api: CustomAPI
    public let providerModel: String?
    public let key: String

    public enum Failure: Error {
        case unavailable, noProvider, noKey, invalid
    }

    // Use the app's own Python 3.11+ for SQLite and full TOML parsing. Only the
    // selected record can supply both the URL and the key, including in proxy mode.
    static let script = #"""
    import json, pathlib, sqlite3, sys, tomllib
    root = pathlib.Path(sys.argv[1])
    settings = root / 'settings.json'
    selected = json.loads(settings.read_bytes()).get('currentProviderCodex') if settings.exists() else None
    db = sqlite3.connect((root / 'cc-switch.db').as_uri() + '?mode=ro', uri=True, timeout=1)
    query = "SELECT settings_config FROM providers WHERE app_type='codex' AND "
    if selected:
        rows = db.execute(query + 'id=?', (selected,)).fetchall()
    else:
        rows = db.execute(query + 'is_current=1 LIMIT 2').fetchall()
    db.close()
    if len(rows) != 1:
        sys.exit(2)
    record = json.loads(rows[0][0])
    key = (record.get('auth') or {}).get('OPENAI_API_KEY')
    if not isinstance(key, str) or not key.strip() or key.strip() == 'PROXY_MANAGED':
        sys.exit(3)
    try:
        cfg = tomllib.loads(record['config'])
        provider = cfg['model_providers'][cfg['model_provider']]
        wire = provider.get('wire_api', 'responses')
        api = dict(baseURL=provider['base_url'], model=cfg.get('model') or '', wire=wire)
    except (KeyError, TypeError, ValueError):
        sys.exit(4)
    json.dump(dict(api=api, key=key.strip()), sys.stdout)
    """#

    public static func current() throws -> Self {
        let root = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".cc-switch")
        guard let command = try? BrainLaunch.pythonCommand(
            ["-I", "-B", "-c", script, root.path], install: BrainProcess.readInstall(),
            bundlePath: Bundle.main.bundlePath, uvCandidates: BrainProcess.uvCandidates,
            exists: { FileManager.default.fileExists(atPath: $0) }
        ) else { throw Failure.unavailable }
        return try read(command)
    }

    static func read(_ command: BrainLaunch.Command) throws -> Self {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: command.executable)
        process.arguments = command.arguments
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { throw Failure.unavailable }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        switch process.terminationStatus {
        case 0: return try decode(data)
        case 2: throw Failure.noProvider
        case 3: throw Failure.noKey
        case 4: throw Failure.invalid
        default: throw Failure.unavailable
        }
    }

    static func decode(_ data: Data) throws -> Self {
        struct Record: Decodable { let api: CustomAPI; let key: String }
        guard let record = try? JSONDecoder().decode(Record.self, from: data),
              !record.key.isEmpty,
              record.key.rangeOfCharacter(from: .whitespacesAndNewlines.union(.controlCharacters)) == nil
        else { throw Failure.invalid }
        var draft = record.api
        draft.model = CustomAPI.defaultModel
        guard let api = draft.normalized else { throw Failure.invalid }
        return Self(api: api, providerModel: record.api.normalized?.model, key: record.key)
    }
}
