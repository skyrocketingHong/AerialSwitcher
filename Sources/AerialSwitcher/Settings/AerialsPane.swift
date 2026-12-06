import AerialCore
import SwiftUI

struct AerialSettingsLayout: Equatable, Sendable {
    enum Download: Equatable, Sendable { case progress, retry, hidden }

    let mode: ScheduleMode
    let download: Download
    let canEdit: Bool
    let hasSchedule: Bool

    @MainActor init(model: AppModel) {
        mode = model.config.scheduleMode
        download = model.download != nil ? .progress : (model.canRetryDownload ? .retry : .hidden)
        canEdit = model.config.setID == AerialSet.customID
        hasSchedule = model.selectedSet != nil && model.plan != nil
    }

    static func duration(from old: Self, to new: Self) -> Double {
        if old.mode != new.mode { return 0.25 }
        if old.hasSchedule != new.hasSchedule { return 0.23 }
        return old.download != new.download ? 0.19 : 0.18
    }
}

struct AerialsPane: View {
    let model: AppModel
    let layout: AerialSettingsLayout
    let focusOnEntry: Bool
    @State private var editingSet = false
    @State private var didFocus = false
    @State private var editorOrigin: Control = .wallpaper
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private enum Control: Hashable { case wallpaper, retry, edit, mode }
    @FocusState private var focus: Control?
    @AccessibilityFocusState private var accessibilityFocus: Control?

    var body: some View {
        let download = model.download
        Section {
            Picker(tr("Wallpaper Set"), selection: Binding(get: { model.config.setID ?? "" }, set: chooseSet)) {
                if model.selectedSet == nil { Text(tr("Choose…")).tag("") }
                ForEach(model.sets) { Text(tr($0.name)).tag($0.id) }
                if model.catalog?.assets.isEmpty == false {
                    Divider()
                    Text(tr("Custom Set")).tag(AerialSet.customID)
                }
            }
            .focused($focus, equals: .wallpaper)
            .defaultFocus($focus, .wallpaper)
            .accessibilityFocused($accessibilityFocus, equals: .wallpaper)
            .onAppear {
                if focusOnEntry, !didFocus {
                    didFocus = true
                    accessibilityFocus = .wallpaper
                }
            }
            .sheet(isPresented: $editingSet, onDismiss: {
                let destination: Control = editorOrigin == .edit && model.config.setID == AerialSet.customID ? .edit : .wallpaper
                focus = destination
                accessibilityFocus = destination
            }) { CustomSetEditor(model: model) }
            .onChange(of: layout) { _, next in
                if (next.download != .retry && focus == .retry) || (!next.canEdit && focus == .edit) {
                    focus = .wallpaper
                }
            }

            if layout.canEdit {
                Button(tr("Edit Set…")) {
                    editorOrigin = .edit
                    editingSet = true
                }
                .focused($focus, equals: .edit)
                .accessibilityFocused($accessibilityFocus, equals: .edit)
                .transition(SettingsMotion.transition(0.18, reduceMotion: reduceMotion, y: -6))
            }

            if let download {
                ProgressView(value: (Double(download.index) + download.fraction) / Double(download.count)) {
                    Text(tr("Downloading %1$@ of %2$@", "\(download.index + 1)", "\(download.count)"))
                } currentValueLabel: {
                    if let bytes = download.totalBytes, bytes > 0 {
                        Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))
                    }
                }
                .reflow(layout, duration: AerialSettingsLayout.duration)
                .transition(SettingsMotion.transition(0.19, reduceMotion: reduceMotion, y: -6))
            } else if layout.download == .retry {
                Button(tr("Retry Download")) { model.downloadMissing() }
                    .focused($focus, equals: .retry)
                    .reflow(layout, duration: AerialSettingsLayout.duration)
                    .transition(SettingsMotion.transition(0.19, reduceMotion: reduceMotion, y: -6))
            }
        }

        if let set = model.selectedSet, let plan = model.plan {
            Section {
                Picker(tr("Mode"), selection: Binding(
                    get: { model.config.scheduleMode },
                    set: model.setScheduleMode
                )) {
                    Text(tr("Fixed Times")).tag(ScheduleMode.fixed)
                    Text(tr("System Location")).tag(ScheduleMode.systemLocation)
                    Text(tr("Manual Coordinates")).tag(ScheduleMode.manualLocation)
                }
                .focused($focus, equals: .mode)
                .reflow(layout, duration: AerialSettingsLayout.duration)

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
                .reflow(layout, duration: AerialSettingsLayout.duration)

                if model.config.scheduleMode == .fixed {
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Caption(tr("Drag a handle or use the arrow keys to change a start time."))
                        Spacer(minLength: 0)
                        Button(tr("Reset to Defaults")) { model.resetSchedule() }
                            .controlSize(.small)
                            .fixedSize()
                            .disabled(model.config.schedules[set.id] == nil)
                    }
                    .reflow(layout, duration: AerialSettingsLayout.duration)
                    .transition(SettingsMotion.transition(0.25, reduceMotion: reduceMotion, y: -8))
                }
            } header: {
                Text(tr("Wallpaper Schedule"))
                    .reflow(layout, duration: AerialSettingsLayout.duration)
            }
            .transition(SettingsMotion.transition(0.23, reduceMotion: reduceMotion, y: -8))
            SolarSettings(model: model, solarDay: plan.solarDay, layout: layout)
        }
    }

    private func chooseSet(_ id: String) {
        if id == AerialSet.customID && model.customSet == nil {
            editorOrigin = .wallpaper
            editingSet = true
        } else if !id.isEmpty {
            model.selectSet(id)
        }
    }
}
