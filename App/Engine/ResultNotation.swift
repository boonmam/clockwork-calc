import Foundation

enum ResultNotation: String, Codable, CaseIterable {
    case exact, decimal, scientific, engineering, symbolicEngineering
    var title: String {
        switch self {
        case .exact: return "Exact"
        case .decimal: return "Decimal"
        case .scientific: return "Scientific"
        case .engineering: return "Engineering"
        case .symbolicEngineering: return "Engineering (SI symbols)"
        }
    }
}

/// Full results use decimal shifting without additional rounding. Compact
/// variable labels round separately; canonical values remain available for reuse.
enum EngineeringNotation {
    private static let prefixes: [Int: String] = [
        -30: "q", -27: "r", -24: "y", -21: "z", -18: "a", -15: "f",
        -12: "p", -9: "n", -6: "µ", -3: "m", 3: "k", 6: "M", 9: "G",
        12: "T", 15: "P", 18: "E", 21: "Z", 24: "Y", 27: "R", 30: "Q"
    ]
    /// Short labels only. Never substitute this text for a saved calculation value.
    static func compactValue(_ source: String, notation: ResultNotation) -> String {
        guard notation != .exact else { return source }
        let regex = try! NSRegularExpression(pattern: #"(?<![\p{L}\p{N}_.])(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?"#)
        let original = source as NSString
        var rounded = source
        for match in regex.matches(in: source, range: NSRange(location: 0, length: original.length)).reversed() {
            guard let value = Double(original.substring(with: match.range)), value.isFinite,
                  let range = Range(match.range, in: rounded) else { continue }
            rounded.replaceSubrange(range, with: String(format: "%.4g", locale: Locale(identifier: "en_US_POSIX"), value))
        }
        guard notation != .decimal else { return rounded }
        return format(rounded, symbolic: notation == .symbolicEngineering, latex: false, scientific: notation == .scientific)
    }
    static func number(_ source: String, symbolic: Bool, latex: Bool, scientific: Bool = false) -> String {
        let parts = source.lowercased().split(separator: "e", omittingEmptySubsequences: false)
        guard parts.count <= 2, let explicit = parts.count == 2 ? Int(parts[1]) : 0,
              (-99_999...99_999).contains(explicit) else { return source }
        let mantissa = String(parts[0])
        let components = mantissa.split(separator: ".", omittingEmptySubsequences: false)
        guard components.count <= 2 else { return source }
        let digits = components.joined()
        guard !digits.isEmpty, digits.allSatisfy({ $0.isASCII && $0.isNumber }) else { return source }
        let leading = digits.prefix(while: { $0 == "0" }).count
        guard leading < digits.count else { return "0" }
        let order = explicit + components[0].count - leading - 1
        let exponent = scientific ? order : (order >= 0 ? order / 3 * 3 : (order - 2) / 3 * 3)
        let integerDigits = order - exponent + 1
        var significant = String(digits.dropFirst(leading))
        while significant.count < integerDigits { significant.append("0") }
        let split = significant.index(significant.startIndex, offsetBy: integerDigits)
        let whole = String(significant[..<split])
        var fraction = String(significant[split...])
        while fraction.last == "0" { fraction.removeLast() }
        let coefficient = whole + (fraction.isEmpty ? "" : "." + fraction)
        guard exponent != 0 else { return coefficient }
        if symbolic, let symbol = prefixes[exponent] {
            let texSymbol = symbol == "µ" ? "\\mu" : symbol
            return latex ? "{\(coefficient)\\,\\mathrm{\(texSymbol)}}" : "\(coefficient) \(symbol)"
        }
        return latex ? "{\(coefficient)\\times 10^{\(exponent)}}" : "\(coefficient) × 10^\(exponent)"
    }

    static func format(_ source: String, symbolic: Bool, latex: Bool, scientific: Bool = false) -> String {
        // Protect TeX command arguments containing names/units and identifier digits.
        let protected = latex ? #"\\(?:operatorname|mathrm|text|begin|end)\{[^{}]*\}|_(?:\{[^{}]*\}|[A-Za-z0-9])|"# : ""
        let number = #"(?<![A-Za-z_0-9.])(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?"#
        let scientificToken = latex ? #"(?:\s*\\(?:times|cdot)\s*10\^\{([+-]?[0-9]+)\})?"# : ""
        let regex = try! NSRegularExpression(pattern: protected + number + scientificToken)
        let original = source as NSString
        var result = source
        for match in regex.matches(in: source, range: NSRange(location: 0, length: original.length)).reversed() {
            let token = original.substring(with: match.range)
            guard !token.hasPrefix("\\"), !token.hasPrefix("_") else { continue }
            var numeric = token
            if latex, match.numberOfRanges > 1, match.range(at: 1).location != NSNotFound,
               let slash = token.firstIndex(of: "\\") {
                numeric = token[..<slash].trimmingCharacters(in: .whitespaces) + "e" + original.substring(with: match.range(at: 1))
            }
            var replacement = self.number(numeric, symbolic: symbolic, latex: latex, scientific: scientific)
            let standalone = source == token || source == "-" + token || source == "+" + token
            if !latex, !standalone, replacement.contains(" ") { replacement = "(" + replacement + ")" }
            if let range = Range(match.range, in: result) { result.replaceSubrange(range, with: replacement) }
        }
        return result
    }

    static func apply(_ result: Calculation, notation: ResultNotation) -> Calculation {
        var result = result
        result.notation = notation
        guard notation == .scientific || notation == .engineering || notation == .symbolicEngineering else { return result }
        let symbolic = notation == .symbolicEngineering
        result.displayText = format(result.text, symbolic: symbolic, latex: false, scientific: notation == .scientific)
        result.latex = format(result.latex, symbolic: symbolic, latex: true, scientific: notation == .scientific)
        return result
    }
}
