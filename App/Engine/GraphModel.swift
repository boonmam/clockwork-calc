import Foundation

struct GraphEquation: Codable, Identifiable, Equatable {
    var id = UUID()
    var expression = "sin(x)"
    var visible = true
    var independentVariable: String? = nil
    var dependentVariable: String? = nil
    var definitionName: String? {
        let pieces = expression.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        guard pieces.count == 2 else { return nil }
        let name = MathIdentifier.normalized(pieces[0].trimmingCharacters(in: .whitespacesAndNewlines))
        guard name != MathIdentifier.normalized(dependentVariable ?? "y"), MathIdentifier.valid(name),
              !GraphConstant.reserved.contains(name) else { return nil }
        return name
    }
}
enum GraphAxisScale: String, Codable, CaseIterable {
    case linear = "Linear", log = "Log", octave = "Octave"
    func transform(_ value: Double) -> Double { self == .linear ? value : self == .log ? log10(value) : log2(value) }
    func inverse(_ value: Double) -> Double { self == .linear ? value : pow(self == .log ? 10 : 2, value) }
}
struct GraphWindow: Codable, Equatable {
    static let maximumSpan = 1e12
    static let maximumCenter = 1e12
    var xLocked: Bool? = nil
    var yLocked: Bool? = nil
    var xScale: GraphAxisScale? = nil
    var yScale: GraphAxisScale? = nil
    var engineeringLabels: Bool? = nil
    var independentVariable: String? = nil
    var dependentVariable: String? = nil
    var markers: [Double]? = nil
    var horizontalScale: GraphAxisScale { xScale ?? .linear }
    var verticalScale: GraphAxisScale { yScale ?? .linear }
    var inputName: String { independentVariable ?? "x" }
    var outputName: String { dependentVariable ?? "y" }
    var centerX = 0.0
    var centerY = 0.0
    var spanX = 20.0
    var spanY = 20.0
    var xMin: Double { centerX - spanX/2 }
    var yMin: Double { centerY - spanY/2 }
    var xMax: Double { centerX + spanX/2 }
    var yMax: Double { centerY + spanY/2 }
    var isValid: Bool {
        centerX.isFinite && centerY.isFinite && abs(centerX) <= Self.maximumCenter && abs(centerY) <= Self.maximumCenter &&
        (1e-6...Self.maximumSpan).contains(spanX) && (1e-6...Self.maximumSpan).contains(spanY) && xMin < xMax && yMin < yMax &&
        (horizontalScale == .linear || xMin > 0) && (verticalScale == .linear || yMin > 0)
    }
    func xFraction(_ value: Double) -> Double { fraction(value, lower: xMin, upper: xMax, scale: horizontalScale) }
    func yFraction(_ value: Double) -> Double { fraction(value, lower: yMin, upper: yMax, scale: verticalScale) }
    private func fraction(_ value: Double, lower: Double, upper: Double, scale: GraphAxisScale) -> Double {
        (scale.transform(value)-scale.transform(lower))/(scale.transform(upper)-scale.transform(lower))
    }
    func xValue(_ fraction: Double) -> Double {
        horizontalScale.inverse(horizontalScale.transform(xMin)+fraction*(horizontalScale.transform(xMax)-horizontalScale.transform(xMin)))
    }
    func axisLabel(_ value: Double) -> String {
        guard engineeringLabels == true, value != 0, value.isFinite else { return String(format: "%.6g", value) }
        let exponent = min(24, max(-24, Int(floor(log10(abs(value))/3))*3))
        let symbols = [-24:"y", -21:"z", -18:"a", -15:"f", -12:"p", -9:"n", -6:"µ", -3:"m", 0:"", 3:"k", 6:"M", 9:"G", 12:"T", 15:"P", 18:"E", 21:"Z", 24:"Y"]
        return String(format: "%.6g", value/pow(10, Double(exponent))) + (symbols[exponent] ?? "")
    }
    func ticks(horizontal: Bool, sparse: Bool = false) -> [Double] {
        let lower = horizontal ? xMin : yMin, upper = horizontal ? xMax : yMax
        let scale = horizontal ? horizontalScale : verticalScale
        let lo = scale.transform(lower), hi = scale.transform(upper)
        let step = scale == .linear ? GraphSampler.step(for: (hi-lo)*(sparse ? 2 : 1)) : max(1, ceil((hi-lo)/(sparse ? 5 : 10)))
        return (0..<16).map { scale.inverse(ceil(lo/step)*step+Double($0)*step) }.filter { $0.isFinite && $0 >= lower && $0 <= upper }
    }
    func normalized(_ equations: [GraphEquation]) -> [GraphEquation] { renamed(equations, input: "x", output: "y", normalized: true) }
    func renamed(_ equations: [GraphEquation], input: String, output: String, normalized: Bool = false) -> [GraphEquation] {
        equations.map { equation in
            var row = equation
            row.expression = MathIdentifier.normalized(row.expression)
            let regex = try! NSRegularExpression(pattern: #"(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)(?:[eE][+-]?[0-9]+)?[fpnuµμmkMGT]?|"# + MathIdentifier.pattern)
            let source = row.expression as NSString
            for match in regex.matches(in: row.expression, range: NSRange(location: 0, length: source.length)).reversed() {
                let word = source.substring(with: match.range)
                let sourceInput = MathIdentifier.normalized(equation.independentVariable ?? inputName)
                var replacement = word == sourceInput ? input : word == MathIdentifier.normalized(equation.dependentVariable ?? outputName) ? output : word
                // A selected axis symbol takes precedence over an SI suffix in scalar expressions.
                // Numeric definition lists still retain engineering prefixes (C = [1u, 10u]).
                if sourceInput.count == 1, word.hasSuffix(sourceInput), Double(word.dropLast()) != nil,
                   !equation.expression.contains("[") {
                    replacement = String(word.dropLast()) + "*" + input
                }
                if let range = Range(match.range, in: row.expression) { row.expression.replaceSubrange(range, with: replacement) }
            }
            row.independentVariable = normalized ? nil : input
            row.dependentVariable = normalized ? nil : output
            return row
        }
    }
    mutating func pan(x: Double, y: Double, allowLocked: Bool = false) {
        var candidate = self
        func shifted(_ lo: Double, _ hi: Double, _ amount: Double, _ scale: GraphAxisScale) -> (Double, Double) {
            let shift = (scale.transform(hi)-scale.transform(lo))*amount
            return (scale.inverse(scale.transform(lo)+shift), scale.inverse(scale.transform(hi)+shift))
        }
        let a = shifted(xMin,xMax,x,horizontalScale), b = shifted(yMin,yMax,y,verticalScale)
        if allowLocked || xLocked != true { candidate.centerX = a.0+(a.1-a.0)/2; candidate.spanX = a.1-a.0 }
        if allowLocked || yLocked != true { candidate.centerY = b.0+(b.1-b.0)/2; candidate.spanY = b.1-b.0 }
        if candidate.isValid { self = candidate }
    }
    static func axisNumber(_ source: String) throws -> Double {
        let text = source.trimmingCharacters(in: .whitespacesAndNewlines)
        let scales: [Character: Double] = ["f": 1e-15, "p": 1e-12, "n": 1e-9, "u": 1e-6, "µ": 1e-6, "μ": 1e-6, "m": 1e-3, "k": 1e3, "M": 1e6, "G": 1e9, "T": 1e12]
        let value: Double?
        if let suffix = text.last, let scale = scales[suffix] {
            value = Double(text.dropLast().trimmingCharacters(in: .whitespaces)).map { $0 * scale }
        } else { value = Double(text) }
        guard let value, value.isFinite else { throw CalculationError(message: "Enter a finite number, such as 1000M, 100G, or 1e11. Suffixes are case-sensitive.") }
        return value
    }
    static func bounds(xMin: Double, xMax: Double, yMin: Double, yMax: Double) throws -> GraphWindow {
        let value = GraphWindow(centerX: xMin + (xMax-xMin)/2, centerY: yMin + (yMax-yMin)/2, spanX: xMax-xMin, spanY: yMax-yMin)
        guard [xMin,xMax,yMin,yMax].allSatisfy(\.isFinite), value.isValid else {
            throw CalculationError(message: "Each minimum must be below its maximum. Use axis spans from 1u to 1T and centers within ±1T.")
        }
        return value
    }
    mutating func zoom(_ factor: Double, allowLocked: Bool = false) {
        guard factor.isFinite, factor > 0 else { return }
        var candidate = self
        func zoomed(_ lo: Double, _ hi: Double, _ center: Double, _ scale: GraphAxisScale) -> (Double, Double) {
            if scale == .linear { return (center, min(Self.maximumSpan, max(max(1e-6, center.ulp*4), (hi-lo)*factor))) }
            let middle = (scale.transform(lo)+scale.transform(hi))/2
            let half = (scale.transform(hi)-scale.transform(lo))*factor/2
            let a = scale.inverse(middle-half), b = scale.inverse(middle+half)
            return (a+(b-a)/2,b-a)
        }
        let a = zoomed(xMin,xMax,centerX,horizontalScale), b = zoomed(yMin,yMax,centerY,verticalScale)
        if allowLocked || xLocked != true { candidate.centerX = a.0; candidate.spanX = a.1 }
        if allowLocked || yLocked != true { candidate.centerY = b.0; candidate.spanY = b.1 }
        if candidate.isValid { self = candidate }
    }
}
/// Gesture exploration keeps a bookmark of the locked view for Reset.
struct GraphNavigation {
    var home: GraphWindow?
    mutating func pan(_ window: inout GraphWindow, x: Double, y: Double) {
        var candidate = window
        candidate.pan(x: x, y: y, allowLocked: true)
        apply(candidate, to: &window)
    }
    mutating func zoom(_ window: inout GraphWindow, factor: Double) {
        var candidate = window
        candidate.zoom(factor, allowLocked: true)
        apply(candidate, to: &window)
    }
    private mutating func apply(_ candidate: GraphWindow, to window: inout GraphWindow) {
        guard candidate != window else { return }
        if (window.xLocked == true || window.yLocked == true), home == nil { home = window }
        window = candidate
    }
    mutating func reset(_ window: inout GraphWindow) {
        if let home { window = home; self.home = nil }
    }
}
struct GraphPoint { let x: Double; let y: Double }
struct GraphCurve {
    let id: UUID
    var segments: [[GraphPoint]] = []
    var error: String?
    var variant = 0
    var seriesLabel: String?
    var evaluate: ((Double) -> Double?)?
}
struct GraphCompiledCurve {
    let id: UUID
    let variant: Int
    let label: String?
    let evaluate: (Double) -> Double?
}
struct GraphWorkspace {
    var curves: [GraphCompiledCurve] = []
    var errors: [UUID: String] = [:]
}
enum GraphSampler {
    static func sample(_ equation: GraphEquation, window: GraphWindow, count: Int = 700, constants: [String: Double] = [:]) -> GraphCurve {
        var curve = GraphCurve(id: equation.id)
        guard equation.visible else { return curve }
        do {
            let evaluate = try NativeMath().graphFunction(window.normalized([equation])[0].expression, constants: constants)
            var segment: [GraphPoint] = []
            var previous: GraphPoint?
            let samples = min(1400, max(100, count))
            for index in 0...samples {
                if Task.isCancelled { return curve }
                let x = window.xValue(Double(index) / Double(samples))
                guard let y = evaluate(x), window.yFraction(y).isFinite, abs(window.yFraction(y)-0.5) <= 2 else {
                    if segment.count > 1 { curve.segments.append(segment) }
                    segment = []; previous = nil; continue
                }
                let point = GraphPoint(x: x, y: y)
                var continuous = true
                if let previous {
                    if let middle = evaluate(window.xValue((window.xFraction(x)+window.xFraction(previous.x))/2)) {
                        continuous = window.yFraction(middle).isFinite && abs(window.yFraction(y)-window.yFraction(previous.y)) < 0.4 && abs(window.yFraction(middle)-(window.yFraction(y)+window.yFraction(previous.y))/2) < 0.05
                    } else { continuous = false }
                }
                if !continuous {
                    if segment.count > 1 { curve.segments.append(segment) }
                    segment = []
                }
                segment.append(point); previous = point
            }
            if segment.count > 1 { curve.segments.append(segment) }
            if curve.segments.isEmpty { curve.error = "No visible real-valued curve in this window." }
        } catch { curve.error = error.localizedDescription }
        return curve
    }
    static func sampleAll(_ equations: [GraphEquation], window: GraphWindow, constants: [String: Double]) -> [GraphCurve] {
        let workspace = NativeMath().graphWorkspace(window.normalized(equations), constants: constants)
        var curves = workspace.errors.map { GraphCurve(id: $0.key, error: $0.value) }
        for function in workspace.curves {
            if Task.isCancelled { break }
            var curve = GraphCurve(id: function.id, variant: function.variant, seriesLabel: function.label, evaluate: function.evaluate)
            var segment: [GraphPoint] = []
            var previous: GraphPoint?
            for index in 0...700 {
                if Task.isCancelled { break }
                let x = window.xValue(Double(index)/700)
                guard let y = function.evaluate(x), window.yFraction(y).isFinite, abs(window.yFraction(y)-0.5) <= 2 else {
                    if segment.count > 1 { curve.segments.append(segment) }
                    segment = []; previous = nil; continue
                }
                if let old = previous {
                    let midpoint = function.evaluate(window.xValue((window.xFraction(old.x)+window.xFraction(x))/2))
                    if midpoint == nil || abs(window.yFraction(y)-window.yFraction(old.y)) >= 0.4 || !window.yFraction(midpoint!).isFinite || abs(window.yFraction(midpoint!)-(window.yFraction(old.y)+window.yFraction(y))/2) >= 0.05 {
                        if segment.count > 1 { curve.segments.append(segment) }
                        segment = []
                    }
                }
                let point = GraphPoint(x: x, y: y)
                segment.append(point); previous = point
            }
            if segment.count > 1 { curve.segments.append(segment) }
            if curve.segments.isEmpty { curve.error = "No visible real-valued curve in this window." }
            curves.append(curve)
        }
        return curves
    }
    static func step(for span: Double) -> Double {
        let raw = span/8
        let power = pow(10, floor(log10(raw)))
        let base = raw/power
        return (base <= 1 ? 1 : base <= 2 ? 2 : base <= 5 ? 5 : 10) * power
    }
}


struct GraphConstant: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = "a"
    var value = 1.0
    var minimum = -10.0
    var maximum = 10.0
    var step = 0.1
    static func addingMissing(for equations: [GraphEquation], to existing: [GraphConstant], saved: [String: Double] = [:]) -> [GraphConstant] {
        let declared = Set(equations.compactMap(\.definitionName))
        var result = existing.filter { !declared.contains($0.name) }
        let names = NativeMath().graphFreeConstants(equations)
        for name in names where saved[name] == nil && !result.contains(where: { $0.name == name }) && result.count < 8 {
            let constant = GraphConstant(name: name)
            if (try? constant.validate()) != nil { result.append(constant) }
        }
        return result
    }
    static let reserved = ["x", "y", "pi", "π", "e", "i", "sin", "cos", "tan", "asin", "acos", "atan", "sqrt", "abs", "ln", "log", "exp", "floor", "ceil"]
    func validate() throws {
        guard MathIdentifier.valid(name),
              !Self.reserved.contains(name) else { throw CalculationError(message: "Use names such as a, α, C_1, or gain. Names x, y, pi, e and function names are reserved.") }
        guard [value,minimum,maximum,step].allSatisfy(\.isFinite), minimum < maximum,
              (maximum-minimum).isFinite, step > 0, step <= maximum-minimum, (maximum-minimum)/step <= 1_000_000,
              (minimum...maximum).contains(value) else { throw CalculationError(message: "Use a valid minimum, maximum, and positive step. The value must be inside the range; use no more than one million steps.") }
    }
}

