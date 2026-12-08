import SwiftUI
extension Color {
    static let calculatorAccent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(red: 0.49, green: 0.90, blue: 0.81, alpha: 1) : UIColor(red: 0.02, green: 0.45, blue: 0.39, alpha: 1)
    })
    static let calculatorAccentText = Color(uiColor: UIColor { traits in traits.userInterfaceStyle == .dark ? .black : .white })
}


/// Shared visual proportions for the app family, anchored in the calculator.
enum CalculatorDesign {
    static let panelRadius: CGFloat = 20
    static let controlRadius: CGFloat = 12
    static let inset: CGFloat = 16
}

struct CalculatorPanel: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: CalculatorDesign.panelRadius, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: CalculatorDesign.panelRadius, style: .continuous).strokeBorder(Color.primary.opacity(0.055), lineWidth: 0.5))
    }
}

struct CalculatorKeyStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.65 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Short, interruptible panel transitions; text entry and plots remain immediate.
private struct CalculatorStateAnimation<Value: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let value: Value
    func body(content: Content) -> some View {
        content.animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: value)
    }
}

extension View {
    func calculatorAnimate<Value: Equatable>(value: Value) -> some View {
        modifier(CalculatorStateAnimation(value: value))
    }
}


/// The same pickup, shadow, and handle treatment for every movable pane.
struct CalculatorPanePickup: ViewModifier {
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content.background {
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(uiColor: .systemBackground))
                .opacity(active ? 1 : 0)
                .shadow(color: .black.opacity(active ? 0.20 : 0), radius: 12, y: 5)
        }
        .scaleEffect(active && !reduceMotion ? 1.015 : 1)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: active)
    }
}
struct CalculatorPaneHandle: View {
    let active: Bool
    var body: some View {
        Capsule().fill(active ? Color.calculatorAccent : Color.secondary.opacity(0.45))
            .frame(width: active ? 44 : 36, height: 4)
            .frame(maxWidth: .infinity, minHeight: 28)
            .contentShape(Rectangle())
    }
}


private struct ModeTransitionKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var calculatorModeTransitioning: Bool {
        get { self[ModeTransitionKey.self] }
        set { self[ModeTransitionKey.self] = newValue }
    }
}
