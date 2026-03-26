import SwiftUI

struct SettingsView: View {
    var body: some View {
        Form {
            Text("Window Switcher MVP foundation")
            Text("Accessibility permission flow and the default global hotkey are wired. Settings UI will expand once configurable shortcuts and the remaining platform services land.")
                .foregroundStyle(.secondary)
            LabeledContent("Current Shortcut") {
                Text("Option+Space")
            }
        }
        .padding(24)
        .frame(width: 420)
    }
}
