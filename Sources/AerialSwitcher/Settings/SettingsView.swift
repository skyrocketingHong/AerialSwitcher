import SwiftUI

enum SettingsTab: String, CaseIterable {
    case aerials, general

    @MainActor var title: String {
        switch self {
        case .aerials: tr("Aerials")
        case .general: tr("General")
        }
    }
}

struct SettingsView: View {
    let model: AppModel
    let tab: SettingsTab
    let onLanguageChange: () -> Void

    var body: some View {
        Form {
            switch tab {
            case .aerials: AerialsPane(model: model)
            case .general: GeneralPane(model: model)
            }
            if let error = model.error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
        }
        .formStyle(.grouped)
        .id(tab)
        .environment(\.locale, Localization.shared.locale)
        .onChange(of: Localization.shared.language, onLanguageChange)
    }
}
