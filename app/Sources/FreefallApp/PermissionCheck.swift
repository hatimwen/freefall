import AppKit
import AVFoundation
import FreefallCore

/// A read-only report from this copy of Freefall. Never request access in the probe.
struct PermissionSnapshot: Equatable, Sendable {
    let accessibility: Bool
    let screen: Bool
    let microphone: Bool

    static func current() -> Self {
        Self(accessibility: AXIsProcessTrusted(), screen: CGPreflightScreenCaptureAccess(),
             microphone: AVCaptureDevice.authorizationStatus(for: .audio) == .authorized)
    }

    var output: String {
        "accessibility=\(accessibility) screen=\(screen) microphone=\(microphone)"
    }

    static func parse(_ data: Data) -> Self? {
        guard let line = String(data: data, encoding: .utf8) else { return nil }
        let words = line.split(whereSeparator: \.isWhitespace)
        guard words.count == 3 else { return nil }
        func value(_ i: Int, _ key: String) -> Bool? {
            let parts = words[i].split(separator: "=", omittingEmptySubsequences: false)
            guard parts.count == 2, parts[0] == key else { return nil }
            return Bool(String(parts[1]))
        }
        guard let ax = value(0, "accessibility"), let screen = value(1, "screen"),
              let mic = value(2, "microphone") else { return nil }
        return Self(accessibility: ax, screen: screen, microphone: mic)
    }

    /// A running process can keep its old screen recording status until relaunch.
    /// The second read is diagnostic only. It never enables capture or input.
    static func fresh() -> Self? {
        guard Bundle.main.bundleURL.pathExtension == "app",
              let executable = Bundle.main.executableURL else { return nil }
        let child = Process()
        child.executableURL = executable
        child.arguments = ["--permission-status"]
        let pipe = Pipe()
        child.standardOutput = pipe
        child.standardError = FileHandle.nullDevice
        child.standardInput = FileHandle.nullDevice
        let done = DispatchSemaphore(value: 0)
        child.terminationHandler = { _ in done.signal() }
        do { try child.run() } catch { return nil }
        guard done.wait(timeout: .now() + 5) == .success else {
            if child.isRunning { child.terminate() }
            return nil
        }
        guard child.terminationStatus == 0,
              let data = try? pipe.fileHandleForReading.read(upToCount: 256) else { return nil }
        return parse(data)
    }

    /// Only suggest adding an app for the two panes that accept app files.
    var followUp: String {
        if !accessibility || !screen {
            return tr("Still unavailable? Use + in Accessibility or Screen Recording, press ⇧⌘G and paste the copied path. Remove any old entry first.")
        }
        return microphone ? tr("All allowed")
            : tr("Allow microphone access in Freefall or System Settings. You can also continue with text.")
    }

    func changes(from now: Self) -> [String] {
        var changed: [String] = []
        if accessibility != now.accessibility { changed.append(tr("Accessibility")) }
        if screen != now.screen { changed.append(tr("Screen Recording")) }
        if microphone != now.microphone { changed.append(tr("Microphone")) }
        return changed
    }
}
