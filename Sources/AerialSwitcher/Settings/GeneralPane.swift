import AerialCore
import SwiftUI

struct GeneralPane: View {
    let model: AppModel

    var body: some View {
        Form {
            LabeledContent(tr("Startup")) {
                Toggle(tr("Launch at Login"), isOn: Binding(get: { model.launchAtLogin }, set: { model.setLaunchAtLogin($0) }))
            }
            LabeledContent(tr("Wallpaper")) {
                VStack(alignment: .leading, spacing: 6) {
                    Toggle(tr("Switch Wallpaper"), isOn: Binding(get: { model.config.enabled }, set: { model.setEnabled($0) }))
                        .disabled(!model.canToggleSwitching)
                    Caption(tr("When off, the wallpaper you had before is put back."))
                    Toggle(tr("Pause"), isOn: Binding(get: { model.config.paused }, set: { model.setPaused($0) }))
                        .disabled(model.selectedSet == nil || !model.config.enabled)
                        .padding(.top, 4)
                    Caption(tr("Keeps the Aerial showing now until unpaused."))
                }
            }
            LabeledContent(tr("Language")) {
                Picker(tr("Language"), selection: Binding(get: { Localization.shared.language }, set: { model.setLanguage($0) })) {
                    ForEach(AppLanguage.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
            }
        }
        .formStyle(.columns)
    }
}
