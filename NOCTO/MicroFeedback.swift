import SwiftUI

struct MicroFeedback: ViewModifier {
    @GestureState private var isPressed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isScrollInteractionActive) private var isScrollInteractionActive

    func body(content: Content) -> some View {
        let shouldApplyPressFeedback = !reduceMotion && isPressed && !isScrollInteractionActive

        content
            .scaleEffect(shouldApplyPressFeedback ? 0.985 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: shouldApplyPressFeedback)
            .simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .updating($isPressed) { _, state, _ in
                        guard !reduceMotion, !isScrollInteractionActive else { return }
                        state = true
                    }
            )
    }
}

extension View {
    func microFeedback() -> some View {
        modifier(MicroFeedback())
    }

    func scrollInteractionActive(_ isActive: Bool) -> some View {
        environment(\.isScrollInteractionActive, isActive)
    }
}

private struct ScrollInteractionActiveKey: EnvironmentKey {
    static let defaultValue = false
}

private extension EnvironmentValues {
    var isScrollInteractionActive: Bool {
        get { self[ScrollInteractionActiveKey.self] }
        set { self[ScrollInteractionActiveKey.self] = newValue }
    }
}

struct CardPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isScrollInteractionActive) private var isScrolling

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed && !isScrolling && !reduceMotion
        configuration.label
            .scaleEffect(pressed ? 0.985 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.1), value: pressed)
    }
}
