import Foundation

enum NetworkComponent: String, CaseIterable, Identifiable {
    case resistor = "Resistor", inductor = "Inductor", capacitor = "Capacitor"
    var id: Self { self }
    var symbol: String { switch self { case .resistor: "R"; case .inductor: "L"; case .capacitor: "C" } }
    var quantity: String { switch self { case .resistor: "resistance"; case .inductor: "inductance"; case .capacitor: "capacitance" } }
    var unit: String { switch self { case .resistor: "Ω"; case .inductor: "H"; case .capacitor: "F" } }
    var defaultScale: Double { self == .resistor ? 1 : self == .inductor ? 1e-3 : 1e-6 }
    var prefixes: [(String, Double)] {
        switch self {
        case .resistor: [("mΩ", 1e-3), ("Ω", 1), ("kΩ", 1e3), ("MΩ", 1e6)]
        case .inductor: [("nH", 1e-9), ("µH", 1e-6), ("mH", 1e-3), ("H", 1)]
        case .capacitor: [("pF", 1e-12), ("nF", 1e-9), ("µF", 1e-6), ("mF", 1e-3), ("F", 1)]
        }
    }
}
enum NetworkConnection: String, CaseIterable, Identifiable {
    case series = "Series", parallel = "Parallel"
    var id: Self { self }
}

enum ComponentNetwork {
    static func usesSum(_ kind: NetworkComponent, _ connection: NetworkConnection) -> Bool {
        (kind == .capacitor) == (connection == .parallel)
    }
    static func equivalent(_ values: [Double], kind: NetworkComponent, connection: NetworkConnection) throws -> Double {
        guard !values.isEmpty, values.allSatisfy({ $0.isFinite && $0 >= 0 }) else {
            throw CalculationError(message: "Enter a finite, nonnegative value for every component.")
        }
        let result: Double
        if usesSum(kind, connection) {
            let largest = values.max()!
            result = largest == 0 ? 0 : largest * values.reduce(0) { $0 + $1 / largest }
        } else {
            let smallest = values.min()!
            result = smallest == 0 ? 0 : smallest / values.reduce(0) { $0 + smallest / $1 }
        }
        guard result.isFinite, result > 0 || values.contains(0) else {
            throw CalculationError(message: "The equivalent value is outside the supported numeric range.")
        }
        return result
    }
    static func formatted(_ value: Double, kind: NetworkComponent) -> String {
        let scales: [(String, Double)] = [("p", 1e-12), ("n", 1e-9), ("µ", 1e-6), ("m", 1e-3), ("", 1), ("k", 1e3), ("M", 1e6), ("G", 1e9)]
        let prefix = value == 0 ? ("", 1.0) : scales.last(where: { value >= $0.1 }) ?? scales[0]
        return String(format: "%.6g", locale: Locale(identifier: "en_US_POSIX"), value / prefix.1) + " " + prefix.0 + kind.unit
    }
}
