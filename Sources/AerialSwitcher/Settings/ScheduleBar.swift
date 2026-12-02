import AerialCore
import SwiftUI

/// A shared day timeline. Only a fixed schedule exposes editing controls.
struct ScheduleBar: View {
    let fixedSchedule: Schedule
    let solarDay: SolarDay?
    let current: DayPhase?
    let nextChange: Date?
    let mode: ScheduleMode
    let onChange: (DayPhase, TimeOfDay) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: (phase: DayPhase, time: TimeOfDay)?

    private let trackHeight: CGFloat = 28
    private let step = 15

    var body: some View {
        let source = solarDay.map { ScheduleTimeline(solar: $0, locale: Localization.shared.locale) }
            ?? ScheduleTimeline(fixed: fixedSchedule)
        let preview = mode == .fixed && drag != nil ? ScheduleTimeline(fixed: editedSchedule) : source
        let active = activeEntry(in: preview)
        let motion: Animation? = reduceMotion ? nil : .easeInOut(duration: 0.3)

        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .leading) {
                    track(preview.segments, width: width)
                    ForEach(preview.legend) { entry in
                        if entry.id.occurrence >= 0 {
                            Capsule()
                                .fill(.white)
                                .frame(width: mode == .fixed ? 6 : 2, height: trackHeight + (mode == .fixed ? 8 : 0))
                                .shadow(color: .black.opacity(mode == .fixed ? 0.35 : 0), radius: 2, y: 1)
                                .frame(width: 20, height: trackHeight + 8)
                                .offset(x: CGFloat(entry.start) * width - 10)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    if mode == .fixed {
                        let entries = editedSchedule.entries
                        ForEach(Array(entries.enumerated()), id: \.element.phase) { index, entry in
                            handle(for: entry.phase, at: index, in: entries, width: width)
                        }
                    }
                }
                .coordinateSpace(name: "bar")
                .frame(height: trackHeight + 8)
            }
            .frame(height: trackHeight + 8)

            scale(preview.ticks)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 124), alignment: .leading)], alignment: .leading, spacing: 8) {
                ForEach(preview.legend) { entry in
                    HStack(spacing: 6) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(entry.phase.color)
                            .frame(width: 10, height: 10)
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: 5) { legendLabel(entry, active: entry.id == active) }
                                .fixedSize()
                            VStack(alignment: .leading, spacing: 2) { legendLabel(entry, active: entry.id == active) }
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            .padding(.top, 6)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tr("Wallpaper Schedule"))
        // Animate committed schedule boundaries and mode changes. A drag only updates
        // its local preview, so the handle follows the pointer without interpolation.
        .animation(motion, value: source)
        .animation(motion, value: mode)
        .onChange(of: mode) { drag = nil }
    }

    private var editedSchedule: Schedule {
        var schedule = fixedSchedule
        if let drag { schedule.times[drag.phase] = drag.time }
        return schedule
    }

    private func activeEntry(in timeline: ScheduleTimeline) -> ScheduleTimeline.Entry.ID? {
        if solarDay != nil {
            let next = nextChange ?? .distantFuture
            if let active = timeline.legend.last(where: { $0.date.map { $0 < next } == true }),
               active.phase == current { return active.id }
        }
        return timeline.legend.first { $0.phase == current }?.id
    }

    @ViewBuilder
    private func legendLabel(_ entry: ScheduleTimeline.Entry, active: Bool) -> some View {
        Text(entry.phase.name).fontWeight(active ? .semibold : .regular)
        Text(entry.timeText).monospacedDigit().foregroundStyle(.secondary)
    }

    private func scale(_ ticks: [ScheduleTimeline.Tick]) -> some View {
        Text("00:00")
            .hidden()
            .frame(maxWidth: .infinity)
            .overlay {
                GeometryReader { geometry in
                    ForEach(ticks) { tick in
                        let anchor: CGFloat = tick.hour == 0 ? 0 : (tick.hour == 24 ? 1 : 0.5)
                        Text(tick.label)
                            .fixedSize()
                            .frame(width: geometry.size.width, alignment: anchor == 0 ? .leading : (anchor == 1 ? .trailing : .center))
                            .offset(x: (CGFloat(tick.position) - anchor) * geometry.size.width)
                    }
                }
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }

    private func track(_ segments: [ScheduleTimeline.Entry], width: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            // Keep the track covered while segments appear or disappear at polar latitudes.
            Rectangle().fill(segments.first?.phase.color ?? .clear)
            ForEach(segments) { segment in
                let spanWidth = CGFloat(segment.end - segment.start) * width
                Rectangle()
                    .fill(segment.phase.color)
                    .frame(width: spanWidth, height: trackHeight)
                    .overlay {
                        if spanWidth > 26 {
                            Image(systemName: segment.phase.symbol)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(segment.phase == .evening || segment.phase == .night ? Color.white : Color.black.opacity(0.8))
                        }
                    }
                    .offset(x: CGFloat(segment.start) * width)
                    .transition(.opacity)
            }
        }
        .frame(width: width, height: trackHeight, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .accessibilityHidden(true)
    }

    private func handle(for phase: DayPhase, at index: Int, in entries: [(phase: DayPhase, start: TimeOfDay)], width: CGFloat) -> some View {
        let lower = index > 0 ? entries[index - 1].start.minutes + step : 0
        let upper = index + 1 < entries.count ? entries[index + 1].start.minutes - step : 1440 - step
        let start = entries[index].start
        let bounds = min(lower, start.minutes)...max(upper, start.minutes)
        let x = CGFloat(start.minutes) / 1440 * width

        func time(displacedBy dx: CGFloat) -> TimeOfDay {
            let origin = fixedSchedule.times[phase]?.minutes ?? start.minutes
            let ticks = Int((dx / max(1, width) * 1440 / CGFloat(step)).rounded())
            return TimeOfDay(hour: 0, minute: min(max(origin + ticks * step, bounds.lowerBound), bounds.upperBound))
        }

        func adjust(by delta: Int) {
            onChange(phase, TimeOfDay(hour: 0, minute: min(max(start.minutes + delta, bounds.lowerBound), bounds.upperBound)))
        }

        return Color.clear
            .frame(width: 20, height: trackHeight + 8)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("bar"))
                    .onChanged { drag = (phase, time(displacedBy: $0.translation.width)) }
                    .onEnded {
                        onChange(phase, time(displacedBy: $0.translation.width))
                        drag = nil
                    }
            )
            .focusable()
            .onKeyPress(.leftArrow) { adjust(by: -step); return .handled }
            .onKeyPress(.rightArrow) { adjust(by: step); return .handled }
            .accessibilityLabel(phase.name)
            .accessibilityValue(start.description)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: adjust(by: step)
                case .decrement: adjust(by: -step)
                @unknown default: break
                }
            }
            .pointerStyle(.columnResize)
            .help(tr("%1$@ starts at %2$@", phase.name, start.description))
            .offset(x: x - 10)
    }
}

extension DayPhase {
    var color: Color {
        switch self {
        case .sunrise: Color(red: 0.98, green: 0.69, blue: 0.47)
        case .morning: Color(red: 0.96, green: 0.79, blue: 0.42)
        case .day: Color(red: 0.36, green: 0.67, blue: 0.95)
        case .sunset: Color(red: 0.95, green: 0.50, blue: 0.33)
        case .evening: Color(red: 0.52, green: 0.40, blue: 0.75)
        case .night: Color(red: 0.17, green: 0.21, blue: 0.45)
        }
    }
}
