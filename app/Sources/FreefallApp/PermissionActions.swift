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
    @ViewState private var copyResult: Bool?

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
            return current.followUp
        }
        if isStatic || !permissions.screen || !permissions.accessibility {
            return tr("A switch may still refer to an earlier signature. Remove the old entry and add this copy in System Settings.")
        }
        return nil
    }

    private func recheck() {
        guard !checking else { return }
        permissions.refresh()
        mic.refresh()
        copyResult = nil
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
            HStack(spacing: 8) {
                let path = isStatic ? "/Applications/Freefall.app" : Bundle.main.bundlePath
                Text(verbatim: (path as NSString).abbreviatingWithTildeInPath)
                    .font(.system(.caption, design: .monospaced)).foregroundStyle(.secondary)
                    .lineLimit(2).truncationMode(.middle).textSelection(.enabled).help(path)
                Button {
                    copyResult = state.pasteboard.write(path)
                } label: {
                    Label(copyResult.map { $0 ? tr("Copied") : tr("Could not copy") } ?? tr("Copy path"),
                          systemImage: copyResult == true ? "checkmark" : "doc.on.doc")
                        .labelStyle(.titleAndIcon)
                }
                .buttonStyle(.bordered).controlSize(.small).fixedSize()
                .help(tr("Copy the full path to this copy of Freefall"))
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
        // Settings may already be open when this view appears. A fresh read
        // on return also catches changes made in a different Settings window.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            guard !isStatic else { return }
            recheck()
        }
        .onChange(of: current) { _, value in
            if report == value { report = nil }
        }
    }
}
