import Foundation
import SwiftUI

enum CalculationMode: String, Codable { case calculator, cas }

struct Calculation: Codable, Identifiable, Equatable {
    let id: UUID
    let date: Date
    let expression: String
    let text: String
    var latex: String
    let inputLatex: String
    let approximate: Bool
    let warnings: [String]
    var mode: CalculationMode? = nil
    var notation: ResultNotation? = nil
    var angleDegrees: Bool? = nil
    var displayText: String? = nil
    var storedVariables: [String: String]? = nil
    var presentedText: String { displayText ?? text }
}

actor CalculatorEngine {
    private let math = NativeMath()
    func evaluate(_ expression: String, notation: ResultNotation, degrees: Bool, mode: CalculationMode = .calculator) async throws -> Calculation {
        let result = try await evaluate(expression, exact: notation == .exact, degrees: degrees, mode: mode)
        return EngineeringNotation.apply(result, notation: notation)
    }
    func evaluate(_ expression: String, exact: Bool, degrees: Bool, mode: CalculationMode = .calculator, storedVariables: [String: String] = [:]) async throws -> Calculation {
        if mode == .calculator, expression.contains("="), CASSolveInput.isPlainEquation(expression) {
            throw CalculationError(message: "You're in Calculator mode. Remove the equals sign (=) to calculate an expression, or switch to CAS to solve an equation.")
        }
        var result: Calculation
        if mode == .cas { result = try await CASRuntime.evaluate(expression, exact: exact, storedVariables: storedVariables) }
        else { result = try math.evaluate(expression, exact: exact, degrees: degrees, storedVariables: storedVariables) }
        result.storedVariables = storedVariables
        result.mode = mode
        result.angleDegrees = mode == .calculator ? degrees : nil
        return result
    }
}
struct CalculationError: LocalizedError { let message: String; var errorDescription: String? { message } }

@MainActor final class CalculatorModel: ObservableObject {
    @Published var storedVariables: [String: String] = [:]
    @Published var graphTransfer: [GraphEquation] = []
    @Published var expression = ""
    @Published var casSolve = true
    @Published var casVariables = "x" { didSet { casAutoVariables = false } }
    @Published var casAutoVariables = true
    var effectiveCASVariables: String {
        guard casAutoVariables else { return casVariables }
        let unknowns = CASSolveInput.variables(in: expression).filter { storedVariables[$0] == nil }
        return unknowns.isEmpty ? casVariables : unknowns.joined(separator: ", ")
    }
    var casVariableChoices: [String] {
        var choices = CASSolveInput.variables(in: expression)
        for name in ["x", "y", "z"] + effectiveCASVariables.components(separatedBy: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if !name.isEmpty, !choices.contains(name) { choices.append(name) }
        }
        return choices
    }
    func toggleCASSolveVariable(_ name: String) {
        var selected = effectiveCASVariables.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        if selected.contains(name) { selected.removeAll { $0 == name } } else { selected.append(name) }
        casVariables = selected.joined(separator: ", ")
    }
    var casEquationRanges: [NSRange] { CASSolveInput.equationRanges(in: expression) }
    var activeCASEquation: Int {
        casEquationRanges.lastIndex(where: { $0.location <= selection.location }) ?? 0
    }
    func casEquation(at index: Int) -> String {
        let ranges = casEquationRanges
        guard ranges.indices.contains(index) else { return "" }
        return (expression as NSString).substring(with: ranges[index])
    }
    func selectCASEquation(_ index: Int) {
        let ranges = casEquationRanges
        guard ranges.indices.contains(index) else { return }
        beginEditingExpression()
        if activeCASEquation != index { selection = NSRange(location: NSMaxRange(ranges[index]), length: 0) }
    }
    func setCASEquation(_ text: String, at index: Int) {
        let ranges = casEquationRanges
        guard ranges.indices.contains(index) else { return }
        beginEditingExpression()
        expression = (expression as NSString).replacingCharacters(in: ranges[index], with: text)
        error = nil
    }
    func removeCASEquation(at index: Int) {
        let ranges = casEquationRanges
        guard ranges.indices.contains(index) else { return }
        var rows = ranges.map { (expression as NSString).substring(with: $0) }
        rows.remove(at: index)
        expression = rows.joined(separator: ";\n")
        let remaining = casEquationRanges
        selection = NSRange(location: NSMaxRange(remaining[min(index, remaining.count - 1)]), length: 0)
        beginEditingExpression(); error = nil
    }
    func addCASEquation() {
        casSolve = true
        let trimmed = expression.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        selection = NSRange(location: expression.utf16.count, length: 0)
        if trimmed.hasSuffix(";") { return }
        guard expression.components(separatedBy: CharacterSet(charactersIn: ";\n")).filter({ !$0.trimmingCharacters(in: .whitespaces).isEmpty }).count < 8 else {
            error = "Systems support up to eight equations."; return
        }
        insert(";\n")
    }
    @Published var selection = NSRange(location: 0, length: 0)
    @Published var result: Calculation?
    @Published var history: [Calculation] = []
    @Published var error: String?
    @Published var busy = false
    @AppStorage("resultNotation") var notation: ResultNotation = .exact
    @AppStorage("angleDegrees") var degrees = false
    @AppStorage("calculationMode") var mode: CalculationMode = .calculator
    private var editingExpression = false
    func beginEditingExpression() { editingExpression = true }
    private var calculationTask: Task<Void, Never>?
    private let engine = CalculatorEngine()
    // Unformatted exact/decimal bases for the currently displayed calculation.
    private var resultBases: [Bool: Calculation] = [:]
    private let historyURL: URL
    private var variablesURL: URL { historyURL.appendingPathExtension("variables.json") }

