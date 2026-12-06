import AerialCore
import SwiftUI

struct ScheduleLegend: View {
    let entries: [ScheduleTimeline.Entry]
    let active: ScheduleTimeline.Entry.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private static let coordinateSpace = "scheduleLegend"

    var body: some View {
        let order = entries.map(\.id)
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 124), alignment: .leading)], alignment: .leading, spacing: 8) {
            ForEach(entries) { entry in
                HStack(spacing: 6) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(entry.phase.color)
                        .frame(width: 10, height: 10)
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 5) { label(entry) }.fixedSize()
                        VStack(alignment: .leading, spacing: 2) { label(entry) }
                    }
                }
                .accessibilityElement(children: .combine)
                .modifier(LegendItemMotion(order: order, space: Self.coordinateSpace))
                .transition(SettingsMotion.transition(0.25, reduceMotion: reduceMotion))
            }
        }
        .coordinateSpace(.named(Self.coordinateSpace))
        .clipped()
    }

    @ViewBuilder
    private func label(_ entry: ScheduleTimeline.Entry) -> some View {
        Text(entry.phase.name).fontWeight(entry.id == active ? .semibold : .regular)
        Text(entry.timeText).monospacedDigit().foregroundStyle(.secondary)
    }
}

private struct LegendItemMotion: ViewModifier {
    private struct Measurement: Equatable {
        let frame: CGRect
        let gridWidth: CGFloat?
        let order: [ScheduleTimeline.Entry.ID]

        var point: CGPoint { CGPoint(x: frame.minX, y: frame.midY) }
    }

    private struct Flight {
        let travel: LegendTravel
        let start: Date
        let duration: Double

        func point(at date: Date) -> CGPoint {
            let fraction = min(max(date.timeIntervalSince(start) / duration, 0), 1)
            let eased = fraction * fraction * (3 - 2 * fraction)
            return travel.point(at: eased)
        }
    }

    let order: [ScheduleTimeline.Entry.ID]
    let space: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var measurement: Measurement?
    @State private var flight: Flight?

    func body(content: Content) -> some View {
        let order = order
        let space = space
        TimelineView(.animation(paused: flight == nil || reduceMotion)) { context in
            let pending = measurement?.order != order
            let point = reduceMotion ? nil : flight?.point(at: context.date) ?? (pending ? measurement?.point : nil)
            let measuredWidth = measurement?.gridWidth
            content.visualEffect { view, geometry in
                let frame = geometry.frame(in: .named(space))
                let origin = CGPoint(x: frame.minX, y: frame.midY)
                let position = geometry.bounds(of: .named(space))?.width == measuredWidth ? point ?? origin : origin
                return view.offset(x: position.x - origin.x, y: position.y - origin.y)
            }
        }
        .zIndex(flight == nil ? 0 : 1)
        .onGeometryChange(for: Measurement.self) { geometry in
            Measurement(frame: geometry.frame(in: .named(space)), gridWidth: geometry.bounds(of: .named(space))?.width, order: order)
        } action: { next in
            update(to: next)
        }
        .task(id: flight?.start) {
            guard let flight else { return }
            do { try await Task.sleep(for: .seconds(flight.duration)) } catch { return }
            if self.flight?.start == flight.start { self.flight = nil }
        }
    }

    private func update(to next: Measurement) {
        let previous = measurement
        measurement = next
        guard !reduceMotion, let previous, let gridWidth = next.gridWidth, previous.gridWidth == gridWidth else {
            flight = nil
            return
        }
        guard previous.point != next.point else { return }
        guard previous.order != next.order else {
            flight = nil
            return
        }

        let now = Date.now
        let start = flight?.point(at: now) ?? previous.point
        let travel = LegendTravel(start: start, end: next.point,
                                  gridWidth: gridWidth, itemWidth: max(previous.frame.width, next.frame.width))
        flight = Flight(travel: travel, start: now, duration: SettingsMotion.isKeyboardEvent ? 0.16 : 0.25)
    }
}

struct LegendTravel {
    let start: CGPoint
    let end: CGPoint
    let gridWidth: CGFloat
    let itemWidth: CGFloat

    func point(at fraction: CGFloat) -> CGPoint {
        if abs(end.y - start.y) < 0.5 {
            return CGPoint(x: start.x + (end.x - start.x) * fraction, y: start.y + (end.y - start.y) * fraction)
        }

        let movingDown = end.y > start.y
        let exit = movingDown ? gridWidth : -itemWidth
        let entrance = movingDown ? -itemWidth : gridWidth
        let exitDistance = abs(exit - start.x)
        let entranceDistance = abs(end.x - entrance)
        let distance = (exitDistance + entranceDistance) * fraction
        let direction: CGFloat = movingDown ? 1 : -1
        // Wrap only when the whole item is beyond the clipping edge.
        if distance < exitDistance { return CGPoint(x: start.x + direction * distance, y: start.y) }
        return CGPoint(x: entrance + direction * (distance - exitDistance), y: end.y)
    }
}
