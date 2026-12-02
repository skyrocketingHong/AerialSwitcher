import AerialCore
import SwiftUI

struct SolarSettings: View {
    let model: AppModel
    let solarDay: SolarDay?
    @State private var latitude: String
    @State private var longitude: String
    @State private var attemptedSave = false

    init(model: AppModel, solarDay: SolarDay?) {
        self.model = model
        self.solarDay = solarDay
        let saved = model.config.manualCoordinate
        _latitude = State(initialValue: saved.map { String($0.latitude) } ?? "")
        _longitude = State(initialValue: saved.map { String($0.longitude) } ?? "")
    }

    var body: some View {
        if model.config.scheduleMode != .fixed { locationSection }
    }

    private var locationSection: some View {
        Section {
            if model.config.scheduleMode == .manualLocation {
                coordinateEditor
            } else {
                locationStatus
                Toggle(tr("Update in Background Every 30 Minutes"), isOn: Binding(
                    get: { model.config.backgroundLocationUpdatesEnabled },
                    set: model.setBackgroundLocationUpdatesEnabled
                ))
                .toggleStyle(.switch)
            }
            if let solarDay {
                daylight(solarDay)
            }
        } header: {
            Text(tr("Location"))
        } footer: {
            if solarDay != nil {
                Text(tr("Today in %@", TimeZone.autoupdatingCurrent.identifier))
            }
        }
    }

    @ViewBuilder
    private func daylight(_ day: SolarDay) -> some View {
        switch day.condition {
        case .polarDay:
            Label(tr("Polar day"), systemImage: "sun.max")
        case .polarNight:
            Label(tr("Polar night"), systemImage: "moon.stars")
        case .normal:
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 24) { solarEvents(day) }
                    .fixedSize(horizontal: true, vertical: false)
                VStack(alignment: .leading, spacing: 8) { solarEvents(day) }
            }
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

    private var coordinateEditor: some View {
        Group {
            TextField(tr("Latitude"), text: $latitude, prompt: Text("-90…90"))
                .help(tr("Decimal degrees, negative south of the equator."))
            TextField(tr("Longitude"), text: $longitude, prompt: Text("-180…180"))
                .help(tr("Decimal degrees, negative west of Greenwich."))
            VStack(alignment: .leading, spacing: 6) {
                Button(tr("Save Coordinates"), action: saveCoordinates)
                    .disabled(coordinate != nil && coordinate == model.config.manualCoordinate)
                if attemptedSave && coordinate == nil {
                    Label(tr("Enter a latitude from -90 to 90 and a longitude from -180 to 180."),
                          systemImage: "exclamationmark.triangle")
                        .font(.caption)
                        .foregroundStyle(.red)
                } else if model.config.manualCoordinate == nil {
                    Caption(tr("Fixed times are used until you save coordinates."))
                }
            }
        }
        .onSubmit(saveCoordinates)
    }

    @ViewBuilder
    private var locationStatus: some View {
        if let saved = model.config.systemCoordinate {
            LabeledContent(tr("Coordinates")) {
                let latitude = tr(saved.latitude < 0 ? "%@° S" : "%@° N", display(abs(saved.latitude)))
                let longitude = tr(saved.longitude < 0 ? "%@° W" : "%@° E", display(abs(saved.longitude)))
                Text(tr("%1$@, %2$@", latitude, longitude))
                    .monospacedDigit()
                    .textSelection(.enabled)
            }
        }
        if model.location.status != .available {
            VStack(alignment: .leading, spacing: 6) {
                switch model.location.status {
                case .locating:
                    HStack {
                        ProgressView().controlSize(.small).accessibilityHidden(true)
                        Text(tr("Finding your location…"))
                    }
                case .denied:
                    Text(tr("Allow Aerial Switcher in System Settings › Privacy & Security › Location Services."))
                case .unavailable:
                    Text(tr("Location is unavailable."))
                case .idle, .available:
                    EmptyView()
                }
                Caption(model.config.systemCoordinate == nil
                        ? tr("Fixed times are used until a location is available.")
                        : tr("Using the last known location."))
            }
        }
        Button(tr("Refresh Location"), action: model.refreshSystemLocation)
            .controlSize(.small)
            .disabled(model.location.status == .locating)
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
