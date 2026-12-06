import AerialCore
import SwiftUI

struct SolarSettings: View {
    private enum CoordinateFeedback: Equatable, Sendable { case invalid, fallback, hidden }

    private struct LocationLayout: Equatable, Sendable {
        let aerials: AerialSettingsLayout
        let locating: SystemLocation.Status?
        let hasSystemCoordinate: Bool
        let feedback: CoordinateFeedback
        let daylight: SolarDay.Condition?

        static func duration(from old: Self, to new: Self) -> Double {
            if old.aerials != new.aerials { return AerialSettingsLayout.duration(from: old.aerials, to: new.aerials) }
            if old.locating != new.locating || old.hasSystemCoordinate != new.hasSystemCoordinate { return 0.2 }
            return old.feedback != new.feedback ? 0.18 : 0.19
        }
    }

    let model: AppModel
    let solarDay: SolarDay?
    let layout: AerialSettingsLayout
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var latitude: String
    @State private var longitude: String
    @State private var attemptedSave = false

    init(model: AppModel, solarDay: SolarDay?, layout: AerialSettingsLayout) {
        self.model = model
        self.solarDay = solarDay
        self.layout = layout
        let saved = model.config.manualCoordinate
        _latitude = State(initialValue: saved.map { String($0.latitude) } ?? "")
        _longitude = State(initialValue: saved.map { String($0.longitude) } ?? "")
    }

    var body: some View {
        if layout.mode != .fixed { locationSection }
    }

    private var locationSection: some View {
        let systemMode = layout.mode == .systemLocation
        let location = LocationLayout(aerials: layout, locating: systemMode ? model.location.status : nil,
                                      hasSystemCoordinate: systemMode && model.config.systemCoordinate != nil,
                                      feedback: systemMode ? .hidden : coordinateFeedback, daylight: solarDay?.condition)
        return Section {
            if layout.mode == .manualLocation {
                coordinateEditor(location)
            } else {
                locationStatus(location)
                Toggle(tr("Update in Background Every 30 Minutes"), isOn: Binding(
                    get: { model.config.backgroundLocationUpdatesEnabled },
                    set: model.setBackgroundLocationUpdatesEnabled
                ))
                .toggleStyle(.switch)
                .reflow(location, duration: LocationLayout.duration)
                .transition(SettingsMotion.transition(0.25, reduceMotion: reduceMotion, y: -8))
            }
            if let solarDay {
                daylight(solarDay)
                    .reflow(location, duration: LocationLayout.duration)
                    .transition(SettingsMotion.transition(0.19, reduceMotion: reduceMotion, y: -6))
            }
        } header: {
            Text(tr("Location"))
                .reflow(layout, duration: AerialSettingsLayout.duration)
        } footer: {
            if solarDay != nil {
                Text(tr("Today in %@", TimeZone.autoupdatingCurrent.identifier))
                    .reflow(location, duration: LocationLayout.duration)
                    .transition(SettingsMotion.transition(0.19, reduceMotion: reduceMotion, y: -6))
            }
        }
        .transition(SettingsMotion.transition(0.25, reduceMotion: reduceMotion, y: -8))
    }

