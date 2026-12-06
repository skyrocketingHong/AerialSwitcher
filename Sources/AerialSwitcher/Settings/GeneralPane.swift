import AerialCore
import SwiftUI

struct GeneralPane: View {
    let model: AppModel
    let focusOnEntry: Bool
    @State private var didFocus = false
    @FocusState private var firstControlFocused: Bool
    @AccessibilityFocusState private var firstControlAccessible: Bool

    var body: some View {
        Section {
            Toggle(tr("Launch at Login"), isOn: Binding(get: { model.launchAtLogin }, set: model.setLaunchAtLogin))
                .toggleStyle(.switch)
                .focused($firstControlFocused)
                .defaultFocus($firstControlFocused, true)
                .accessibilityFocused($firstControlAccessible)
                .onAppear {
                    if focusOnEntry, !didFocus {
                        didFocus = true
                        firstControlAccessible = true
                    }
                }
            Picker(tr("Language"), selection: Binding(get: { Localization.shared.language }, set: model.setLanguage)) {
                ForEach(AppLanguage.allCases, id: \.self) { Text($0.name).tag($0) }
            }
        }

        Section(tr("Wallpaper")) {
            Toggle(isOn: Binding(get: { model.config.enabled }, set: model.setEnabled)) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("Switch Wallpaper"))
                    Caption(tr("When off, the wallpaper you had before is put back."))
                }
            }
            .disabled(!model.canToggleSwitching)

            Toggle(isOn: Binding(get: { model.config.paused }, set: model.setPaused)) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(tr("Pause"))
                    Caption(tr("Keeps the Aerial showing now until unpaused."))
                }
            }
            .disabled(model.selectedSet == nil || !model.config.enabled)
        }
        .toggleStyle(.switch)

        Section {
            Button(tr("About Aerial Switcher")) { AboutPanel.show() }
        }
    }
}
