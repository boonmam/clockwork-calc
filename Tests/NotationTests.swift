import XCTest
@testable import ClockworkCalc

final class NotationTests: XCTestCase {
    func testCompactVariableLabelsRoundBeforeSelectingPrefix() {
        for (source, expected) in [("999.9999", "1 k"), ("0.0009999999", "1 m"),
                                  ("-0.0384615384615385", "-38.46 m"), ("0", "0"),
                                  ("1.234567e-6", "1.235 µ")] {
            XCTAssertEqual(EngineeringNotation.compactValue(source, notation: .symbolicEngineering), expected)
        }
        XCTAssertEqual(EngineeringNotation.compactValue("(0.0384615384615385)*kg", notation: .symbolicEngineering), "((38.46 m))*kg")
        XCTAssertEqual(EngineeringNotation.compactValue("1.234567 + 0.000002345678*i", notation: .symbolicEngineering), "1.235 + (2.346 µ)*i")
        XCTAssertEqual(EngineeringNotation.compactValue("1/26", notation: .exact), "1/26")
    }
    func testEngineeringScalingAndBoundaries() {
        for (input, expected) in [
            ("4700", "4.7 × 10^3"), ("0.0000022", "2.2 × 10^-6"),
            ("0", "0"), ("999", "999"), ("1000", "1 × 10^3"),
            ("0.999", "999 × 10^-3"), ("1e-10", "100 × 10^-12"),
            ("1.79769313486232e308", "179.769313486232 × 10^306"),
            ("5e-324", "5 × 10^-324"), ("123456789012345678901", "123.456789012345678901 × 10^18")
        ] {
            XCTAssertEqual(EngineeringNotation.format(input, symbolic: false, latex: false), expected, input)
        }
    }
    func testSISymbolsAndFallback() {
        for (input, expected) in [("-4700", "-4.7 k"), ("2.2e-6", "2.2 µ"),
                                  ("1e-30", "1 q"), ("1e30", "1 Q"),
                                  ("1e-33", "1 × 10^-33"), ("1e33", "1 × 10^33"),
                                  ("1000000", "1 M"), ("0.001", "1 m")] {
            XCTAssertEqual(EngineeringNotation.format(input, symbolic: true, latex: false), expected)
        }
    }
    func testLatexAndIdentifierProtection() {
        XCTAssertEqual(EngineeringNotation.format(#"1.2\times 10^{-10}"#, symbolic: false, latex: true), #"{120\times 10^{-12}}"#)
        XCTAssertEqual(EngineeringNotation.format(#"\mathrm{unit1000}+4700\cdot x_{1000}"#, symbolic: true, latex: true), #"\mathrm{unit1000}+{4.7\,\mathrm{k}}\cdot x_{1000}"#)
        XCTAssertEqual(EngineeringNotation.format("x1000+4700*x", symbolic: true, latex: false), "x1000+(4.7 k)*x")
    }
    func testExpressionPrecedenceInPlainDisplay() {
        XCTAssertEqual(EngineeringNotation.format("x^1000+1/4700", symbolic: false, latex: false), "x^(1 × 10^3)+1/(4.7 × 10^3)")
    }
    func testNativeValuesAndReusableText() async throws {
        let engine = CalculatorEngine()
        let value = try await engine.evaluate("4700", notation: .engineering, degrees: false)
        XCTAssertEqual(value.presentedText, "4.7 × 10^3")
        XCTAssertEqual(value.text, "4700")
        let reused = try await engine.evaluate(value.text, exact: true, degrees: false)
        XCTAssertEqual(reused.text, "4700")
        let unit = try await engine.evaluate("4700 m", notation: .symbolicEngineering, degrees: false)
        XCTAssertTrue(unit.presentedText.contains("4.7 k"))
        let complex = try await engine.evaluate("4700+0.0000022*i", notation: .engineering, degrees: false)
        XCTAssertTrue(complex.presentedText.contains("4.7 × 10^3"))
        XCTAssertTrue(complex.presentedText.contains("2.2 × 10^-6"))
    }
    func testCASMatrixAndSymbolicCoefficients() async throws {
        let engine = CalculatorEngine()
        let matrix = try await engine.evaluate("matrix([4700,0.0000022])", notation: .symbolicEngineering, degrees: false, mode: .cas)
        XCTAssertTrue(matrix.latex.contains(#"4.7\,\mathrm{k}"#))
        XCTAssertTrue(matrix.latex.contains(#"2.2\,\mathrm{\mu}"#))
        XCTAssertTrue(matrix.latex.contains(#"\begin{matrix}"#))
        let symbolic = try await engine.evaluate("4700*x", notation: .engineering, degrees: false, mode: .cas)
        XCTAssertTrue(symbolic.latex.contains(#"4.7\times 10^{3}"#))
        XCTAssertTrue(symbolic.text.contains("4700"))
    }
    @MainActor func testLegacyPreferenceMigration() {
        let preferences = UserDefaults.standard
        let oldFormat = preferences.object(forKey: "resultNotation")
        let oldExact = preferences.object(forKey: "exactResults")
        defer {
            preferences.set(oldFormat, forKey: "resultNotation")
            preferences.set(oldExact, forKey: "exactResults")
        }
        preferences.removeObject(forKey: "resultNotation")
        preferences.set(false, forKey: "exactResults")
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let model = CalculatorModel(historyURL: url)
        XCTAssertEqual(model.notation, .decimal)
        model.notation = .engineering
        let restored = CalculatorModel(historyURL: url)
        XCTAssertEqual(restored.notation, .engineering)
    }
    @MainActor func testHistoryPersistsNotationAndOldRecordsDecode() async throws {
        let saved = UserDefaults.standard.string(forKey: "resultNotation")
        defer { UserDefaults.standard.set(saved, forKey: "resultNotation") }
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let model = CalculatorModel(historyURL: url)
        model.notation = .symbolicEngineering; model.expression = "4700"; model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertNil(model.error)
        let restored = CalculatorModel(historyURL: url)
        let item = try XCTUnwrap(restored.history.first)
        restored.notation = .exact; restored.recall(item)
        XCTAssertEqual(restored.notation, .symbolicEngineering)
        XCTAssertEqual(item.presentedText, "4.7 k")
        var old = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(item)) as? [String: Any])
        old.removeValue(forKey: "notation"); old.removeValue(forKey: "displayText")
        let decoded = try JSONDecoder().decode(Calculation.self, from: JSONSerialization.data(withJSONObject: old))
        XCTAssertEqual(decoded.presentedText, decoded.text)
    }
}

extension NotationTests {
    func testScientificScaling() {
        for (input, expected) in [
            ("47000", "4.7 × 10^4"), ("0.0047", "4.7 × 10^-3"),
            ("999", "9.99 × 10^2"), ("0.999", "9.99 × 10^-1"),
            ("-12300", "-1.23 × 10^4"), ("1.23", "1.23"), ("0", "0"),
            ("1.79769313486232e308", "1.79769313486232 × 10^308"),
            ("5e-324", "5 × 10^-324"), ("123456789012345678901", "1.23456789012345678901 × 10^20")
        ] {
            XCTAssertEqual(EngineeringNotation.format(input, symbolic: false, latex: false, scientific: true), expected, input)
        }
        XCTAssertEqual(EngineeringNotation.format(#"4.7\times 10^{4}"#, symbolic: false, latex: true, scientific: true), #"{4.7\times 10^{4}}"#)
        XCTAssertEqual(EngineeringNotation.format("x1000+47000*x", symbolic: false, latex: false, scientific: true), "x1000+(4.7 × 10^4)*x")
    }
    func testScientificResultsAndCAS() async throws {
        let engine = CalculatorEngine()
        let value = try await engine.evaluate("47000", notation: .scientific, degrees: false)
        XCTAssertEqual(value.presentedText, "4.7 × 10^4")
        XCTAssertEqual(value.text, "47000")
        XCTAssertEqual(value.notation, .scientific)
        let symbolic = try await engine.evaluate("47000*x", notation: .scientific, degrees: false, mode: .cas)
        XCTAssertTrue(symbolic.latex.contains(#"4.7\times 10^{4}"#))
        XCTAssertTrue(symbolic.text.contains("47000"))
        let decoded = try JSONDecoder().decode(Calculation.self, from: JSONEncoder().encode(value))
        XCTAssertEqual(decoded.notation, .scientific)
        XCTAssertEqual(decoded.presentedText, value.presentedText)
    }
}

extension NotationTests {
    @MainActor func testFormatChangesRefreshExistingResultAndKeepDraftAndHistory() async throws {
        let saved = UserDefaults.standard.string(forKey: "resultNotation")
        defer { UserDefaults.standard.set(saved, forKey: "resultNotation") }
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let model = CalculatorModel(historyURL: url)
        model.mode = .calculator; model.notation = .exact; model.insert("47000"); model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        let original = try XCTUnwrap(model.result)
        model.expression = "47000+"; model.selection = NSRange(location: 2, length: 0)
        for (format, expected) in [(ResultNotation.scientific, "4.7 × 10^4"), (.engineering, "47 × 10^3"), (.symbolicEngineering, "47 k"), (.decimal, "47000"), (.exact, "47000"), (.scientific, "4.7 × 10^4")] {
            model.setNotation(format)
            while model.busy { try await Task.sleep(for: .milliseconds(20)) }
            XCTAssertNil(model.error)
            XCTAssertEqual(model.result?.presentedText, expected)
            XCTAssertEqual(model.result?.id, original.id)
            XCTAssertEqual(model.result?.date, original.date)
            XCTAssertEqual(model.history.count, 1)
            XCTAssertEqual(model.history.first?.notation, format)
            XCTAssertEqual(model.expression, "47000+")
            XCTAssertEqual(model.selection.location, 2)
        }
        let restored = CalculatorModel(historyURL: url)
        XCTAssertEqual(restored.history.first?.presentedText, "4.7 × 10^4")
    }
    @MainActor func testAutomaticFormatsRestoreExactFractionsAndOriginalAngle() async throws {
        let saved = UserDefaults.standard.string(forKey: "resultNotation"), oldDegrees = UserDefaults.standard.object(forKey: "angleDegrees")
        defer {
            UserDefaults.standard.set(saved, forKey: "resultNotation")
            UserDefaults.standard.set(oldDegrees, forKey: "angleDegrees")
        }
        let url = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: url) }
        let model = CalculatorModel(historyURL: url)
        model.mode = .calculator; model.notation = .exact; model.degrees = true
        model.insert("sin(30)"); model.calculate()
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(model.result?.text, "1/2")
        model.degrees = false
        model.setNotation(.decimal)
        while model.busy { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(model.result?.text, "0.5")
        model.setNotation(.exact)
        XCTAssertEqual(model.result?.text, "1/2")
        XCTAssertEqual(model.history.count, 1)
        let recalled = CalculatorModel(historyURL: url)
        recalled.recall(try XCTUnwrap(recalled.history.first))
        XCTAssertTrue(recalled.degrees)
        recalled.setNotation(.scientific)
        while recalled.busy { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertEqual(recalled.result?.presentedText, "5 × 10^-1")
    }
}