    @ViewBuilder
    private func daylight(_ day: SolarDay) -> some View {
        switch day.condition {
        case .polarDay:
            Label(tr("Polar day"), systemImage: "sun.max")
                .transition(SettingsMotion.transition(0.19, reduceMotion: reduceMotion, y: -6))
        case .polarNight:
            Label(tr("Polar night"), systemImage: "moon.stars")
                .transition(SettingsMotion.transition(0.19, reduceMotion: reduceMotion, y: -6))
        case .normal:
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 24) { solarEvents(day) }
                    .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 8) { solarEvents(day) }
            }
            .transition(SettingsMotion.transition(0.19, reduceMotion: reduceMotion, y: -6))
        }
    }

    @ViewBuilder
    private func solarEvents(_ day: SolarDay) -> some View {
        event(tr("Sunrise"), symbol: "sunrise", dates: day.sunrises)
        event(tr("Sunset"), symbol: "sunset", dates: day.sunsets)
    }

    private func event(_ title: String, symbol: String, dates: [Date]) -> some View {
        HStack(spacing: 6) {
            Label(title, systemImage: symbol)
                .labelStyle(.titleAndIcon)
                .foregroundStyle(.secondary)
            Text(dates.isEmpty ? tr("None today") : times(dates))
                .monospacedDigit()
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private var coordinateFeedback: CoordinateFeedback {
        if attemptedSave && coordinate == nil { return .invalid }
        return model.config.manualCoordinate == nil ? .fallback : .hidden
    }

    private func coordinateEditor(_ location: LocationLayout) -> some View {
        Group {
            TextField(tr("Latitude"), text: $latitude, prompt: Text("-90…90"))
                .help(tr("Decimal degrees, negative south of the equator."))
                .reflow(location, duration: LocationLayout.duration)
                .transition(SettingsMotion.transition(0.25, reduceMotion: reduceMotion, y: -8))
            TextField(tr("Longitude"), text: $longitude, prompt: Text("-180…180"))
                .help(tr("Decimal degrees, negative west of Greenwich."))
                .reflow(location, duration: LocationLayout.duration)
                .transition(SettingsMotion.transition(0.25, reduceMotion: reduceMotion, y: -8))
            VStack(alignment: .leading, spacing: 6) {
                Button(tr("Save Coordinates"), action: saveCoordinates)
                    .disabled(coordinate != nil && coordinate == model.config.manualCoordinate)
                switch location.feedback {
                case .invalid:
                    Label(tr("Enter a latitude from -90 to 90 and a longitude from -180 to 180."),
                          systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.red)
                        .transition(SettingsMotion.transition(0.18, reduceMotion: reduceMotion, y: -4))
                case .fallback:
                    Caption(tr("Fixed times are used until you save coordinates."))
                        .transition(SettingsMotion.transition(0.18, reduceMotion: reduceMotion, y: -4))
                case .hidden:
                    EmptyView()
                }
            }
            .reflow(location, duration: LocationLayout.duration)
            .transition(SettingsMotion.transition(0.25, reduceMotion: reduceMotion, y: -8))
        }
        .onSubmit(saveCoordinates)
    }

    @ViewBuilder
    private func locationStatus(_ location: LocationLayout) -> some View {
        if let saved = model.config.systemCoordinate {
            LabeledContent(tr("Coordinates")) {
                let latitude = tr(saved.latitude < 0 ? "%@° S" : "%@° N", display(abs(saved.latitude)))
                let longitude = tr(saved.longitude < 0 ? "%@° W" : "%@° E", display(abs(saved.longitude)))
                Text(tr("%1$@, %2$@", latitude, longitude))
                    .monospacedDigit()
                    .textSelection(.enabled)
            }
            .reflow(location, duration: LocationLayout.duration)
            .transition(SettingsMotion.transition(0.2, reduceMotion: reduceMotion, y: -6))
        }
        if model.location.status != .available {
            VStack(alignment: .leading, spacing: 6) {
                switch model.location.status {
                case .locating:
                    HStack {
                        ProgressView().controlSize(.small).accessibilityHidden(true)
                        Text(tr("Finding your location…"))
                    }
                    .transition(SettingsMotion.transition(0.2, reduceMotion: reduceMotion))
                case .denied:
                    Text(tr("Allow Aerial Switcher in System Settings › Privacy & Security › Location Services."))
                        .transition(SettingsMotion.transition(0.2, reduceMotion: reduceMotion))
                case .unavailable:
                    Text(tr("Location is unavailable."))
                        .transition(SettingsMotion.transition(0.2, reduceMotion: reduceMotion))
                case .idle, .available:
                    EmptyView()
                }
                Caption(model.config.systemCoordinate == nil
                        ? tr("Fixed times are used until a location is available.")
                        : tr("Using the last known location."))
            }
            .reflow(location, duration: LocationLayout.duration)
            .transition(SettingsMotion.transition(0.2, reduceMotion: reduceMotion, y: -6))
        }
        Button(tr("Refresh Location"), action: model.refreshSystemLocation)
            .controlSize(.small)
            .disabled(model.location.status == .locating)
            .reflow(location, duration: LocationLayout.duration)
            .transition(SettingsMotion.transition(0.25, reduceMotion: reduceMotion, y: -8))
    }

    private var coordinate: SolarCoordinate? {
        guard let latitude = degrees(latitude), let longitude = degrees(longitude) else { return nil }
        return SolarCoordinate(latitude: latitude, longitude: longitude)
    }

    private func degrees(_ input: String) -> Double? {
        let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
        let separator = Locale.autoupdatingCurrent.decimalSeparator ?? "."
        return Double(text.replacingOccurrences(of: separator, with: "."))
    }

    private func saveCoordinates() {
        guard let coordinate else {
            attemptedSave = true
            return
        }
        if coordinate != model.config.manualCoordinate {
            model.setManualCoordinate(coordinate)
        }
        latitude = String(coordinate.latitude)
        longitude = String(coordinate.longitude)
        attemptedSave = false
    }

    private func display(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...3)).locale(Localization.shared.locale))
    }

    private func times(_ dates: [Date]) -> String {
        let locale = Localization.shared.locale
        return dates.map { ScheduleTimeline.timeText(for: $0, locale: locale) }.formatted(.list(type: .and).locale(locale))
    }
}
