import Foundation
import Testing
@testable import FreefallClient
@testable import FreefallCore

struct CCSwitchImportTests {
    @Test func validatesEndpointAndKeepsKeyOutOfPreferences() throws {
        let data = Data(#"{"api":{"baseURL":"https://example.org/v1/responses","model":"m","wire":"responses"},"key":"fixture-value"}"#.utf8)
        let result = try CCSwitchImport.decode(data)
        #expect(result.api.baseURL == "https://example.org/v1")
        let prefs = try JSONEncoder().encode(result.api)
        #expect(!String(decoding: prefs, as: UTF8.self).contains("fixture-value"))
    }

    @Test func rejectsInvalidSettings() {
        for (url, wire, key) in [("http://example.org","chat","fixture"), ("https://example.org","other","fixture"),
                                 ("https://example.org","chat",""), ("https://example.org","responses","a b")] {
            let data = Data("""
            {"api":{"baseURL":"\(url)","model":"m","wire":"\(wire)"},"key":"\(key)"}
            """.utf8)
            #expect(throws: CCSwitchImport.Failure.invalid) { try CCSwitchImport.decode(data) }
        }
    }

    @Test func usesSelectedCodexRecordOnly() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: root) }
        let setup = #"""
        import sqlite3, json, pathlib, sys
        if sys.version_info < (3, 11):
            sys.exit(77)
        db = sqlite3.connect(pathlib.Path(sys.argv[1]) / 'cc-switch.db')
        db.execute('CREATE TABLE providers (id, app_type, is_current, settings_config)')
        config = "model = 'vision'\nmodel_provider = 'demo'\n[model_providers.demo]\nwire_api = 'chat'\nbase_url = 'https://example.org/v1'"
        for name, app, active, key in [('a','codex',1,'first'),('b','claude',1,'wrong'),('b','codex',0,'second'),('c','codex',0,None)]:
            record = dict(config=config, auth=dict(OPENAI_API_KEY=key))
            db.execute('INSERT INTO providers VALUES (?,?,?,?)',(name,app,active,json.dumps(record)))
        db.commit()
        """#
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = ["python3", "-I", "-c", setup, root.path]
        try p.run()
        p.waitUntilExit()
        if p.terminationStatus == 77 { return } // The system Python can predate tomllib.
        try #require(p.terminationStatus == 0)
        let command = BrainLaunch.Command(executable: "/usr/bin/env", arguments: ["python3", "-I", "-c", CCSwitchImport.script, root.path])
        let active = try CCSwitchImport.read(command)
        #expect(active.key == "first")
        #expect(active.api.wire == .chat)
        func select(_ id: String) throws {
            try JSONEncoder().encode(["currentProviderCodex": id]).write(to: root.appendingPathComponent("settings.json"))
        }
        try select("b")
        let selected = try CCSwitchImport.read(command)
        #expect(selected.key == "second")
        #expect(selected.api.model == "gpt-6.1-terra")
        #expect(selected.providerModel == "vision")
        let choices = CustomAPI.modelChoices(imported: selected.providerModel, saved: "vision")
        #expect(choices.first == selected.api.model)
        #expect(choices.filter { $0 == "vision" }.count == 1)
        try select("c")
        #expect(throws: CCSwitchImport.Failure.noKey) { try CCSwitchImport.read(command) }
        try select("missing")
        #expect(throws: CCSwitchImport.Failure.noProvider) { try CCSwitchImport.read(command) }
    }
}
