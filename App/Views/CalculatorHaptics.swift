import UIKit

@MainActor enum CalculatorHaptics {
    private static let generator = UIImpactFeedbackGenerator(style: .soft)
    static func pickUp() {
        generator.impactOccurred(intensity: 0.65)
        generator.prepare()
    }
    static func putDown() {
        generator.impactOccurred(intensity: 0.45)
        generator.prepare()
    }
    static func keyPress() {
        generator.impactOccurred(intensity: 0.35)
        generator.prepare()
    }
}
