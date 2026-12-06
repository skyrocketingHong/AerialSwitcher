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

    private struct DragPreview: Equatable {
        let phase: DayPhase
        let time: TimeOfDay
        let position: CGFloat
        let origin: CGFloat
        let started: Date
    }

    private struct HandleReturn {
        let start: CGFloat
        let end: CGFloat
        let velocity: CGFloat
        let started = Date.now
        private let spring = Spring(duration: 0.22, bounce: 0)

        var duration: Double {
            spring.settlingDuration(target: end - start, initialVelocity: velocity, epsilon: 0.0001)
        }

        func position(at date: Date) -> CGFloat {
            let elapsed = max(0, date.timeIntervalSince(started))
            return elapsed < duration ? start + spring.value(target: end - start, initialVelocity: velocity, time: elapsed) : end
        }

        func velocity(at date: Date) -> CGFloat {
            let elapsed = max(0, date.timeIntervalSince(started))
            return elapsed < duration ? spring.velocity(target: end - start, initialVelocity: velocity, time: elapsed) : 0
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState private var drag: DragPreview?
    @FocusState private var focusedPhase: DayPhase?
    @State private var cancelledPhase: DayPhase?
    @State private var finishedDrag: Date?
    @State private var handleReturns: [DayPhase: HandleReturn] = [:]

    private let trackHeight: CGFloat = 28
    private let step = 15

    var body: some View {
        let source = solarDay.map { ScheduleTimeline(solar: $0, locale: Localization.shared.locale) }
            ?? ScheduleTimeline(fixed: fixedSchedule)
        let preview = activeDrag != nil ? ScheduleTimeline(fixed: editedSchedule) : source
        let active = activeEntry(in: preview)
        let duration = SettingsMotion.isKeyboardEvent ? 0.16 : 0.3

        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack(alignment: .leading) {
                    track(preview.segments, width: width, duration: duration)
                    markers(preview.legend, width: width, duration: duration)
                    if mode == .fixed {
                        let entries = fixedSchedule.entries
                        ForEach(Array(entries.enumerated()), id: \.element.phase) { index, entry in
                            handle(for: entry.phase, at: index, in: entries, width: width)
                        }
                    }
                }
                .coordinateSpace(name: "bar")
                .frame(height: trackHeight + 8)
            }
            .frame(height: trackHeight + 8)
            .transaction(value: source) { transaction in
                if !reduceMotion, transaction.animation == nil {
                    transaction.animation = .easeInOut(duration: duration)
                }
            }
            .animation(reduceMotion ? nil : .easeInOut(duration: duration), value: mode)

            scale(preview.ticks)
                .animation(reduceMotion ? nil : .easeInOut(duration: duration), value: source.ticks)

            ScheduleLegend(entries: preview.legend, active: active)
                .padding(.top, 6)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tr("Wallpaper Schedule"))
        .onChange(of: mode) {
            if mode != .fixed {
                cancelledPhase = drag?.phase
                handleReturns.removeAll()
            }
        }
        .onChange(of: source) {
            guard mode == .fixed else { return }
            let now = Date.now
            for (phase, flight) in handleReturns {
                if let time = fixedSchedule.times[phase] {
                    if CGFloat(time.minutes) / 1_440 != flight.end {
                        returnHandle(phase, from: flight.position(at: now), to: time, velocity: flight.velocity(at: now))
                    }
                } else {
                    handleReturns[phase] = nil
                }
            }
        }
        .onChange(of: drag) { previous, next in
            guard next == nil, let previous else { return }
            if finishedDrag != previous.started, cancelledPhase != previous.phase, mode == .fixed,
               let time = fixedSchedule.times[previous.phase] {
                returnHandle(previous.phase, from: previous.position, to: time)
            }
            cancelledPhase = nil
        }
        .onChange(of: reduceMotion) { if reduceMotion { handleReturns.removeAll() } }
    }

    private var activeDrag: DragPreview? {
        guard mode == .fixed, let drag, drag.phase != cancelledPhase else { return nil }
        return drag
    }

    private var editedSchedule: Schedule {
        var schedule = fixedSchedule
        if let drag = activeDrag { schedule.times[drag.phase] = drag.time }
        return schedule
    }

    private func markers(_ entries: [ScheduleTimeline.Entry], width: CGFloat, duration: Double) -> some View {
        let flights = reduceMotion || mode != .fixed ? [:] : handleReturns
        let paused = !flights.keys.contains { $0 != activeDrag?.phase }
        return TimelineView(.animation(paused: paused)) { context in
            ZStack(alignment: .leading) {
                ForEach(entries.filter { $0.id.occurrence >= 0 }) { entry in
                    let flight = flights[entry.phase]
                    let moving = activeDrag?.phase == entry.phase || flight != nil
                    TimelineHandleShape(width: mode == .fixed ? 6 : 2, height: trackHeight + (mode == .fixed ? 8 : 0))
                        .fill(.white)
                        .frame(width: 20, height: trackHeight + 8)
                        .shadow(color: .black.opacity(mode == .fixed ? 0.35 : 0), radius: 2, y: 1)
                        .offset(x: markerPosition(entry, at: context.date, returning: flight) * width - 10)
                        .transaction { if moving { $0.animation = nil } }
                        .zIndex(moving ? 1 : 0)
                        .transition(SettingsMotion.transition(duration, reduceMotion: reduceMotion))
                        .task(id: flight?.started) {
                            guard let flight else { return }
                            do { try await Task.sleep(for: .seconds(flight.duration)) } catch { return }
                            if handleReturns[entry.phase]?.started == flight.started { handleReturns[entry.phase] = nil }
                        }
                }
            }
            .frame(width: width, height: trackHeight + 8, alignment: .leading)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func markerPosition(_ entry: ScheduleTimeline.Entry, at date: Date, returning flight: HandleReturn?) -> CGFloat {
        if let drag = activeDrag, drag.phase == entry.phase { return drag.position }
        if let flight { return flight.position(at: date) }
        return CGFloat(entry.start)
    }

    private func returnHandle(_ phase: DayPhase, from position: CGFloat, to time: TimeOfDay, velocity: CGFloat = 0) {
        let end = CGFloat(time.minutes) / 1_440
        handleReturns[phase] = reduceMotion || (abs(position - end) < 0.0001 && abs(velocity) < 0.0001) ? nil
            : HandleReturn(start: position, end: end, velocity: velocity)
    }

    private func activeEntry(in timeline: ScheduleTimeline) -> ScheduleTimeline.Entry.ID? {
        if solarDay != nil {
            let next = nextChange ?? .distantFuture
            if let active = timeline.legend.last(where: { $0.date.map { $0 < next } == true }),
               active.phase == current { return active.id }
        }
        return timeline.legend.first { $0.phase == current }?.id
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

    private func track(_ segments: [ScheduleTimeline.Entry], width: CGFloat, duration: Double) -> some View {
        ZStack(alignment: .leading) {
            // Keep the track covered while segments appear or disappear at polar latitudes.
            Rectangle().fill(segments.first?.phase.color ?? .clear)
            ForEach(segments) { segment in
                let span = CGFloat(segment.end - segment.start)
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(segment.phase.color)
                        .frame(width: width, height: trackHeight)
                        .scaleEffect(x: span, y: 1, anchor: .leading)
                        .offset(x: CGFloat(segment.start) * width)

                    if span * width > 26 {
                        Image(systemName: segment.phase.symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(segment.phase == .evening || segment.phase == .night ? Color.white : Color.black.opacity(0.8))
                            .frame(width: width, height: trackHeight)
                            .offset(x: (CGFloat(segment.start) + span / 2 - 0.5) * width)
                            .transition(SettingsMotion.transition(duration, reduceMotion: reduceMotion))
                    }
                }
                .transition(SettingsMotion.transition(duration, reduceMotion: reduceMotion))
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
        let presented = activeDrag?.phase == phase ? activeDrag?.time ?? start : start
        let bounds = min(lower, start.minutes)...max(upper, start.minutes)
        let x = CGFloat(start.minutes) / 1440 * width
        let left = CGFloat(bounds.lowerBound) / 1440 * width
        let right = CGFloat(bounds.upperBound) / 1440 * width

        func visualOrigin(at date: Date) -> CGFloat {
            guard !reduceMotion, let flight = handleReturns[phase] else { return x }
            let position = flight.position(at: date) * width
            let edge = min(max(position, left), right)
            let overrun = position - edge
            return edge + 12 * overrun / max(0.5, 12 - abs(overrun))
        }

        func presentation(_ rawPosition: CGFloat) -> (position: CGFloat, velocityFactor: CGFloat) {
            let edge = min(max(rawPosition, left), right)
            let overrun = rawPosition - edge
            let damping = 12 / (12 + abs(overrun))
            return ((edge + damping * overrun) / max(1, width), damping * damping)
        }

        func time(displacedBy dx: CGFloat) -> TimeOfDay {
            let origin = fixedSchedule.times[phase]?.minutes ?? start.minutes
            let ticks = Int((dx / max(1, width) * 1440 / CGFloat(step)).rounded())
            return TimeOfDay(hour: 0, minute: min(max(origin + ticks * step, bounds.lowerBound), bounds.upperBound))
        }

        func adjust(by delta: Int) {
            let time = TimeOfDay(hour: 0, minute: min(max(start.minutes + delta, bounds.lowerBound), bounds.upperBound))
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { onChange(phase, time) }
        }

        return Color.clear
            .frame(width: 20, height: trackHeight + 8)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named("bar"))
                    .updating($drag) { value, preview, transaction in
                        transaction.animation = nil
                        let time = time(displacedBy: value.translation.width)
                        let origin = preview?.origin ?? visualOrigin(at: value.time)
                        let moved = presentation(origin + value.translation.width)
                        let position = reduceMotion ? CGFloat(time.minutes) / 1_440 : moved.position
                        preview = DragPreview(phase: phase, time: time, position: position, origin: origin,
                                              started: preview?.started ?? value.time)
                    }
                    .onChanged { _ in if focusedPhase != phase { focusedPhase = phase } }
                    .onEnded {
                        guard cancelledPhase != phase else { return }
                        let origin = drag?.origin ?? visualOrigin(at: $0.time)
                        let moved = presentation(origin + $0.translation.width)
                        let velocity = $0.velocity.width * moved.velocityFactor / max(1, width)
                        let destination = time(displacedBy: $0.translation.width)
                        finishedDrag = drag?.started
                        returnHandle(phase, from: moved.position, to: destination, velocity: velocity)
                        withAnimation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0)) {
                            onChange(phase, destination)
                        }
                    }
            )
            .focusable()
            .focused($focusedPhase, equals: phase)
            .onKeyPress(.escape) {
                guard let drag = activeDrag, drag.phase == phase else { return .ignored }
                returnHandle(phase, from: drag.position, to: start)
                withAnimation(reduceMotion ? nil : .spring(duration: 0.22, bounce: 0)) { cancelledPhase = phase }
                return .handled
            }
            .onKeyPress(.leftArrow) { adjust(by: -step); return .handled }
            .onKeyPress(.rightArrow) { adjust(by: step); return .handled }
            .accessibilityLabel(phase.name)
            .accessibilityValue(presented.description)
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: adjust(by: step)
                case .decrement: adjust(by: -step)
                @unknown default: break
                }
            }
            .pointerStyle(.columnResize)
            .help(tr("%1$@ starts at %2$@", phase.name, presented.description))
            .offset(x: x - 10)
    }
}

private struct TimelineHandleShape: Shape {
    var width: CGFloat
    var height: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(width, height) }
        set { (width, height) = (newValue.first, newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        Capsule().path(in: CGRect(x: rect.midX - width / 2, y: rect.midY - height / 2, width: width, height: height))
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
