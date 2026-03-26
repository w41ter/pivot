import SwiftUI

struct SettingsView: View {
    var body: some View {
        Form {
            Text("Window Switcher MVP")
            Text("Accessibility permission, the default global hotkey, and the Milestone 2 searchable overlay are wired. Settings UI will expand once configurable shortcuts and persistence land.")
                .foregroundStyle(.secondary)
            LabeledContent("Current Shortcut") {
                Text("Option+Space")
            }
        }
        .padding(24)
        .frame(width: 420)
    }
}