    init(historyURL: URL? = nil) {
        if UserDefaults.standard.object(forKey: "resultNotation") == nil,
           let legacyExact = UserDefaults.standard.object(forKey: "exactResults") as? Bool {
            notation = legacyExact ? .exact : .decimal
        }
        self.historyURL = historyURL ?? URL.documentsDirectory.appending(path: "history.json")
        if let data = try? Data(contentsOf: self.historyURL),
           let saved = try? JSONDecoder().decode([Calculation].self, from: data) {
            history = Array(saved.prefix(100))
        }
        if let data = try? Data(contentsOf: variablesURL), let saved = try? JSONDecoder().decode([String: String].self, from: data) {
            storedVariables = saved
        }
    }
    func insertDigit(_ text: String) {
        if !editingExpression, mode == .calculator, let result, result.expression == expression,
           selection.length == 0, selection.location == expression.utf16.count {
            expression = ""; selection = NSRange(location: 0, length: 0); error = nil
        }
        insert(text)
    }
    func storeAnswer(as name: String) throws {
        guard let answer = result ?? history.first else { throw CalculationError(message: "Calculate an answer first.") }
        let text = answer.text
        if text.hasPrefix("{"), text.hasSuffix("}"), !text.contains(","), !text.contains(":") {
            try storeValue(String(text.dropFirst().dropLast()), as: name)
        } else { try storeValue(text, as: name) }
    }
    func storeValue(_ source: String, as name: String) throws {
        let name = MathIdentifier.normalized(name.trimmingCharacters(in: .whitespacesAndNewlines))
        guard NativeMath.validStoredVariable(name) else {
            throw CalculationError(message: "Use a name such as x, y, or total. Unit names, functions, and built-in constants are reserved.")
        }
        let answer = try NativeMath().evaluate(source, exact: true, degrees: false, storedVariables: storedVariables)
        var updated = storedVariables; updated[name] = answer.text
        guard updated != storedVariables else { return }
        try saveVariables(updated)
    }
    func removeVariable(_ name: String) throws {
        var updated = storedVariables; updated.removeValue(forKey: name); try saveVariables(updated)
    }
    func clearVariables() throws { try saveVariables([:]) }
    func displayedVariableValue(_ name: String) -> String {
        guard let source = storedVariables[name] else { return "" }
        guard notation != .exact,
              let decimal = try? NativeMath().evaluate(source, exact: false, degrees: false) else { return source }
        // Saved values remain exact and reusable. Format only the label, after
        // resolving the entire fraction (not its numerator and denominator).
        return EngineeringNotation.compactValue(decimal.text, notation: notation)
    }
    private func saveVariables(_ values: [String: String]) throws {
        try JSONEncoder().encode(values).write(to: variablesURL, options: .atomic)
        storedVariables = values
    }
    func insertStoredVariable(_ name: String) {
        if !editingExpression, mode == .calculator, let result, result.expression == expression,
           selection.length == 0, selection.location == expression.utf16.count {
            expression = ""; selection = NSRange(location: 0, length: 0); error = nil
        }
        insert(name)
    }
    func insertOperator(_ operation: String) {
        if !editingExpression, let result, selection.length == 0, selection.location == expression.utf16.count,
           expression.trimmingCharacters(in: .whitespacesAndNewlines) == result.expression {
            expression = "(" + result.text + ")"
            selection = NSRange(location: (expression as NSString).length, length: 0)
        }
        insert(operation)
    }
    func insertLastAnswer() {
        guard let answer = history.first else { error = "No previous answer yet."; return }
        insert("(" + answer.text + ")")
    }
    func insert(_ text: String) {
        editingExpression = true
        let source = expression as NSString
        let start = min(selection.location, source.length)
        let range = NSRange(location: start, length: min(selection.length, source.length - start))
        expression = source.replacingCharacters(in: range, with: text)
        selection = NSRange(location: start + (text as NSString).length, length: 0)
        error = nil
    }
    func insertExponent() {
        let source = expression as NSString
        let prefix = source.substring(to: min(selection.location, source.length))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        // Keep a numeric mantissa and exponent in one token: 1/2 EE 3 means 1/2000.
        if prefix.range(of: #"(?<![A-Za-z_0-9.])(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)$"#,
                        options: .regularExpression) != nil {
            insert("e"); return
        }
        let followsValue = prefix.last.map { $0.isNumber || $0.isLetter || $0 == ")" || $0 == "]" } ?? false
        insert(followsValue ? "*10^" : "10^")
    }
    func backspace() {
        editingExpression = true
        let source = expression as NSString
        let start = min(selection.location, source.length)
        if mode == .cas, casSolve, selection.length == 0, activeCASEquation > 0,
           start == casEquationRanges[activeCASEquation].location {
            selection = NSRange(location: NSMaxRange(casEquationRanges[activeCASEquation - 1]), length: 0)
            return
        }
        guard start > 0 || selection.length > 0 else { return }
        let range = selection.length > 0 ? NSRange(location: start, length: min(selection.length, source.length - start)) : source.rangeOfComposedCharacterSequence(at: start - 1)
        expression = source.replacingCharacters(in: range, with: "")
        selection = NSRange(location: range.location, length: 0)
    }
    func clear() { editingExpression = false; resultBases = [:]; result = nil; expression = ""; selection = NSRange(location: 0, length: 0); error = nil }
    func recall(_ item: Calculation) {
        editingExpression = true
        resultBases = [:]
        casSolve = false
        expression = item.expression; selection = NSRange(location: (expression as NSString).length, length: 0)
        result = item; mode = item.mode ?? .calculator
        if let savedNotation = item.notation { notation = savedNotation }
        if let savedDegrees = item.angleDegrees { degrees = savedDegrees }
        error = nil
    }
    func calculate() {
        var input = expression.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty, !busy else { return }
        if mode == .cas && (casSolve || CASSolveInput.isPlainEquation(input)) {
            casSolve = true
            do { input = try CASSolveInput.command(equations: input, variables: effectiveCASVariables) }
            catch { self.error = error.localizedDescription; return }
        }
        editingExpression = false
        busy = true; error = nil; result = nil; resultBases = [:]
        let notation = notation, degrees = degrees, mode = mode, variables = storedVariables
        calculationTask = Task {
            do {
                let base = try await engine.evaluate(input, exact: notation == .exact, degrees: degrees, mode: mode, storedVariables: variables)
                resultBases = [notation == .exact: base]
                let calculation = EngineeringNotation.apply(base, notation: notation)
                result = calculation
                history.insert(calculation, at: 0); history = Array(history.prefix(100))
                persist()
            } catch is CancellationError { self.error = "Calculation cancelled." }
            catch { self.error = error.localizedDescription }
            busy = false
        }
    }
    func setNotation(_ value: ResultNotation) {
        // Labels also depend on notation when there is no current result.
        objectWillChange.send()
        notation = value
        guard let source = result, !busy else { return }
        let exact = value == .exact
        if let base = resultBases[exact] {
            present(base, as: value)
            return
        }
        // Re-evaluate the displayed calculation only when its exact/decimal base
        // is unavailable. Subsequent numeric-format switches use the cached base.
        busy = true; error = nil
        let calculationMode = source.mode ?? mode
        let calculationDegrees = source.angleDegrees ?? degrees
        calculationTask = Task {
            defer { busy = false }
            do {
                let evaluated = try await engine.evaluate(source.expression, exact: exact, degrees: calculationDegrees, mode: calculationMode, storedVariables: source.storedVariables ?? [:])
                guard !Task.isCancelled, result?.id == source.id, notation == value else { return }
                let base = Calculation(id: source.id, date: source.date, expression: source.expression,
                                       text: evaluated.text, latex: evaluated.latex, inputLatex: evaluated.inputLatex,
                                       approximate: evaluated.approximate, warnings: evaluated.warnings,
                                       mode: evaluated.mode, angleDegrees: evaluated.angleDegrees, storedVariables: evaluated.storedVariables)
                resultBases[exact] = base
                present(base, as: value)
            } catch is CancellationError { self.error = "Format change cancelled." }
            catch { self.error = error.localizedDescription }
        }
    }
    private func present(_ base: Calculation, as notation: ResultNotation) {
        let formatted = EngineeringNotation.apply(base, notation: notation)
        result = formatted
        if let index = history.firstIndex(where: { $0.id == formatted.id }) {
            history[index] = formatted
            persist()
        }
    }
    func cancelCalculation() { calculationTask?.cancel() }
    func example(_ expression: String, mode: CalculationMode? = nil) {
        if let mode { self.mode = mode }
        casSolve = false
        self.expression = expression; selection = NSRange(location: (expression as NSString).length, length: 0); calculate()
    }
    func deleteHistory(at offsets: IndexSet) { history.remove(atOffsets: offsets); persist() }
    private func persist() {
        do { try JSONEncoder().encode(history).write(to: historyURL, options: .atomic) }
        catch { self.error = "The calculation succeeded, but history could not be saved." }
    }
}
