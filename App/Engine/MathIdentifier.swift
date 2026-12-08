import Foundation

enum MathIdentifier {
    static let letters = "A-Za-zΑ-Ωα-ωϑϕϖµ"
    static let pattern = "[\(letters)][\(letters)0-9]*(?:_[\(letters)0-9]+)?"
    static let greek: [String: String] = ["α":"alpha", "β":"beta", "γ":"gamma", "δ":"delta", "ε":"epsilon", "ζ":"zeta", "η":"eta", "θ":"theta", "ι":"iota", "κ":"kappa", "λ":"lambda", "μ":"mu", "µ":"mu", "ν":"nu", "ξ":"xi", "ο":"omicron", "π":"pi", "ρ":"rho", "σ":"sigma", "ς":"varsigma", "τ":"tau", "υ":"upsilon", "φ":"phi", "χ":"chi", "ψ":"psi", "ω":"omega", "Γ":"Gamma", "Δ":"Delta", "Θ":"Theta", "Λ":"Lambda", "Ξ":"Xi", "Π":"Pi", "Σ":"Sigma", "Υ":"Upsilon", "Φ":"Phi", "Ψ":"Psi", "Ω":"Omega", "ϑ":"vartheta", "ϕ":"varphi", "ϖ":"varpi"]
    static func normalized(_ text: String) -> String {
        var result = text
        let regex = try! NSRegularExpression(pattern: "([\(letters)][\(letters)0-9]*)([₀₁₂₃₄₅₆₇₈₉]+)")
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            let base = (text as NSString).substring(with: match.range(at: 1))
            let digits = (text as NSString).substring(with: match.range(at: 2)).map { char in String(Array("₀₁₂₃₄₅₆₇₈₉").firstIndex(of: char)!) }.joined()
            if let range = Range(match.range, in: result) { result.replaceSubrange(range, with: base + "_" + digits) }
        }
        return result
    }
    static func valid(_ name: String) -> Bool {
        name.count <= 24 && name.range(of: "^" + pattern + "$", options: .regularExpression) != nil && !name.contains("cwGreek")
    }
    static func latex(_ name: String) -> String {
        if name == "pi" || name == "π" { return "\\pi" }
        let parts = normalized(name).split(separator: "_", maxSplits: 1).map(String.init)
        func render(_ value: String) -> String {
            value.map { char in
                if let command = greek[String(char)] { return "\\" + command + " " }
                return String(char)
            }.joined()
        }
        let base = render(parts.first ?? name)
        return parts.count == 2 ? "{" + base + "}_{" + render(parts[1]) + "}" : base
    }
}
