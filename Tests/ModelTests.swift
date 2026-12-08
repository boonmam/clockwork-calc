import XCTest
@testable import ClockworkCalc

@MainActor final class ModelTests: XCTestCase {
    func testCASEquationBoxesKeepEditsAndDeletionLocal() {
        let oldMode = UserDefaults.standard.object(forKey: "calculationMode")
        defer { UserDefaults.standard.set(oldMode, forKey: "calculationMode") }
        let model = CalculatorModel(historyURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
        model.mode = .cas; model.casSolve = true
        model.expression = "α_1+x=3;\nx-y=1\ny+z=4"
        XCTAssertEqual(model.casEquationRanges.count, 3)
        model.selectCASEquation(1)
        XCTAssertEqual(model.activeCASEquation, 1)
        model.backspace(); model.insert("2")
        XCTAssertEqual(model.casEquation(at: 1), "x-y=2")
        XCTAssertEqual(model.casEquation(at: 0), "α_1+x=3")
        model.selection = NSRange(location: model.casEquationRanges[1].location, length: 0)
        model.backspace()
        XCTAssertEqual(model.activeCASEquation, 0)
        XCTAssertEqual(model.casEquationRanges.count, 3)
        model.removeCASEquation(at: 1)
        XCTAssertEqual(model.expression, "α_1+x=3;\ny+z=4")
        XCTAssertEqual(model.activeCASEquation, 1)
        model.setCASEquation("x=2;\ny=3", at: 0)
        XCTAssertEqual(model.casEquationRanges.count, 3)
        XCTAssertEqual(model.casEquation(at: 2), "y+z=4")
        model.removeCASEquation(at: 2); model.removeCASEquation(at: 0); model.removeCASEquation(at: 0)
        XCTAssertEqual(model.expression, "")
        XCTAssertEqual(model.casEquationRanges.count, 1)
        model.insert("z=9"); model.addCASEquation()
        XCTAssertEqual(model.casEquationRanges.count, 2)
        XCTAssertEqual(model.activeCASEquation, 1)
    }
    func testEditingAtSelection() {
        let model = CalculatorModel(historyURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
        model.expression = "12+34"; model.selection = NSRange(location: 3, length: 2)
        model.insert("5/6")
        XCTAssertEqual(model.expression, "12+5/6")
        XCTAssertEqual(model.selection.location, 6)
        model.backspace(); XCTAssertEqual(model.expression, "12+5/")
    }
    func testExponentEntryAtCursor() async throws {
        let model = CalculatorModel(historyURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
        model.insertExponent(); XCTAssertEqual(model.expression, "10^")
        model.expression = "4.7"; model.selection = NSRange(location: 3, length: 0)
        model.insertExponent(); XCTAssertEqual(model.expression, "4.7e")
        model.expression = "1/2"; model.selection = NSRange(location: 3, length: 0)
        model.insertExponent(); XCTAssertEqual(model.expression, "1/2e")
        model.expression = "2+"; model.selection = NSRange(location: 2, length: 0)
        model.insertExponent(); XCTAssertEqual(model.expression, "2+10^")
        model.expression = "2+3"; model.selection = NSRange(location: 2, length: 1)
        model.insertExponent(); XCTAssertEqual(model.expression, "2+10^")
        let quotient = try await CalculatorEngine().evaluate("1/2e3", exact: true, degrees: false)
        XCTAssertEqual(quotient.text, "1/2000")
    }
    func testUnicodeBackspace() {
        let model = CalculatorModel(historyURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
        model.expression = "1+π"; model.selection = NSRange(location: 3, length: 0)
        model.backspace(); XCTAssertEqual(model.expression, "1+")
    }
    func testHistoryRoundTrip() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let model = CalculatorModel(historyURL: url)
        model.expression = "2+2"; model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertEqual(model.result?.text, "4")
        let restored = CalculatorModel(historyURL: url)
        XCTAssertEqual(restored.history.count, 1)
        XCTAssertEqual(restored.history.first?.expression, "2+2")
    }
}

extension ModelTests {
    func testAnswerChainingAndHistoryAns() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let model = CalculatorModel(historyURL: url)
        model.insert("2+3"); model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        model.insertOperator("*"); model.insert("4"); model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(model.result?.text, "20")
        model.clear(); model.insertLastAnswer()
        XCTAssertEqual(model.expression, "(20)")
        let restored = CalculatorModel(historyURL: url)
        restored.insertLastAnswer(); XCTAssertEqual(restored.expression, "(20)")
        restored.clear(); restored.insert("7+"); restored.insertOperator("-")
        XCTAssertEqual(restored.expression, "7+-")
    }
}


extension ModelTests {
    func testOperatorEditsAtCursorAfterCalculation() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let model = CalculatorModel(historyURL: url)
        model.expression = "12+34"; model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        model.selection = NSRange(location: 3, length: 0)
        model.insertOperator("-")
        XCTAssertEqual(model.expression, "12+-34")
        XCTAssertEqual(model.selection.location, 4)
    }
}

extension ModelTests {
    func testCASSystemEntryAndAutomaticUnknowns() async throws {
        let preferences = UserDefaults.standard
        let oldMode = preferences.object(forKey: "calculationMode"), oldNotation = preferences.object(forKey: "resultNotation")
        defer { preferences.set(oldMode, forKey: "calculationMode"); preferences.set(oldNotation, forKey: "resultNotation") }
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url); try? FileManager.default.removeItem(at: url.appendingPathExtension("variables.json")) }
        let model = CalculatorModel(historyURL: url)
        model.mode = .cas; model.notation = .exact
        model.insert("x+y=3"); model.addCASEquation(); model.insert("x-y=1")
        XCTAssertEqual(model.expression, "x+y=3;\nx-y=1")
        XCTAssertEqual(model.effectiveCASVariables, "x, y")
        model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertNil(model.error)
        XCTAssertEqual(model.result?.text, "[{x => 2, y => 1}]")
        try model.storeValue("2", as: "gain")
        model.clear(); model.insert("gain*x+y+z=6; x-y=0; y-z=0")
        XCTAssertEqual(model.effectiveCASVariables, "x, y, z")
        model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(model.result?.text, "[{x => 3/2, y => 3/2, z => 3/2}]")
        model.toggleCASSolveVariable("y")
        XCTAssertFalse(model.casAutoVariables)
        XCTAssertEqual(model.effectiveCASVariables, "x, z")
        model.casAutoVariables = true
        XCTAssertEqual(model.effectiveCASVariables, "x, y, z")
        model.casVariables = "z"
        XCTAssertEqual(model.effectiveCASVariables, "z")
        XCTAssertEqual(CASSolveInput.variables(in: "2e-9*α₁+sin(θ)+gain*x_2=pi"), ["α_1", "θ", "gain", "x_2"])
        model.clear(); model.addCASEquation(); XCTAssertEqual(model.expression, "")
        model.insert("x=1"); model.addCASEquation(); model.addCASEquation()
        XCTAssertEqual(model.expression, "x=1;\n")
        model.expression = (1...8).map { "x=\($0)" }.joined(separator: ";\n")
        let full = model.expression; model.addCASEquation()
        XCTAssertEqual(model.expression, full)
        XCTAssertNotNil(model.error)
    }

    func testSavedVariableLabelsFollowNotationWithoutChangingStoredPrecision() throws {
        let saved = UserDefaults.standard.object(forKey: "resultNotation")
        defer { UserDefaults.standard.set(saved, forKey: "resultNotation") }
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let variablesURL = url.appendingPathExtension("variables.json")
        defer { try? FileManager.default.removeItem(at: variablesURL) }
        let model = CalculatorModel(historyURL: url)
        let fraction = "76923076923077/2000000000000000"
        try model.storeValue(fraction, as: "gm")
        let originalData = try Data(contentsOf: variablesURL)
        for (format, expected) in [
            (ResultNotation.exact, fraction),
            (.decimal, "0.03846"),
            (.scientific, "3.846 × 10^-2"),
            (.engineering, "38.46 × 10^-3"),
            (.symbolicEngineering, "38.46 m")
        ] {
            model.setNotation(format)
            XCTAssertEqual(model.displayedVariableValue("gm"), expected)
            XCTAssertEqual(model.storedVariables["gm"], fraction)
            XCTAssertEqual(try Data(contentsOf: variablesURL), originalData)
        }
        let restored = CalculatorModel(historyURL: url)
        XCTAssertEqual(restored.displayedVariableValue("gm"), "38.46 m")
        XCTAssertEqual(try NativeMath().realValue("1/(520e-6*gm)", storedVariables: restored.storedVariables), 50_000, accuracy: 1e-8)
        XCTAssertEqual(restored.displayedVariableValue("missing"), "")
        restored.storedVariables["legacy"] = "unsupported(1)"
        XCTAssertEqual(restored.displayedVariableValue("legacy"), "unsupported(1)")
    }

    func testSharedValuesPersistAndCASProtectsUnknowns() async throws {
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url); try? FileManager.default.removeItem(at: url.appendingPathExtension("variables.json")) }
        let model = CalculatorModel(historyURL: url)
        try model.storeValue("3/2", as: "gain")
        try model.storeValue("7", as: "x")
        let restored = CalculatorModel(historyURL: url)
        XCTAssertEqual(restored.storedVariables["gain"], "3/2")
        XCTAssertEqual(try NativeMath().realValue("2*gain", storedVariables: restored.storedVariables), 3)
        let cas = try await CalculatorEngine().evaluate("solve(gain*x=6,x)", exact: true, degrees: false, mode: .cas, storedVariables: restored.storedVariables)
        XCTAssertEqual(cas.text, "{4}")
        XCTAssertEqual(cas.storedVariables?["gain"], "3/2")
        restored.result = cas
        try restored.storeAnswer(as: "answer")
        XCTAssertEqual(restored.storedVariables["answer"], "4")
        try restored.removeVariable("gain")
        XCTAssertNil(CalculatorModel(historyURL: url).storedVariables["gain"])
        XCTAssertThrowsError(try model.storeValue("1", as: "integrate"))
    }
    func testPlainEquationAutomaticallySolves() async throws {
        let model = CalculatorModel(historyURL: FileManager.default.temporaryDirectory.appending(path: UUID().uuidString))
        model.mode = .cas; model.notation = .exact; model.casSolve = false
        model.expression = "2x+26=100"; model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(model.result?.text, "{37}")
        XCTAssertTrue(model.casSolve)
        model.mode = .calculator
    }
    func testEquationCarriedFromCASToCalculatorExplainsTheActiveMode() async throws {
        let preferences = UserDefaults.standard
        let oldMode = preferences.object(forKey: "calculationMode")
        let oldNotation = preferences.object(forKey: "resultNotation")
        defer {
            preferences.set(oldMode, forKey: "calculationMode")
            preferences.set(oldNotation, forKey: "resultNotation")
        }
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let model = CalculatorModel(historyURL: url)
        model.mode = .cas; model.notation = .exact; model.expression = "2x+26=100"
        model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(model.result?.text, "{37}")
        model.mode = .calculator; model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertNil(model.result)
        let message = try XCTUnwrap(model.error)
        XCTAssertTrue(message.contains("Calculator mode"))
        XCTAssertTrue(message.contains("Remove the equals sign"))
        XCTAssertTrue(message.contains("switch to CAS"))
        XCTAssertEqual(model.expression, "2x+26=100")
        model.mode = .cas; model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertNil(model.error)
        XCTAssertEqual(model.result?.text, "{37}")
    }
}
