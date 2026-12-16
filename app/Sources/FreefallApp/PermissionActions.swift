import AppKit
import FreefallClient
import FreefallCore
import SwiftUI

struct PermissionActions: View {
    @ObservedObject var state: AppState
    @ObservedObject var permissions: PermissionsModel
    @ObservedObject var mic: MicrophonePermission
    @Environment(\.onboardingStatic) private var isStatic

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if isStatic || !permissions.screen || !permissions.accessibility {
                Text(tr("Already enabled? Restart Freefall. If access is still missing, remove the old entry in System Settings and add this copy again."))
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button(tr("Check again")) {
                    permissions.refresh()
                    mic.refresh()
                }
                Button(tr("Show in Finder")) {
                    NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL])
                }
                Button(tr("Restart Freefall")) {
                    guard let updates = (NSApp.delegate as? AppDelegate)?.updates, !updates.taskRunning else { return }
                    updates.relaunch()
                }
                .disabled(state.live || state.current != nil || ![.idle, .done, .error].contains(state.label))
            }
            .buttonStyle(.bordered)
        }
    }
}
