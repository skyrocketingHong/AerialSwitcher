import AppKit
import SwiftUI

extension EnvironmentValues {
    @Entry var settingsFormScrollY: CGFloat = 0
}

enum SettingsMotion {
    static let formSpace = "settingsForm"

    @MainActor static var isKeyboardEvent: Bool {
        let type = NSApp?.currentEvent?.type
        return type == .keyDown || type == .keyUp
    }

    @MainActor static func transition(_ duration: Double, reduceMotion: Bool,
                                      x: CGFloat = 0, y: CGFloat = 0) -> AnyTransition {
        if reduceMotion { return .opacity.animation(.easeInOut(duration: 0.15)) }

        let duration = isKeyboardEvent ? min(duration, 0.16) : duration
        let enter = transitionPose(x: x, y: y, fadeStart: 0.5)
        let exit = transitionPose(x: x, y: y, fadeStart: 0.7)
        return .asymmetric(insertion: enter, removal: exit).animation(.linear(duration: duration))
    }

    private static func transitionPose(x: CGFloat, y: CGFloat, fadeStart: Double) -> AnyTransition {
        .modifier(active: TransitionPose(progress: 0, x: x, y: y, fadeStart: fadeStart),
                  identity: TransitionPose(progress: 1, x: x, y: y, fadeStart: fadeStart))
    }
}

nonisolated private struct TransitionPose: ViewModifier, Animatable {
    var progress: Double
    let x: CGFloat
    let y: CGFloat
    let fadeStart: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let t = min(max(progress, 0), 1)
        let travel = 1 - t * t * (3 - 2 * t)
        let opacity = max(0, (t - fadeStart) / (1 - fadeStart))
        let x = x * travel
        let y = y * travel
        content.visualEffect { effect, _ in effect.offset(x: x, y: y) }
            .opacity(opacity)
    }
}

extension View {
    func reflow<Key: Equatable & Sendable>(_ key: Key,
                                         duration: @escaping (Key, Key) -> Double) -> some View {
        modifier(FormReflow(key: key, duration: duration))
    }
}

private struct FormReflow<Key: Equatable & Sendable>: ViewModifier {
    private struct Measurement: Equatable {
        let key: Key
        let y: CGFloat
        let viewport: CGSize?
        let scrollY: CGFloat
    }

    let key: Key
    let duration: (Key, Key) -> Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.settingsFormScrollY) private var scrollY
    @State private var layout: Measurement?
    @State private var visualY: CGFloat = 0

    func body(content: Content) -> some View {
        let key = key
        let space = SettingsMotion.formSpace
        let scrollY = scrollY
        let pending = reduceMotion || layout?.key == key || layout?.scrollY != scrollY ? nil : layout
        content
            .transaction({ $0.animation = nil }) { row in
                row.visualEffect { effect, geometry in
                    let viewport = geometry.bounds(of: .named(space))?.size
                    let y = geometry.frame(in: .named(space)).minY
                    let previousY = viewport != nil && pending?.viewport == viewport ? pending?.y ?? y : y
                    return effect.offset(y: previousY - y)
                }
            }
            .modifier(RowTranslation(visualY: visualY, layoutY: layout?.y ?? visualY, enabled: !reduceMotion).ignoredByLayout())
            .onGeometryChange(for: Measurement.self) { geometry in
                Measurement(key: key, y: geometry.frame(in: .named(space)).minY,
                            viewport: geometry.bounds(of: .named(space))?.size, scrollY: scrollY)
            } action: { next in
                update(to: next)
            }
            .onChange(of: reduceMotion) { if reduceMotion, let layout { visualY = layout.y } }
    }

    private func update(to next: Measurement) {
        let previous = layout
        guard !reduceMotion, let previous, previous.key != next.key, next.viewport != nil,
              previous.viewport == next.viewport, previous.scrollY == next.scrollY,
              previous.y != next.y else {
            // Geometry-only changes follow the native form immediately.
            withTransaction(Transaction(animation: nil)) {
                layout = next
                visualY = next.y
            }
            return
        }

        let seconds = duration(previous.key, next.key)
        withAnimation(.easeInOut(duration: SettingsMotion.isKeyboardEvent ? min(seconds, 0.16) : seconds)) {
            layout = next
            visualY = next.y
        }
    }
}

private struct RowTranslation: GeometryEffect {
    var visualY: CGFloat
    let layoutY: CGFloat
    let enabled: Bool

    var animatableData: CGFloat {
        get { visualY }
        set { visualY = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 0, y: enabled ? visualY - layoutY : 0))
    }
}
