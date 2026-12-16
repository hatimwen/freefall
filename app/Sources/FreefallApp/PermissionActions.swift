import AppKit
import FreefallClient
import FreefallCore
import SwiftUI

struct PermissionActions: View {
    @ObservedObject var state: AppState
    @ObservedObject var permissions: PermissionsModel
    @ObservedObject var mic: MicrophonePermission
    @Environment(\.onboardingStatic) private var isStatic
    @ViewState private var checking = false
    @ViewState private var report: PermissionSnapshot?
    @ViewState private var failed = false
    @ViewState private var visitedSettings = false

    private var current: PermissionSnapshot {
        PermissionSnapshot(accessibility: permissions.accessibility, screen: permissions.screen,
                           microphone: mic.status == .authorized)
    }

    private var note: String? {
        if checking { return tr("Checking this copy of Freefall…") }
        if failed { return tr("Could not check a new process. The indicators show current access. Restart Freefall and check again.") }
        if let report {
            let changed = report.changes(from: current)
            if !changed.isEmpty {
                let names = changed.joined(separator: InterfaceLanguage.isChinese ? "、" : ", ")
                return InterfaceLanguage.isChinese
                    ? "\(names)的授权状态已变，请重启 Freefall 使更改生效。上方显示本次运行可用的权限。"
                    : "Access changed for \(names). Restart Freefall to apply it. The indicators show current access."
            }
            if current.screen && current.accessibility && current.microphone { return tr("All allowed") }
            return tr("The new check agrees with the indicators. If a switch is on, verify the app path below and add this copy again.")
        }
        if isStatic || !permissions.screen || !permissions.accessibility {
            return tr("Already enabled? Restart Freefall. If access is still missing, remove the old entry in System Settings and add this copy again.")
        }
        return nil
    }

    private func recheck() {
        guard !checking else { return }
        permissions.refresh()
        mic.refresh()
        checking = true
        report = nil
        failed = false
        Task { @MainActor in
            let result = await Task.detached(priority: .userInitiated) { PermissionSnapshot.fresh() }.value
            permissions.refresh()
            mic.refresh()
            report = result
            failed = result == nil
            checking = false
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let note {
                Text(note).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            if isStatic {
                Text(verbatim: "/Applications/Freefall.app")
                    .font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
            } else {
                Text(verbatim: (Bundle.main.bundlePath as NSString).abbreviatingWithTildeInPath)
                    .font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                    .lineLimit(2).truncationMode(.middle).textSelection(.enabled).help(Bundle.main.bundlePath)
            }
            HStack {
                Button(tr("Check again"), action: recheck).disabled(checking)
                Button(tr("Show in Finder")) {
                    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                }
                Button(tr("Restart Freefall")) {
                    guard let updates = (NSApp.delegate as? AppDelegate)?.updates, !updates.taskRunning else { return }
                    updates.relaunch()
                }
                .disabled(checking || state.live || state.current != nil || ![.idle, .done, .error].contains(state.label))
            }
            .buttonStyle(.bordered)
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.didActivateApplicationNotification)) { event in
            guard let active = event.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            if active.bundleIdentifier == "com.apple.systempreferences" { visitedSettings = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            guard visitedSettings, !isStatic else { return }
            visitedSettings = false
            recheck()
        }
        .onChange(of: current) { _, value in
            if report == value { report = nil }
        }
    }
}
