import AerialCore
import SwiftUI

struct AerialsPane: View {
    let model: AppModel
    @State private var editingSet = false

    var body: some View {
        Section {
            Picker(tr("Wallpaper Set"), selection: Binding(get: { model.config.setID ?? "" }, set: chooseSet)) {
                if model.selectedSet == nil { Text(tr("Choose…")).tag("") }
                ForEach(model.sets) { Text(tr($0.name)).tag($0.id) }
                if model.catalog?.assets.isEmpty == false {
                    Divider()
                    Text(tr("Custom Set")).tag(AerialSet.customID)
                }
            }
            .sheet(isPresented: $editingSet) { CustomSetEditor(model: model) }

            if model.config.setID == AerialSet.customID {
                Button(tr("Edit Set…")) { editingSet = true }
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
        }

        if let set = model.selectedSet, let plan = model.plan {
            Section(tr("Wallpaper Schedule")) {
                Picker(tr("Mode"), selection: Binding(
                    get: { model.config.scheduleMode },
                    set: model.setScheduleMode
                )) {
                    Text(tr("Fixed Times")).tag(ScheduleMode.fixed)
                    Text(tr("System Location")).tag(ScheduleMode.systemLocation)
                    Text(tr("Manual Coordinates")).tag(ScheduleMode.manualLocation)
                }

                ScheduleBar(
                    fixedSchedule: model.config.schedule(for: set),
                    solarDay: plan.solarDay,
                    current: plan.currentPhase,
                    nextChange: plan.nextChange?.date,
                    mode: model.config.scheduleMode
                ) { phase, time in
                    model.setTime(time, for: phase)
                }
                .padding(.vertical, 4)

                if model.config.scheduleMode == .fixed {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Caption(tr("Drag a handle or use the arrow keys to change a start time."))
                        Spacer(minLength: 0)
                        Button(tr("Reset to Defaults")) { model.resetSchedule() }
                            .controlSize(.small)
                            .fixedSize()
                            .disabled(model.config.schedules[set.id] == nil)
                    }
                }
            }
            SolarSettings(model: model, solarDay: plan.solarDay)
        }
    }

    private func chooseSet(_ id: String) {
        if id == AerialSet.customID && model.customSet == nil {
            editingSet = true
        } else if !id.isEmpty {
            model.selectSet(id)
        }
    }
}
