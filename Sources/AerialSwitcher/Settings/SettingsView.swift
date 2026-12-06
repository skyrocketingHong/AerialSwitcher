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
    let selection: SettingsSelection
    let onLanguageChange: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                let active = selection.tab == tab
                let duration = selection.duration
                let x: CGFloat = active || reduceMotion ? 0 : (tab == .aerials ? -16 : 16)
                let opacity: Animation = if reduceMotion {
                    .easeInOut(duration: 0.15)
                } else if active {
                    .easeOut(duration: duration * 0.5).delay(duration * 0.5)
                } else {
                    .easeOut(duration: duration * 0.3)
                }

                Group {
                    if let visit = selection.visits[tab] {
                        SettingsForm(model: model, tab: tab, focusOnEntry: visit > 0)
                            .id(visit)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(reduceMotion ? nil : .easeInOut(duration: duration)) { pane in
                    pane.visualEffect { effect, _ in effect.offset(x: x) }
                }
                .animation(opacity) { pane in
                    pane.opacity(active ? 1 : 0)
                }
                .zIndex(active ? 1 : 0)
                .allowsHitTesting(active)
                .accessibilityHidden(!active)
            }
        }
        .clipped()
        .environment(\.locale, Localization.shared.locale)
        .onChange(of: Localization.shared.language, onLanguageChange)
    }
}

private struct SettingsForm: View {
    let model: AppModel
    let tab: SettingsTab
    let focusOnEntry: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scrollY: CGFloat = 0

    var body: some View {
        let aerials = tab == .aerials ? AerialSettingsLayout(model: model) : nil
        Form {
            switch tab {
            case .aerials:
                if let aerials { AerialsPane(model: model, layout: aerials, focusOnEntry: focusOnEntry) }
            case .general: GeneralPane(model: model, focusOnEntry: focusOnEntry)
            }
            if let error = model.error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                        .textSelection(.enabled)
                        .reflow(aerials) { previous, next in
                            guard let previous, let next else { return 0.17 }
                            return AerialSettingsLayout.duration(from: previous, to: next)
                        }
                }
                .transition(SettingsMotion.transition(0.17, reduceMotion: reduceMotion, y: -4))
            }
        }
        .formStyle(.grouped)
        .coordinateSpace(.named(SettingsMotion.formSpace))
        .onScrollGeometryChange(for: CGFloat.self, of: { $0.contentOffset.y }) { _, offset in scrollY = offset }
        .environment(\.settingsFormScrollY, scrollY)
    }
}
