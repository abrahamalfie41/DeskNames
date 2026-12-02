import SwiftUI

struct ShortcutSettingsView: View {
    @ObservedObject var model: ShortcutSettingsState
    @ObservedObject var creationModel: ShortcutSettingsState
    @ObservedObject var switcherModel: ShortcutSettingsState
    @ObservedObject var loginItem: LoginItemSettingsState
    @ObservedObject var hud: SwitchHUDSettings
    let record: (ShortcutAction) -> Void
    let restoreDefault: (ShortcutAction) -> Void
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                HStack(spacing: 12) {
                    Image(systemName: "gearshape.fill").font(.system(size: 24)).foregroundStyle(.blue)
                        .frame(width: 48, height: 48).background(.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 13))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("DeskNames Settings").font(.system(size: 22, weight: .semibold, design: .rounded))
                        Text("Startup, display, and keyboard shortcuts.").foregroundStyle(.secondary).font(.callout)
                    }
                }
                Divider()
                LoginItemSettingView(model: loginItem)
                Divider()
                Toggle(isOn: $hud.enabled) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Show desktop name when switching").font(.system(size: 13, weight: .semibold))
                        Text("Briefly shows the desktop’s icon and name in the middle of the screen.")
                            .font(.system(size: 11)).foregroundStyle(.secondary)
                    }
                }.toggleStyle(.switch)
                Divider()
                ShortcutSettingRow(model: model, title: "Open search", detail: "Find a desktop by name.",
                                   otherRecording: creationModel.recording || switcherModel.recording,
                                   record: { record(.search) }, restoreDefault: { restoreDefault(.search) })
                Divider()
                ShortcutSettingRow(model: creationModel, title: "New desktop", detail: "Choose its name, icon, and color.",
                                   otherRecording: model.recording || switcherModel.recording,
                                   record: { record(.createDesktop) }, restoreDefault: { restoreDefault(.createDesktop) })
                Divider()
                ShortcutSettingRow(model: switcherModel, title: "Desktop switcher", detail: "Hold modifiers, cycle with Tab or arrows, then release to switch.",
                                   otherRecording: model.recording || creationModel.recording,
                                   record: { record(.switcher) }, restoreDefault: { restoreDefault(.switcher) })
            }.padding(26)
        }
        .frame(width: 440, height: 640)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct ShortcutSettingRow: View {
    @ObservedObject var model: ShortcutSettingsState
    let title: String
    let detail: String
    let otherRecording: Bool
    let record: () -> Void
    let restoreDefault: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text(title).font(.system(size: 13, weight: .semibold))
                    Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
                }
                Spacer()
                Button(action: record) {
                    Text(model.recording ? "Press shortcut…" : model.shortcut.display)
                        .font(.system(size: 16, weight: .medium, design: .rounded))
                        .frame(minWidth: 110, minHeight: 26)
                }
                .buttonStyle(.bordered).tint(model.recording ? .blue : nil)
                .disabled(otherRecording)
                .accessibilityLabel(model.recording ? "Recording shortcut. Escape cancels." : "Change \(title) shortcut, currently \(model.shortcut.display)")
            }
            Text(model.recording ? "Press a key with ⌘, ⌥, or ⌃. Press Escape to cancel." : "Click the shortcut to record a new combination.")
                .font(.system(size: 12)).foregroundStyle(.secondary)
            if let message = model.message {
                Label(message, systemImage: "exclamationmark.circle")
                    .font(.system(size: 12)).foregroundStyle(.orange).fixedSize(horizontal: false, vertical: true)
            }
            Button("Restore Default (\(model.defaultShortcut.display))", action: restoreDefault)
                .disabled(model.recording || otherRecording)
        }
    }
}
