import AerialCore
import SwiftUI

struct CustomSetEditor: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @AccessibilityFocusState private var titleFocused: Bool
    @State private var installed = Set<String>()
    @State private var assignments: [DayPhase: String]

    init(model: AppModel) {
        self.model = model
        _assignments = State(initialValue: model.config.customAssignments)
    }

    var body: some View {
        let assets = (model.catalog?.assets ?? []).sorted {
            $0.pickerLabel.localizedStandardCompare($1.pickerLabel) == .orderedAscending
        }
        let local = assets.filter { installed.contains($0.id) }
        let remote = assets.filter { !installed.contains($0.id) && $0.videoURL != nil }
        VStack(alignment: .leading, spacing: 16) {
            Text(tr("Custom Set")).font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($titleFocused)
                .onAppear { titleFocused = true }
            Caption(tr("Choose which aerial to show in each phase. Empty phases are skipped."))
            Form {
                ForEach(DayPhase.allCases, id: \.self) { phase in
                    Picker(phase.name, selection: Binding(
                        get: { assignments[phase].flatMap { id in assets.contains { $0.id == id } ? id : nil } ?? "" },
                        set: { assignments[phase] = $0.isEmpty ? nil : $0 }
                    )) {
                        Text(tr("Skip Phase")).tag("")
                        if !local.isEmpty {
                            Section(tr("Downloaded")) {
                                ForEach(local) { Text($0.pickerLabel).tag($0.id) }
                            }
                        }
                        if !remote.isEmpty {
                            Section(tr("Available to Download")) {
                                ForEach(remote) { Text($0.pickerLabel).tag($0.id) }
                            }
                        }
                    }
                    .lineLimit(1)
                }
            }
            HStack {
                Spacer()
                Button(tr("Cancel")) { dismiss() }.keyboardShortcut(.cancelAction)
                Button(tr("Use Set")) {
                    model.applyCustomSet(assignments)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!assets.contains { assignments.values.contains($0.id) })
            }
        }
        .padding(24)
        .frame(width: 430)
        .onChange(of: model.download == nil, initial: true) {
            installed = Set(assets.filter(model.isDownloaded).map(\.id))
        }
    }
}
