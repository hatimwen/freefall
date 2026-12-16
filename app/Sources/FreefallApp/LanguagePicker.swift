import FreefallCore
import SwiftUI

struct LanguagePicker: View {
    @ObservedObject var state: AppState
    @Environment(\.onboardingStatic) private var isStatic
    var compact = false

    var body: some View {
        if isStatic {
            Label(InterfaceLanguage.isChinese ? "简体中文" : "English", systemImage: "globe")
        } else if compact {
            picker.labelsHidden().frame(width: 120)
        } else {
            picker
        }
    }

    private var picker: some View {
        Picker(tr("Interface language"), selection: $state.interfaceLanguage) {
            Text(tr("System")).tag(InterfaceLanguage.system)
            Text("简体中文").tag(InterfaceLanguage.chinese)
            Text("English").tag(InterfaceLanguage.english)
        }
        .accessibilityLabel(tr("Interface language"))
    }
}
