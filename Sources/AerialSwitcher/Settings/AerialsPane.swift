import AerialCore
import SwiftUI

struct AerialsPane: View {
    let model: AppModel
    @State private var editingSet = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Picker(tr("Set"), selection: Binding(get: { model.config.setID ?? "" }, set: chooseSet)) {
                    if model.selectedSet == nil { Text(tr("Choose…")).tag("") }
                    ForEach(model.sets) { Text(tr($0.name)).tag($0.id) }
                    if model.catalog?.assets.isEmpty == false {
                        Divider()
                        Text(tr("Custom Set")).tag(AerialSet.customID)
                    }
                }
                if model.config.setID == AerialSet.customID {
                    Button(tr("Edit Set…")) { editingSet = true }
                }
            }

            if let download = model.download {
                ProgressView(value: (Double(download.index) + download.fraction) / Double(download.count)) {
                    Text(tr("Downloading %1$@ of %2$@", "\(download.index + 1)", "\(download.count)"))
                } currentValueLabel: {
                    if let bytes = download.totalBytes, bytes > 0 {
                        Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                    }
                }
            } else if model.canRetryDownload {
                Button(tr("Retry Download")) { model.downloadMissing() }
            }

            if let set = model.selectedSet, let plan = model.plan {
                Divider()
                SolarSettings(model: model)
                if model.config.scheduleMode == .fixed {
                    ScheduleBar(schedule: model.config.schedule(for: set), current: plan.currentPhase) { phase, time in
                        model.setTime(time, for: phase)
                    }
                    HStack {
                        Caption(tr("Drag a handle or use the arrow keys to change a start time."))
                        Spacer()
                        Button(tr("Reset to Defaults")) { model.resetSchedule() }
                            .controlSize(.small)
                            .disabled(model.config.schedules[set.id] == nil)
                    }
                } else if plan.solarDay == nil {
                    ScheduleBar(schedule: model.config.schedule(for: set), current: plan.currentPhase)
                }
            }
        }
        .sheet(isPresented: $editingSet) { CustomSetEditor(model: model) }
    }

    private func chooseSet(_ id: String) {
        if id == AerialSet.customID && model.customSet == nil {
            editingSet = true
        } else if !id.isEmpty {
            model.selectSet(id)
        }
    }
}
