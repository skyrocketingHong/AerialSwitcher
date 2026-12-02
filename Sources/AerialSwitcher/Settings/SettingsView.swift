import SwiftUI

enum SettingsTab: String, CaseIterable {
    case aerials, general

    @MainActor var title: String {
        switch self {
        case .aerials: tr("Aerials")
        case .general: tr("General")
        }
    }

    var symbol: String {
        switch self {
        case .aerials: "mountain.2"
        case .general: "gearshape"
        }
    }
}

struct SettingsView: View {
    let model: AppModel
    let tab: SettingsTab
    let onHeightChange: (CGFloat) -> Void
    let onLanguageChange: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                switch tab {
                case .aerials:
                    AerialsPane(model: model)
                case .general:
                    GeneralPane(model: model)
                    Divider()
                    Button(tr("About")) { AboutPanel.show() }
                }

                if let error = model.error {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(24)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onHeightChange($0) }
        }
        .id(tab)
        .onChange(of: Localization.shared.language) { onLanguageChange() }
    }
}
