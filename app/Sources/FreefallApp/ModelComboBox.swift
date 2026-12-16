import AppKit
import FreefallCore
import SwiftUI

/// An editable combo box accepts IDs unknown to Freefall, including model aliases.
struct ModelComboBox: NSViewRepresentable {
    @Binding var text: String
    let choices: [String]

    final class Coordinator: NSObject, NSComboBoxDelegate {
        var text: Binding<String>
        var updating = false
        init(_ text: Binding<String>) { self.text = text }

        func controlTextDidChange(_ notification: Notification) {
            guard !updating, let box = notification.object as? NSComboBox else { return }
            text.wrappedValue = box.stringValue
        }

        func comboBoxSelectionDidChange(_ notification: Notification) {
            guard !updating, let box = notification.object as? NSComboBox,
                  let model = box.objectValueOfSelectedItem as? String else { return }
            text.wrappedValue = model
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator($text) }

    func makeNSView(context: Context) -> NSComboBox {
        let box = NSComboBox()
        box.isEditable = true
        box.completes = false
        box.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        box.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        box.delegate = context.coordinator
        return box
    }

    func updateNSView(_ box: NSComboBox, context: Context) {
        let coordinator = context.coordinator
        coordinator.text = $text
        coordinator.updating = true
        defer { coordinator.updating = false }
        box.setAccessibilityLabel(tr("Model"))
        box.placeholderString = tr("Vision model ID")
        if box.objectValues as? [String] != choices {
            box.removeAllItems()
            box.addItems(withObjectValues: choices)
        }
        if box.stringValue != text { box.stringValue = text }
        if box.indexOfSelectedItem >= 0, box.objectValueOfSelectedItem as? String != text {
            box.deselectItem(at: box.indexOfSelectedItem)
        }
    }
}