/// Preserve the input; general equalities are graphed as a residual, not silently
/// treated as assignments or reduced to a single arbitrary solution branch.
enum GraphTransfer {
    static func equations(_ source: String, input: String = "x", output: String = "y") throws -> [GraphEquation] {
        let input = MathIdentifier.normalized(input.trimmingCharacters(in: .whitespacesAndNewlines))
        let output = MathIdentifier.normalized(output.trimmingCharacters(in: .whitespacesAndNewlines))
        guard input != output, [input, output].allSatisfy({ MathIdentifier.valid($0) && !GraphConstant.reserved.filter { !["x", "y"].contains($0) }.contains($0) }) else {
            throw CalculationError(message: "Choose two different axis names, such as x and y or t and V.")
        }
        let rows = MathIdentifier.normalized(source).components(separatedBy: CharacterSet(charactersIn: ";\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard (1...12).contains(rows.count) else { throw CalculationError(message: "Send one to twelve expressions or equations.") }
        return try rows.map { row in
            let sides = row.components(separatedBy: "=").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard sides.count <= 2, sides.allSatisfy({ !$0.isEmpty }) else { throw CalculationError(message: "Each equation needs a left and right side.") }
            let expression: String
            if sides.count == 1 { expression = row }
            else if sides[0] == output { expression = row }
            else if sides[1] == output { expression = output + "=" + sides[0] }
            else {
                expression = "(" + sides[0] + ")-(" + sides[1] + ")"
                if NativeMath().graphReferences(output, in: expression) {
                    throw CalculationError(message: "Rearrange this equation as \(output) = an expression in \(input), or solve for \(output) in CAS first. Implicit two-variable curves are not supported yet.")
                }
            }
            let equation = GraphEquation(expression: expression, independentVariable: input, dependentVariable: output)
            guard NativeMath().graphLatex(GraphWindow().normalized([equation])[0].expression) != nil, !expression.contains("[") else {
                throw CalculationError(message: "Graph a real expression or equation. For a CAS operation, send its scalar result instead.")
            }
            return equation
        }
    }
}
