import AerialCore
import SwiftUI

struct SolarSettings: View {
    let model: AppModel
    @State private var latitude = ""
    @State private var longitude = ""
    @State private var attemptedSave = false

    var body: some View {
        Form {
            Picker(tr("Schedule Mode"), selection: Binding(
                get: { model.config.scheduleMode },
                set: model.setScheduleMode
            )) {
                Text(tr("Fixed Times")).tag(ScheduleMode.fixed)
                Text(tr("System Location")).tag(ScheduleMode.systemLocation)
                Text(tr("Manual Coordinates")).tag(ScheduleMode.manualLocation)
            }
            .fixedSize()

            switch model.config.scheduleMode {
            case .fixed:
                EmptyView()
            case .manualLocation:
                coordinateEditor
            case .systemLocation:
                locationStatus
            }
            if let day = model.plan?.solarDay {
                LabeledContent(tr("Today (%@)", TimeZone.autoupdatingCurrent.identifier)) {
                    switch day.condition {
                    case .polarDay: Text(tr("Polar day"))
                    case .polarNight: Text(tr("Polar night"))
                    case .normal:
                        VStack(alignment: .leading, spacing: 3) {
                            Text(day.sunrises.isEmpty ? tr("No sunrise today") : tr("Sunrise %@", times(day.sunrises)))
                            Text(day.sunsets.isEmpty ? tr("No sunset today") : tr("Sunset %@", times(day.sunsets)))
                        }
                        .monospacedDigit()
                    }
                }
                LabeledContent(tr("Wallpaper Schedule")) {
                    let next = model.nextChange?.date ?? .distantFuture
                    let active = day.phases.last { $0.date < next }?.date
                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 4) {
                        ForEach(day.phases, id: \.date) { entry in
                            GridRow {
                                Text(time(entry.date)).monospacedDigit()
                                Label(entry.phase.name, systemImage: entry.phase.symbol)
                            }
                            .fontWeight(entry.date == active ? .semibold : .regular)
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
        }
        .formStyle(.columns)
        .onChange(of: model.config.manualCoordinate, initial: true) { _, saved in
            latitude = saved.map { String($0.latitude) } ?? ""
            longitude = saved.map { String($0.longitude) } ?? ""
            attemptedSave = false
        }
    }

    private var coordinateEditor: some View {
        Group {
            TextField(tr("Latitude"), text: $latitude, prompt: Text("-90…90"))
                .help(tr("Decimal degrees, negative south of the equator."))
            TextField(tr("Longitude"), text: $longitude, prompt: Text("-180…180"))
                .help(tr("Decimal degrees, negative west of Greenwich."))
            LabeledContent("") {
                VStack(alignment: .leading, spacing: 5) {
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
        }
        .onSubmit(saveCoordinates)
    }

    private var locationStatus: some View {
        LabeledContent(tr("Location")) {
            VStack(alignment: .leading, spacing: 5) {
                switch model.location.status {
                case .available:
                    if let saved = model.config.systemCoordinate {
                        Text(tr("Latitude %1$@ · Longitude %2$@", display(saved.latitude), display(saved.longitude)))
                            .monospacedDigit()
                    }
                case .locating:
                    HStack {
                        ProgressView().controlSize(.small)
                        Text(tr("Finding your location…"))
                    }
                case .denied:
                    Caption(tr("Allow Aerial Switcher in System Settings › Privacy & Security › Location Services."))
                case .unavailable:
                    Caption(tr("Location is unavailable."))
                case .idle:
                    EmptyView()
                }
                if model.location.status != .available {
                    Caption(model.config.systemCoordinate == nil
                            ? tr("Fixed times are used until a location is available.")
                            : tr("Using the last known location."))
                }
                if model.location.status != .locating && model.location.status != .available {
                    Button(tr("Retry Location")) { model.location.start() }
                        .controlSize(.small)
                }
            }
        }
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
        attemptedSave = true
        if let coordinate, coordinate != model.config.manualCoordinate {
            model.setManualCoordinate(coordinate)
        }
    }

    private func display(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...3)).locale(Localization.shared.locale))
    }

    private func time(_ date: Date) -> String {
        let style = Date.FormatStyle.dateTime.hour().minute().locale(Localization.shared.locale)
        if let day = Calendar.current.dateInterval(of: .day, for: date), day.duration != 86_400 {
            return date.formatted(style.timeZone(.specificName(.short)))
        }
        return date.formatted(style)
    }

    private func times(_ dates: [Date]) -> String {
        dates.map(time).formatted(.list(type: .and).locale(Localization.shared.locale))
    }
}
