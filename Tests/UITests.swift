import XCTest
final class UITests: XCTestCase {
    func testFractionEntryAndResult() {
        let app = XCUIApplication(); app.launch()
        let editor = app.textViews["expressionEditor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 10))
        editor.tap(); editor.typeText("1/2 + 1/3\n")
        let copy = app.buttons["copyResult"]
        XCTAssertTrue(copy.waitForExistence(timeout: 10))
        let value = copy.value as? String ?? ""
        XCTAssertTrue(value.contains("5") && value.contains("6"), value)
        let renderedExpression = app.webViews.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Expression")).firstMatch
        XCTAssertTrue(renderedExpression.waitForExistence(timeout: 40))
        XCTAssertTrue(renderedExpression.isHittable)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); attachment.lifetime = .keepAlways; add(attachment)
    }
    func testLandscapeControlsRemainReachable() {
        let app = XCUIApplication(); app.launch()
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(app.buttons["key_="].isHittable)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); attachment.lifetime = .keepAlways; add(attachment)
    }
}

extension UITests {
    func testCASMatrixAndIntegral() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap()
        app.buttons["CAS"].tap()
        let editor = app.textViews["expressionEditor"]
        editor.tap(); editor.typeText("invert(matrix([1,2],[3,4]))\n")
        let copy = app.buttons["copyResult"]
        let matrix = NSPredicate(format: "value CONTAINS %@", "matrix([-2, 1]")
        expectation(for: matrix, evaluatedWith: copy)
        waitForExpectations(timeout: 15)
        let rendered = app.webViews.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Expression")).firstMatch
        XCTAssertTrue(rendered.waitForExistence(timeout: 10))
        // Accessibility can appear before WebKit's first composited frame.
        XCTAssertTrue(rendered.isHittable)
        Thread.sleep(forTimeInterval: 2)
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); screenshot.name = "CAS matrix"; screenshot.lifetime = .keepAlways; add(screenshot)
        app.buttons["key_AC"].tap()
        editor.tap(); editor.typeText("integrate(x^2,x,0,1)\n")
        expectation(for: NSPredicate(format: "value == %@", "1/3"), evaluatedWith: copy)
        waitForExpectations(timeout: 15)
        let integral = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); integral.name = "CAS integral"; integral.lifetime = .keepAlways; add(integral)
        app.buttons["calculationMode"].tap()
        app.buttons["Calculator"].tap()
    }
}

extension UITests {
    func testMatrixEntryGrid() {
        let app = XCUIApplication(); app.launch()
        app.buttons["Examples"].tap()
        app.buttons["Insert a matrix…"].tap()
        XCTAssertTrue(app.textFields["Row 1, column 1"].waitForExistence(timeout: 5))
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "Matrix editor"; attachment.lifetime = .keepAlways; add(attachment)
        app.buttons["insertMatrix"].tap()
        app.buttons["key_="].tap()
        expectation(for: NSPredicate(format: "value == %@", "matrix([0, 0], [0, 0])"), evaluatedWith: app.buttons["copyResult"])
        waitForExpectations(timeout: 15)
        app.buttons["calculationMode"].tap()
        app.buttons["Calculator"].tap()
    }
}

extension UITests {
    func testImproperIntegral() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap()
        app.buttons["CAS"].tap()
        let editor = app.textViews["expressionEditor"]
        editor.tap(); editor.typeText("integrate(exp(-x),x,0,Infinity)\n")
        expectation(for: NSPredicate(format: "value == %@", "1"), evaluatedWith: app.buttons["copyResult"])
        waitForExpectations(timeout: 15)
        let rendered = app.webViews.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Expression")).firstMatch
        XCTAssertTrue(rendered.waitForExistence(timeout: 10))
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Improper integral"; screenshot.lifetime = .keepAlways; add(screenshot)
        app.buttons["calculationNotes"].tap()
        XCTAssertTrue(app.alerts["Calculation notes"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.alerts.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "one-sided endpoint limits")).firstMatch.exists)
        app.alerts.buttons["Done"].tap()
        app.buttons["calculationMode"].tap()
        app.buttons["Calculator"].tap()
    }
}

extension UITests {
    func testEngineeringNotationOptions() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap()
        app.buttons["Calculator"].tap()
        let format = app.buttons["resultNotation"]
        XCTAssertTrue(format.waitForExistence(timeout: 5))
        format.tap(); app.buttons["Engineering"].tap()
        let editor = app.textViews["expressionEditor"]
        editor.tap(); editor.typeText("4700\n")
        expectation(for: NSPredicate(format: "value == %@", "4700"), evaluatedWith: app.buttons["copyResult"])
        waitForExpectations(timeout: 10)
        XCTAssertTrue(app.webViews["formattedEquation"].label.contains("4.7 × 10^3"))
        format.tap(); app.buttons["Engineering (SI symbols)"].tap()
        app.buttons["key_="].tap()
        expectation(for: NSPredicate(format: "label CONTAINS %@", "4.7 k"), evaluatedWith: app.webViews["formattedEquation"])
        waitForExpectations(timeout: 10)
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Symbolic engineering"; screenshot.lifetime = .keepAlways; add(screenshot)
        app.buttons["key_AC"].tap()
        editor.tap(); editor.typeText("0.0000022\n")
        expectation(for: NSPredicate(format: "label CONTAINS %@", "2.2 µ"), evaluatedWith: app.webViews["formattedEquation"])
        waitForExpectations(timeout: 10)
        let micro = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        micro.name = "Micro engineering"; micro.lifetime = .keepAlways; add(micro)
        format.tap(); app.buttons["Exact"].tap()
    }
}

extension UITests {
    func testExponentEntryAndUpperRightDelete() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap()
        app.buttons["Calculator"].tap()
        app.buttons["resultNotation"].tap(); app.buttons["Exact"].tap()
        app.buttons["key_AC"].tap()
        let delete = app.buttons["key_⌫"]
        XCTAssertEqual(delete.frame.minY, app.buttons["key_sin"].frame.minY, accuracy: 1)
        XCTAssertGreaterThan(delete.frame.minX, app.buttons["key_AC"].frame.minX)
        let exponent = app.buttons["key_EE"]
        XCTAssertEqual(exponent.frame.minY, app.buttons["key_9"].frame.minY, accuracy: 1)
        XCTAssertEqual(exponent.frame.width, app.buttons["key_0"].frame.width, accuracy: 1)
        XCTAssertGreaterThan(exponent.frame.minX, app.buttons["key_9"].frame.minX)
        XCTAssertEqual(app.buttons["key_÷"].frame.minX, app.buttons["key_×"].frame.minX, accuracy: 1)
        XCTAssertEqual(app.buttons["key_×"].frame.minX, app.buttons["key_−"].frame.minX, accuracy: 1)
        XCTAssertEqual(app.buttons["key_to"].label, "Convert units")
        for key in ["4", ".", "7", "EE", "3", "="] { app.buttons["key_" + key].tap() }
        expectation(for: NSPredicate(format: "value == %@", "4700"), evaluatedWith: app.buttons["copyResult"])
        waitForExpectations(timeout: 10)
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Accessible EE and delete"; screenshot.lifetime = .keepAlways; add(screenshot)
        delete.tap()
        XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "4.7e")
        app.buttons["key_AC"].tap()
        for key in ["2", "EE", "−", "3", "="] { app.buttons["key_" + key].tap() }
        expectation(for: NSPredicate(format: "value == %@", "1/500"), evaluatedWith: app.buttons["copyResult"])
        waitForExpectations(timeout: 10)
    }
}


extension UITests {
    func testCalculationSurvivesWindowShapeChanges() {
        let app = XCUIApplication(); app.launch()
        defer { XCUIDevice.shared.orientation = .portrait }
        app.buttons["calculationMode"].tap()
        app.buttons["Calculator"].tap()
        let editor = app.textViews["expressionEditor"]
        app.buttons["key_AC"].tap()
        for key in ["7", "+", "8", "="] { app.buttons["key_" + key].tap() }
        let copy = app.buttons["copyResult"]
        expectation(for: NSPredicate(format: "value == %@", "15"), evaluatedWith: copy)
        waitForExpectations(timeout: 10)
        for orientation: UIDeviceOrientation in [.landscapeLeft, .portrait] {
            XCUIDevice.shared.orientation = orientation
            XCTAssertEqual(editor.value as? String, "7+8")
            XCTAssertEqual(copy.value as? String, "15")
            XCTAssertTrue(app.buttons["key_EE"].isHittable)
            XCTAssertTrue(app.buttons["key_="].isHittable)
        }
    }
}


extension UITests {
    func testWideKeypadFitsWithoutScrolling() throws {
        let app = XCUIApplication(); app.launch()
        let window = app.windows.firstMatch
        guard window.frame.width >= 700 else { throw XCTSkip("Run with Duo unfolded or a wide window") }
        let editor = app.textViews["expressionEditor"]
        let equals = app.buttons["key_="]
        XCTAssertGreaterThan(equals.frame.minX, editor.frame.maxX)
        for key in ["sin", "cos", "tan", "AC", "⌫", "ln", "√", "^", "(", ")", "7", "8", "9", "EE", "÷", "4", "5", "6", "π", "×", "1", "2", "3", "Ans", "−", "0", ".", "+", "="] {
            let button = app.buttons["key_" + key]
            XCTAssertTrue(button.isHittable, key)
            XCTAssertTrue(window.frame.contains(button.frame), key)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44, key)
        }
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "Duo full keypad without scrolling"; shot.lifetime = .keepAlways; add(shot)
    }
}

extension UITests {
    func testUnitConverterMode() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap()
        app.buttons["Unit converter"].tap()
        XCTAssertEqual(app.scrollViews.count, 0)
        for identifier in ["conversionCategory", "fromUnit", "toUnit", "swapUnits", "copyConversion", "convertKey_0", "convertKey_Copy"] {
            let control = app.buttons[identifier]
            XCTAssertTrue(control.isHittable, identifier)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(control.frame), identifier)
        }
        app.buttons["convertKey_5"].tap()
        XCTAssertEqual(app.staticTexts["conversionResult"].label, "500")
        app.buttons["swapUnits"].tap()
        XCTAssertEqual(app.staticTexts["conversionResult"].label, "0.05")
        XCTAssertTrue(app.buttons["convertKey_EE"].isHittable)
        app.buttons["convertKey_AC"].tap()
        XCTAssertEqual(app.staticTexts["conversionResult"].label, "0")
        for key in ["5", "EE", "±", "3"] { app.buttons["convertKey_" + key].tap() }
        XCTAssertEqual(app.staticTexts["conversionInput"].label, "5e-3")
    }
}

extension UITests {
    func testProgrammerModeAndToolbar() {
        let app = XCUIApplication(); app.launch()
        let mode = app.buttons["calculationMode"].firstMatch
        XCTAssertTrue(mode.waitForExistence(timeout: 10))
        mode.tap(); app.buttons["Programmer"].tap()
        app.buttons["base_16"].tap()
        app.buttons["programKey_F"].tap(); app.buttons["programKey_F"].tap()
        XCTAssertEqual(app.buttons["base_10"].value as? String, "255")
        app.buttons["programKey_Bits"].tap(); app.buttons["programKey_AND"].tap(); app.buttons["programKey_F"].tap()
        app.buttons["programKey_="].tap()
        XCTAssertEqual(app.buttons["base_10"].value as? String, "15")
        app.buttons["base_2"].tap()
        XCTAssertFalse(app.buttons["programKey_2"].isEnabled)
        for id in ["wordSize", "base_16", "base_2", "programKey_0", "programKey_+", "programKey_="] {
            let button = app.buttons[id]
            XCTAssertTrue(button.isHittable, id)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(button.frame), id)
        }
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.lifetime = .keepAlways; add(shot)
    }
}

extension UITests {
    func testHistoryCanDismissAfterLayoutChange() {
        let app = XCUIApplication(); app.launch()
        defer { XCUIDevice.shared.orientation = .portrait }
        for orientation: UIDeviceOrientation in [.landscapeLeft, .portrait] {
            app.buttons["History"].tap()
            XCUIDevice.shared.orientation = orientation
            let done = app.buttons["Done"]
            XCTAssertTrue(done.waitForExistence(timeout: 5))
            XCTAssertTrue(done.isHittable)
            done.tap()
            XCTAssertTrue(app.buttons["key_="].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["key_="].isHittable)
            XCTAssertTrue(app.buttons["key_EE"].isHittable)
        }
    }
}

extension UITests {
    func testQuickCalcAndPasteWithoutKeyboard() {
        let app = XCUIApplication(); app.launch()
        app.buttons["key_AC"].tap()
        for key in ["2", "+", "3", "="] { app.buttons["key_" + key].tap() }
        let copy = app.buttons["copyResult"]
        expectation(for: NSPredicate(format: "value == %@", "5"), evaluatedWith: copy)
        waitForExpectations(timeout: 10)
        copy.tap()
        app.buttons["key_AC"].tap()
        app.textViews["expressionEditor"].tap()
        app.textViews["expressionEditor"].press(forDuration: 1.2)
        let paste = app.menuItems["Paste"].exists ? app.menuItems["Paste"] : app.buttons["Paste"]
        XCTAssertTrue(paste.waitForExistence(timeout: 5))
        paste.tap()
        expectation(for: NSPredicate(format: "value == %@", "5"), evaluatedWith: app.textViews["expressionEditor"])
        waitForExpectations(timeout: 5)
        XCTAssertEqual(app.keyboards.count, 0)
        XCTAssertTrue(app.buttons["key_="].isHittable)
        app.buttons["calculationMode"].tap()
        app.buttons["Quick Calc"].tap()
        app.buttons["Example"].tap()
        XCTAssertEqual(app.textFields["powerInput3"].placeholderValue, "6")
        XCTAssertTrue(app.buttons["quickTabs"].isHittable)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.lifetime = .keepAlways; add(attachment)
    }
}

extension UITests {
    func testCustomQuickTabPersists() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Quick Calc"].tap()
        app.buttons["New calculation tab"].tap()
        let name = "Test tab " + String(UUID().uuidString.prefix(6))
        let nameField = app.textFields["tabName"]
        nameField.tap(); nameField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 30) + name)
        let formula = app.textFields["tabFormula"]
        formula.tap(); formula.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 10) + "x*3")
        app.buttons["saveQuickTab"].tap()
        XCTAssertTrue(app.staticTexts["quickAnswer"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts["quickAnswer"].label.trimmingCharacters(in: .whitespaces), "3")
        app.terminate(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Quick Calc"].tap()
        app.buttons["quickTabs"].tap(); app.buttons[name].tap()
        XCTAssertEqual(app.staticTexts["quickAnswer"].label.trimmingCharacters(in: .whitespaces), "3")
    }
}

extension UITests {
    func testPowerKeypadAndGraphing() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Quick Calc"].tap()
        app.buttons["Clear"].tap()
        let voltage = app.textFields["powerInput2"]
        voltage.tap()
        XCTAssertEqual(app.keyboards.count, 0)
        for key in ["1", "2"] { app.buttons["numberPad_" + key].tap() }
        app.textFields["powerInput1"].tap()
        for key in ["0", ".", "5"] { app.buttons["numberPad_" + key].tap() }
        XCTAssertEqual(app.textFields["powerInput3"].placeholderValue, "6")
        XCTAssertTrue(app.buttons["numberPad_Next"].isHittable)
        app.buttons["Tab options"].tap(); app.buttons["Keyboard"].tap()
        app.textFields["powerInput2"].tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 5))
        app.buttons["Tab options"].tap(); app.buttons["Keypad"].tap()
        XCTAssertEqual(app.keyboards.count, 0)
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        let graph = app.otherElements["functionGraph"]
        XCTAssertTrue(graph.waitForExistence(timeout: 5))
        for _ in 0..<12 {
            if app.buttons["Remove function 2"].exists { app.buttons["Remove function 2"].tap() } else { break }
        }
        app.textViews["graphFunction0"].tap(); app.buttons["graphKey_AC"].tap()
        app.buttons["graphKey_Functions"].tap(); app.buttons["sin"].tap()
        for key in ["x", ")", "Plot"] { app.buttons["graphKey_" + key].tap() }
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "1 curves"), evaluatedWith: graph)
        waitForExpectations(timeout: 10)
        app.buttons["graphReset"].tap()
        graph.tap()
        XCTAssertTrue(app.staticTexts["graphPoint0"].waitForExistence(timeout: 5))
        let before = graph.value as? String
        app.buttons["Zoom in"].tap()
        XCTAssertNotEqual(graph.value as? String, before)
        app.buttons["graphReset"].tap()
        XCTAssertEqual(graph.value as? String, before)
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); attachment.lifetime = .keepAlways; add(attachment)
    }
}


extension UITests {
    func testSeriesParallelNetwork() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Series / parallel"].tap()
        let answer = app.staticTexts["networkAnswer"]
        XCTAssertTrue(answer.waitForExistence(timeout: 10))
        XCTAssertEqual(answer.label, "30 Ω")
        app.segmentedControls["networkConnection"].buttons["Parallel"].tap()
        XCTAssertTrue(answer.label.contains("6.66667"))
        app.segmentedControls["networkComponent"].buttons["Capacitor"].tap()
        XCTAssertEqual(answer.label, "30 µF")
        app.buttons["Add component"].tap()
        XCTAssertEqual(answer.label, "40 µF")
        app.buttons["Remove C3"].tap()
        XCTAssertEqual(answer.label, "30 µF")
        app.segmentedControls["networkConnection"].buttons["Series"].tap()
        XCTAssertTrue(answer.label.contains("6.66667"))
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "Series capacitors"; screenshot.lifetime = .keepAlways; add(screenshot)
    }
}


extension UITests {
    func testChangingResultFormatRefreshesWithoutEquals() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Calculator"].tap()
        let format = app.buttons["resultNotation"]
        format.tap(); app.buttons["Exact"].tap()
        app.buttons["key_AC"].tap()
        for key in ["4", "7", "0", "0", "0", "="] { app.buttons["key_" + key].tap() }
        expectation(for: NSPredicate(format: "value == %@", "47000"), evaluatedWith: app.buttons["copyResult"])
        waitForExpectations(timeout: 10)
        let rendered = app.webViews["formattedEquation"]
        for (name, text) in [("Scientific", "4.7 × 10^4"), ("Engineering", "47 × 10^3"), ("Engineering (SI symbols)", "47 k"), ("Decimal", "47000")] {
            format.tap(); app.buttons[name].tap()
            expectation(for: NSPredicate(format: "label ENDSWITH %@", "equals " + text), evaluatedWith: rendered)
            waitForExpectations(timeout: 10)
            if name == "Engineering (SI symbols)" {
                let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                attachment.name = "Live format change"; attachment.lifetime = .keepAlways; add(attachment)
            }
        }
    }
}

extension UITests {
    func testGraphAxesSliderAndModifiedKeypad() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        app.buttons["graphAxes"].tap()
        for (index, value) in ["-5", "5", "-5", "5"].enumerated() {
            let field = app.textFields["graphAxis\(index)"]
            field.tap(); field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20) + value)
        }
        let liveAxes = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); liveAxes.name = "Live axes popup"; liveAxes.lifetime = .keepAlways; add(liveAxes)
        app.buttons["applyGraphAxes"].tap()
        let graph = app.otherElements["functionGraph"]
        XCTAssertTrue(graph.waitForExistence(timeout: 5))
        XCTAssertTrue((graph.value as? String ?? "").contains("x from -5.0 to 5.0; y from -5.0 to 5.0"), graph.value as? String ?? "missing ranges")
        if app.buttons["Remove slider a"].exists { app.buttons["Remove slider a"].tap() }
        let field = app.textViews["graphFunction0"]
        field.tap()
        XCTAssertEqual(app.keyboards.count, 0)
        app.buttons["graphKey_AC"].tap()
        app.buttons["graphKey_Vars"].tap(); app.buttons["a"].tap()
        let startKey = app.buttons["graphKey_sin"], endKey = app.buttons["graphKey_Plot"]
        let bounds = app.windows.firstMatch.frame
        if bounds.width < 620 { XCTAssertGreaterThan(endKey.frame.maxY-startKey.frame.minY, bounds.height*0.38) }
        else { XCTAssertGreaterThan(endKey.frame.maxX-startKey.frame.minX, bounds.width*0.38) }
        let keypadShot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); keypadShot.name = "Half-screen graph keypad"; keypadShot.lifetime = .keepAlways; add(keypadShot)
        for key in ["×", "x", "Plot"] { app.buttons["graphKey_" + key].tap() }
        XCTAssertEqual(field.value as? String, "a*x")
        XCTAssertTrue(app.sliders["graphSlider_a"].waitForExistence(timeout: 5))
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "1 curves"), evaluatedWith: graph)
        waitForExpectations(timeout: 10)
        graph.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.5)).tap()
        let point = app.staticTexts["graphPoint0"]
        XCTAssertTrue(point.waitForExistence(timeout: 5))
        let before = point.label
        let inspectedX = Double(before.dropFirst().split(separator: ",")[0]) ?? .nan
        XCTAssertEqual(inspectedX, 2.5, accuracy: 0.05)
        app.sliders["graphSlider_a"].adjust(toNormalizedSliderPosition: 0.8)
        XCTAssertNotEqual(point.label, before)
        app.terminate(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        XCTAssertTrue(app.sliders["graphSlider_a"].waitForExistence(timeout: 5))
        XCTAssertTrue((app.otherElements["functionGraph"].value as? String ?? "").contains("x from -5.0 to 5.0"))
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); screenshot.lifetime = .keepAlways; add(screenshot)
    }
}

extension UITests {
    func testGraphEqualsDefinitionsAndListCurves() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        for _ in 0..<12 {
            if app.buttons["Remove function 2"].exists { app.buttons["Remove function 2"].tap() }
            else { break }
        }
        let helper = app.textViews["graphFunction0"]
        helper.tap(); app.buttons["graphKey_AC"].tap()
        app.buttons["graphKey_Vars"].tap(); app.buttons["M"].tap()
        for key in ["=", "2", "Plot"] { app.buttons["graphKey_" + key].tap() }
        XCTAssertEqual(helper.value as? String, "M=2")
        app.buttons["Add graph function"].tap()
        let output = app.textViews["graphFunction1"]
        output.tap(); app.buttons["graphKey_AC"].tap()
        app.buttons["graphKey_Vars"].tap(); app.buttons["M"].tap()
        for key in ["×", "x", "Plot"] { app.buttons["graphKey_" + key].tap() }
        let graph = app.otherElements["functionGraph"]
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "1 curves"), evaluatedWith: graph)
        waitForExpectations(timeout: 10)
        helper.tap(); app.buttons["graphKey_AC"].tap()
        app.buttons["Use graph keyboard"].tap()
        helper.typeText("M=[1u,10u,30u,60u]\n")
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "4 curves"), evaluatedWith: graph)
        waitForExpectations(timeout: 10)
        XCTAssertFalse(app.sliders["graphSlider_M"].exists)
        app.buttons["graphAxes"].tap()
        for (index, value) in [(2, "-0.001"), (3, "0.001")] {
            let field = app.textFields["graphAxis\(index)"]
            field.tap(); field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20)+value)
        }
        app.buttons["applyGraphAxes"].tap()
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.name = "Four engineering-value curves"; shot.lifetime = .keepAlways; add(shot)
        app.terminate(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        expectation(for: NSPredicate(format: "value BEGINSWITH %@", "4 curves"), evaluatedWith: app.otherElements["functionGraph"])
        waitForExpectations(timeout: 10)
    }
}


extension UITests {
    func testGraphBracketLongPress() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        let expression = app.textViews["graphFunction0"]
        expression.tap(); app.buttons["graphKey_AC"].tap()
        app.buttons["graphKey_("].tap(); app.buttons["graphKey_)"].tap()
        XCTAssertEqual(expression.value as? String, "()")
        app.buttons["graphKey_AC"].tap()
        app.buttons["graphKey_("].press(forDuration: 0.6)
        app.buttons["graphKey_1"].tap()
        app.buttons["graphKey_)"].press(forDuration: 0.6)
        XCTAssertEqual(expression.value as? String, "[1]")
    }
}


extension UITests {
    func testGraphListKeypadAndVariablePicker() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        if !app.textViews["graphFunction0"].waitForExistence(timeout: 5) {
            app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        }
        let expression = app.textViews["graphFunction0"]
        expression.tap(); app.buttons["graphKey_AC"].tap()
        app.buttons["graphKey_Vars"].tap(); app.buttons["C"].tap()
        app.buttons["graphKey_="].tap()
        app.buttons["graphKey_("].press(forDuration: 0.6)
        XCTAssertFalse(app.buttons["graphKey_u"].exists)
        for key in ["1", "EE", "−", "6", ",", "1", "0", "EE", "−", "6"] { app.buttons["graphKey_" + key].tap() }
        app.buttons["graphKey_)"].press(forDuration: 0.6)
        XCTAssertEqual(expression.value as? String, "C=[1e-6,10e-6]")
        app.buttons["graphKey_Vars"].tap()
        XCTAssertTrue(app.buttons["C"].exists)
        XCTAssertEqual(app.buttons["C"].value as? String, "= [1e-6,10e-6]")
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.name = "Graph variable picker"; shot.lifetime = .keepAlways; add(shot)
        app.buttons["Letters"].tap(); app.buttons["ABC"].tap()
        app.buttons["R"].tap()
        XCTAssertEqual(expression.value as? String, "C=[1e-6,10e-6]R")
        app.buttons["graphKey_AC"].tap()
        app.buttons["graphKey_Functions"].tap(); app.buttons["sin"].tap()
        for key in ["x", ")"] { app.buttons["graphKey_" + key].tap() }
        XCTAssertEqual(expression.value as? String, "sin(x)")
        let keypad = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); keypad.name = "Refined graph keypad"; keypad.lifetime = .keepAlways; add(keypad)
    }
}


extension UITests {
    func testGraphJPEGShareAndLegend() {
        let app = XCUIApplication(); app.launch()
        let pendingPhotoPermission = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Clockwork Calc", "add photos")).firstMatch
        if pendingPhotoPermission.exists { pendingPhotoPermission.buttons["Allow"].tap() }
        if app.buttons["header.closeButton"].exists { app.buttons["header.closeButton"].tap() }
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        if !app.textViews["graphFunction0"].waitForExistence(timeout: 5) {
            app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        }
        let first = app.textViews["graphFunction0"]
        if first.value as? String != "y=C*x" {
            first.tap(); app.buttons["graphKey_AC"].tap(); app.buttons["Use graph keyboard"].tap()
            first.typeText("y=C*x\n")
        }
        if !app.textViews["graphFunction1"].exists { app.buttons["Add graph function"].tap() }
        let second = app.textViews["graphFunction1"]
        if second.value as? String != "C=[1u,10u,30u,60u]" {
            second.tap(); app.buttons["graphKey_AC"].tap(); app.buttons["Use graph keyboard"].tap()
            second.typeText("C=[1u,10u,30u,60u]\n")
        }
        app.buttons["graphAxes"].tap()
        for (index, value) in [(0, "0"), (1, "10"), (2, "0"), (3, "0.0006")] {
            let field = app.textFields["graphAxis\(index)"]
            field.tap(); field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 20)+value)
        }
        app.buttons["applyGraphAxes"].tap()
        let legend = app.scrollViews["graphLegend"]
        XCTAssertTrue(legend.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["C=60 µ"].exists)
        let plot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); plot.name = "On-plot sweep legend"; plot.lifetime = .keepAlways; add(plot)
        let export = app.buttons["exportGraphJPEG"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export)
        waitForExpectations(timeout: 5)
        export.tap()
        app.descendants(matching: .any).matching(identifier: "graphPrintExport").firstMatch.tap()
        export.tap(); app.buttons["shareGraphJPEG"].tap()
        let file = app.otherElements.matching(NSPredicate(format: "label CONTAINS %@", "Clockwork-Calc-Plot-")).firstMatch
        XCTAssertTrue(file.waitForExistence(timeout: 10))
        XCTAssertTrue(app.cells["Save to Files"].exists)
        XCTAssertTrue(app.otherElements.matching(NSPredicate(format: "label BEGINSWITH %@", "JPEG Image")).firstMatch.exists)
        let share = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); share.name = "JPEG share sheet"; share.lifetime = .keepAlways; add(share)
        app.buttons["header.closeButton"].tap()
        XCTAssertTrue(app.buttons["exportGraphJPEG"].waitForExistence(timeout: 5))
        app.buttons["exportGraphJPEG"].tap(); app.buttons["saveGraphToPhotos"].tap()
        let permission = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if permission.waitForExistence(timeout: 3) {
            let allow = permission.buttons.matching(NSPredicate(format: "label == %@ OR label == %@ OR label == %@", "Allow", "Allow Photos to Be Added", "Allow Access to Add Photos")).firstMatch
            XCTAssertTrue(allow.waitForExistence(timeout: 3)); allow.tap()
        }
        XCTAssertTrue(app.alerts["Saved to Photos"].waitForExistence(timeout: 10), app.alerts.debugDescription)
        let saved = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); saved.name = "Saved plot to Photos"; saved.lifetime = .keepAlways; add(saved)
        app.alerts["Saved to Photos"].buttons["OK"].tap()
    }
}


extension UITests {
    func testX3PresetAndSaveToPhotos() {
        let app = XCUIApplication()
        app.resetAuthorizationStatus(for: .photos)
        let monitor = addUIInterruptionMonitor(withDescription: "Add plot to Photos") { alert in
            if alert.label.contains("Clockwork Calc"), alert.buttons["Allow"].exists { alert.buttons["Allow"].tap(); return true }
            return false
        }
        defer { removeUIInterruptionMonitor(monitor) }
        app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        if !app.otherElements["functionGraph"].waitForExistence(timeout: 5) {
            app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        }
        let export = app.buttons["exportGraphJPEG"]
        expectation(for: NSPredicate(format: "enabled == true"), evaluatedWith: export); waitForExpectations(timeout: 5)
        export.tap(); app.buttons["graphAdvancedExport"].tap()
        app.descendants(matching: .any).matching(identifier: "graphX3Export").firstMatch.tap()
        export.tap(); app.buttons["saveGraphToPhotos"].tap()
        let permission = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.matching(NSPredicate(format: "label CONTAINS %@", "Clockwork Calc")).firstMatch
        if permission.waitForExistence(timeout: 5) { permission.buttons["Allow"].tap() }
        XCTAssertTrue(app.alerts["Saved to Photos"].waitForExistence(timeout: 10), app.debugDescription)
        let saved = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); saved.name = "X3 plot saved to Photos"; saved.lifetime = .keepAlways; add(saved)
        app.alerts["Saved to Photos"].buttons["OK"].tap()
    }
}

extension UITests {
    func testCASPlainEquationControls() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["CAS"].tap()
        app.segmentedControls["casAction"].buttons["Solve"].tap()
        XCTAssertTrue(app.buttons["casCalculate"].exists)
        app.buttons["key_AC"].tap()
        app.buttons["key_2"].tap(); app.buttons["key_×"].tap(); app.buttons["key_x"].tap()
        app.buttons["key_+"].tap(); app.buttons["key_3"].tap()
        app.buttons["key_="].tap(); app.buttons["key_9"].tap()
        XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "2*x+3=9")
        app.buttons["casCalculate"].tap()
        XCTAssertTrue(app.buttons["copyResult"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts["calculationError"].exists)
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = "CAS equation solver"; shot.lifetime = .keepAlways; add(shot)
    }
}

extension UITests {
    func testCASVariableKeyAndOperatorColumn() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["CAS"].tap()
        app.buttons["key_AC"].tap()
        let equals = app.buttons["key_="]
        var previousY = CGFloat.zero
        for key in ["÷", "×", "−", "+", "="] {
            let frame = app.buttons["key_\(key)"].frame
            XCTAssertEqual(frame.midX, equals.frame.midX, accuracy: 1)
            XCTAssertGreaterThan(frame.midY, previousY); previousY = frame.midY
        }
        let variable = app.buttons["key_x"]
        variable.press(forDuration: 1)
        app.buttons["casVariable_y"].tap()
        XCTAssertEqual(variable.label, "y")
        variable.tap()
        XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "y")
        variable.press(forDuration: 1); app.buttons["casVariable_x"].tap()
    }
}

extension UITests {
    func testSaveAndReuseAnswerVariable() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Calculator"].tap()
        app.buttons["key_AC"].tap()
        app.buttons["key_2"].tap(); app.buttons["key_+"].tap(); app.buttons["key_3"].tap(); app.buttons["key_="].tap()
        XCTAssertTrue(app.buttons["saveAnswer"].waitForExistence(timeout: 5))
        app.buttons["saveAnswer"].tap()
        XCTAssertTrue(app.textViews["expressionEditor"].isHittable)
        XCTAssertTrue(app.buttons["key_7"].isHittable)
        app.buttons["storeAnswer"].tap()
        XCTAssertTrue(app.buttons["useVariable_x"].waitForExistence(timeout: 5))
        app.buttons["useVariable_x"].tap()
        XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "x")
        app.buttons["key_×"].tap(); app.buttons["key_2"].tap(); app.buttons["key_="].tap()
        XCTAssertTrue(app.buttons["copyResult"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["copyResult"].value as? String, "10")
        app.buttons["key_7"].tap()
        XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "7")
        XCTAssertEqual(app.buttons["copyResult"].value as? String, "10")
        app.buttons["key_="].tap()
        XCTAssertTrue(app.buttons["copyResult"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["copyResult"].value as? String, "7")
    }
}

extension UITests {
    func testEditingCalculatedExpressionKeepsOriginal() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Calculator"].tap()
        app.buttons["key_AC"].tap()
        app.buttons["key_4"].tap(); app.buttons["key_+"].tap(); app.buttons["key_5"].tap(); app.buttons["key_="].tap()
        XCTAssertTrue(app.buttons["copyResult"].waitForExistence(timeout: 5))
        let editor = app.textViews["expressionEditor"]
        editor.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.35)).tap()
        app.buttons["key_^"].tap(); app.buttons["key_0"].tap(); app.buttons["key_."].tap(); app.buttons["key_5"].tap()
        XCTAssertEqual(editor.value as? String, "4+5^0.5")
        XCTAssertEqual(app.buttons["copyResult"].value as? String, "9")
        // Tap again while the editor is already focused, after another calculation.
        app.buttons["key_="].tap()
        XCTAssertTrue(app.buttons["copyResult"].waitForExistence(timeout: 5))
        editor.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.35)).tap(); app.buttons["key_+"].tap(); app.buttons["key_2"].tap()
        XCTAssertEqual(editor.value as? String, "4+5^0.5+2")
    }
}

extension UITests {
    func testGraphDisplayEditingValidationAndVisibility() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        app.buttons["graphReset"].tap()
        let preview = app.buttons["graphFunction0"]
        XCTAssertTrue(preview.waitForExistence(timeout: 5)); preview.tap()
        let editor = app.textViews["graphFunction0"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        app.buttons["graphKey_AC"].tap()
        for key in ["(","x","+","1",")","÷","(","x","^","2","+","1",")"] { app.buttons["graphKey_"+key].tap() }
        app.buttons["graphKey_Plot"].tap()
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        XCTAssertFalse(editor.exists)
        XCTAssertTrue(app.staticTexts["Valid"].firstMatch.waitForExistence(timeout: 5))
        let display = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); display.name = "Formatted graph equation"; display.lifetime = .keepAlways; add(display)
        app.buttons["Hide equation 1"].tap()
        XCTAssertTrue(app.buttons["Show equation 1"].exists)
        app.buttons["Show equation 1"].tap()
        preview.tap(); app.buttons["graphKey_AC"].tap(); app.buttons["graphKey_("].tap(); app.buttons["graphKey_Plot"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Invalid:")).firstMatch.waitForExistence(timeout: 5))
        preview.tap(); app.buttons["graphKey_AC"].tap(); app.buttons["graphKey_x"].tap(); app.buttons["graphKey_Plot"].tap()
        app.buttons["graphAxes"].tap()
        let xLock = app.buttons["graphAxisLockX"]
        let yLock = app.buttons["graphAxisLockY"]
        XCTAssertTrue(xLock.waitForExistence(timeout: 5))
        XCTAssertTrue(yLock.exists)
        let initialX = xLock.value as? String
        let initialY = yLock.value as? String
        xLock.tap()
        XCTAssertEqual(xLock.value as? String, initialX == "Locked" ? "Unlocked" : "Locked")
        XCTAssertEqual(yLock.value as? String, initialY)
        yLock.tap()
        XCTAssertEqual(yLock.value as? String, initialY == "Locked" ? "Unlocked" : "Locked")
        xLock.tap(); yLock.tap()
        XCTAssertEqual(xLock.value as? String, initialX)
        XCTAssertEqual(yLock.value as? String, initialY)
        XCTAssertFalse(app.switches["Lock X"].exists)
        XCTAssertTrue(app.textFields["graphMarkers"].exists)
        let axes = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); axes.name = "Graph axes and markers"; axes.lifetime = .keepAlways; add(axes)
        app.buttons["applyGraphAxes"].tap()
        app.buttons["Options for equation 1"].tap()
        let input = app.textFields["Independent variable"]
        XCTAssertTrue(input.waitForExistence(timeout: 5))
        input.tap(); input.typeText(XCUIKeyboardKey.delete.rawValue + "t")
        let output = app.textFields["Dependent variable"]
        output.tap(); output.typeText(XCUIKeyboardKey.delete.rawValue + "V")
        app.buttons["Save"].tap()
        XCTAssertTrue(app.staticTexts["t → V"].waitForExistence(timeout: 5))
        preview.tap()
        XCTAssertEqual(editor.value as? String, "t")
        app.buttons["graphKey_Plot"].tap()
    }
}

#if CLOCKWORK_X3_EXPANSION
extension UITests {
    func testX3AdvancedPrintPreview() {
        let app = XCUIApplication(); app.launch()
        app.buttons["calculationMode"].tap(); app.buttons["Graphing"].tap()
        app.buttons["graphReset"].tap()
        app.buttons["graphFunction0"].tap()
        app.buttons["graphKey_AC"].tap(); app.buttons["graphKey_x"].tap(); app.buttons["graphKey_Plot"].tap()
        let export = app.buttons["exportGraphJPEG"]
        XCTAssertTrue(export.waitForExistence(timeout: 5))
        export.tap(); app.buttons["graphAdvancedExport"].tap()
        app.buttons["printGraphX3"].tap()
        XCTAssertTrue(app.staticTexts["Experimental X3 printing"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Scan to connect your X3"].exists)
        XCTAssertTrue(app.buttons["x3PrintPlot"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["x3PrintPlot"].isEnabled)
        let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screenshot.name = "X3 direct print preview"; screenshot.lifetime = .keepAlways; add(screenshot)
        app.buttons["Done"].tap()
    }
}

#endif

extension UITests {
    private func freshAuditApp() -> XCUIApplication {
        let app = XCUIApplication(); app.launchArguments = ["--ui-testing-reset"]; app.launch()
        XCTAssertTrue(app.buttons["calculationMode"].waitForExistence(timeout: 10))
        return app
    }
    private func chooseMode(_ name: String, in app: XCUIApplication) {
        app.buttons["calculationMode"].tap(); app.buttons[name].tap()
    }
    private func auditShot(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); shot.name = name; shot.lifetime = .keepAlways; add(shot)
    }
    func testCASSystemUsingOnlyKeypad() {
        let app = freshAuditApp()
        chooseMode("CAS", in: app)
        for key in ["x", "+", "y", "=", "3", ";", "x", "−", "y", "=", "1"] {
            app.buttons["key_"+key].tap()
        }
        XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "x+y=3")
        XCTAssertEqual(app.textViews["casEquation_1"].value as? String, "x-y=1")
        // The picker is compact; its text field and choices live in a popover.
        app.scrollViews["resultScroll"].swipeDown()
        app.buttons["casVariablePicker"].tap()
        XCTAssertEqual(app.textFields["casVariables"].value as? String, "x, y")
        app.buttons["casSolveFor_y"].tap()
        XCTAssertEqual(app.textFields["casVariables"].value as? String, "x")
        app.buttons["casAutoVariables"].tap()
        XCTAssertEqual(app.textFields["casVariables"].value as? String, "x, y")
        app.buttons["casVariablesDone"].tap()
        XCTAssertTrue(app.buttons["key_z"].isHittable)
        for key in ["[", "]", ",", "abc", "ƒ", "Run", "⌫"] { XCTAssertTrue(app.buttons["key_"+key].isHittable) }
        app.buttons["key_Run"].tap()
        let result = app.buttons["copyResult"]
        XCTAssertTrue(result.waitForExistence(timeout: 10))
        XCTAssertEqual(result.value as? String, "[{x => 2, y => 1}]")
        let renderedResult = app.webViews["formattedEquation"]
        XCTAssertTrue(renderedResult.waitForExistence(timeout: 10))
        XCTAssertTrue(renderedResult.isHittable, "Solving should bring the answer into view")
        auditShot("CAS keypad system solution")
        app.buttons["key_AC"].tap()
        for key in ["x", "+", "y", "+", "z", "=", "6", ";", "x", "−", "y", "=", "0", ";", "y", "−", "z", "=", "0", "Run"] {
            app.buttons["key_"+key].tap()
        }
        XCTAssertTrue(result.waitForExistence(timeout: 10))
        XCTAssertEqual(result.value as? String, "[{x => 2, y => 2, z => 2}]")
        auditShot("CAS three-variable system")
    }
    func testCASEquationBoxesEditAndDelete() {
        let app = freshAuditApp()
        chooseMode("CAS", in: app)
        for key in ["x", "+", "y", "=", "3", ";", "x", "−", "y", "=", "1"] { app.buttons["key_"+key].tap() }
        let scroll = app.scrollViews["resultScroll"]
        scroll.swipeDown()
        let first = app.textViews["expressionEditor"]
        first.tap()
        app.buttons["key_2"].tap()
        XCTAssertTrue((first.value as? String ?? "").contains("2"))
        XCTAssertEqual(app.textViews["casEquation_1"].value as? String, "x-y=1")
        scroll.swipeDown()
        auditShot("CAS separate equation boxes")
        app.buttons["casDeleteEquation_0"].tap()
        XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "x-y=1")
        XCTAssertFalse(app.textViews["casEquation_1"].exists)
        app.buttons["key_⌫"].tap()
        app.buttons["key_2"].tap()
        XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "x-y=2")
        app.buttons["casDeleteEquation_0"].tap()
        XCTAssertTrue(app.textViews["expressionEditor"].exists)
        app.buttons["key_x"].tap()
        XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "x")
        auditShot("CAS editable equation boxes")
    }
    func testSavedVariableLabelUpdatesFormatWithNoCurrentResult() {
        let app = freshAuditApp()
        for key in ["1", "÷", "2", "="] { app.buttons["key_"+key].tap() }
        XCTAssertTrue(app.buttons["saveAnswer"].waitForExistence(timeout: 5))
        app.buttons["saveAnswer"].tap(); app.buttons["storeAnswer"].tap()
        let variable = app.buttons["useVariable_x"]
        XCTAssertTrue(variable.waitForExistence(timeout: 5))
        XCTAssertEqual(variable.label, "x = 1/2")
        app.buttons["key_AC"].tap()
        XCTAssertFalse(app.buttons["copyResult"].exists)
        app.buttons["resultNotation"].tap(); app.buttons["Engineering (SI symbols)"].tap()
        expectation(for: NSPredicate(format: "label == %@", "x = 500 m"), evaluatedWith: variable)
        waitForExpectations(timeout: 5)
        app.buttons["resultNotation"].tap(); app.buttons["Exact"].tap()
        XCTAssertEqual(variable.label, "x = 1/2")
        variable.tap(); app.buttons["key_="].tap()
        XCTAssertTrue(app.buttons["copyResult"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["copyResult"].value as? String, "1/2")
    }
    func testAllModesSharedVariableJourney() {
        let app = freshAuditApp()
        for key in ["1","2","="] { app.buttons["key_"+key].tap() }
        XCTAssertTrue(app.buttons["copyResult"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["copyResult"].value as? String, "12")
        app.buttons["saveAnswer"].tap()
        let name = app.textFields["storedVariableName"]
        name.tap(); name.typeText(XCUIKeyboardKey.delete.rawValue + "gain")
        app.buttons["storeAnswer"].tap(); app.buttons["Hide variables"].tap()
        chooseMode("CAS", in: app)
        app.buttons["key_AC"].tap()
        for key in ["2","x","+","2","6","=","1","0","0"] { app.buttons["key_"+key].tap() }
        XCTAssertTrue(app.segmentedControls["casAction"].buttons["Solve"].isSelected)
        app.buttons["casCalculate"].tap()
        let copy = app.buttons["copyResult"]
        XCTAssertTrue(copy.waitForExistence(timeout: 10)); XCTAssertEqual(copy.value as? String, "{37}")
        auditShot("CAS automatic equation solve")
        app.buttons["key_AC"].tap(); app.segmentedControls["casAction"].buttons["Evaluate"].tap()
        app.buttons["storedVariables"].tap(); app.buttons["useVariable_gain"].tap(); app.buttons["Hide variables"].tap()
        app.buttons["key_+"].tap(); app.buttons["key_1"].tap(); app.buttons["casCalculate"].tap()
        XCTAssertTrue(copy.waitForExistence(timeout: 10)); XCTAssertEqual(copy.value as? String, "13")
        chooseMode("Unit converter", in: app)
        app.buttons["sharedVariables"].tap(); app.buttons["sharedInsert_gain"].tap()
        XCTAssertEqual(app.staticTexts["conversionResult"].label, "1,200")
        XCTAssertTrue(app.buttons["convertKey_Copy"].isHittable)
        auditShot("Converter shared value")
        chooseMode("Programmer", in: app)
        app.buttons["sharedVariables"].tap(); app.buttons["sharedInsert_gain"].tap()
        XCTAssertEqual(app.buttons["base_16"].value as? String, "C")
        app.buttons["programKey_+"].tap(); app.buttons["programKey_3"].tap(); app.buttons["programKey_="].tap()
        XCTAssertEqual(app.buttons["base_10"].value as? String, "15")
        auditShot("Programmer shared integer")
        chooseMode("Quick Calc", in: app)
        app.textFields["powerInput2"].tap()
        app.buttons["sharedVariables"].tap(); app.buttons["sharedInsert_gain"].tap()
        app.textFields["powerInput1"].tap()
        for key in ["0",".","5"] { app.buttons["numberPad_"+key].tap() }
        XCTAssertEqual(app.textFields["powerInput3"].placeholderValue, "6")
        XCTAssertTrue(app.buttons["numberPad_Next"].isHittable)
        auditShot("Quick Calc shared power input")
        chooseMode("Series / parallel", in: app)
        app.buttons["sharedVariables"].firstMatch.tap(); app.buttons["sharedInsert_gain"].tap()
        XCTAssertEqual(app.staticTexts["networkAnswer"].label, "32 Ω")
        app.segmentedControls["networkConnection"].buttons["Parallel"].tap()
        XCTAssertEqual(app.staticTexts["networkAnswer"].label, "7.5 Ω")
        auditShot("Component network shared value")
        // Example selection must also leave the current mode and display its result.
        app.buttons["Examples"].tap(); app.buttons["Matrix inverse"].tap()
        XCTAssertTrue(copy.waitForExistence(timeout: 10)); XCTAssertTrue((copy.value as? String ?? "").contains("matrix"))
        auditShot("CAS matrix result from another mode")
        app.buttons["Examples"].tap(); app.buttons["Definite integral"].tap()
        expectation(for: NSPredicate(format: "value == %@", "1/3"), evaluatedWith: copy); waitForExpectations(timeout: 10)
        app.buttons["Examples"].tap(); app.buttons["Linear system"].tap()
        XCTAssertTrue(copy.waitForExistence(timeout: 10)); XCTAssertEqual(copy.value as? String, "[{x => 2, y => 1}]")
        auditShot("CAS system solution")
        app.terminate(); app.launchArguments = []; app.launch()
        chooseMode("Calculator", in: app)
        app.buttons["storedVariables"].tap()
        XCTAssertTrue(app.buttons["useVariable_gain"].exists)
    }
    func testGraphTransferGreekAndSecondEditor() {
        let app = freshAuditApp()
        app.buttons["Show keyboard"].tap()
        let editor = app.textViews["expressionEditor"]
        editor.tap(); editor.typeText("y=α_1*x+C₂")
        app.buttons["Hide keyboard"].tap()
        app.buttons["sendToGraph"].tap(); app.buttons["Graph expression"].tap()
        app.buttons["confirmGraphTransfer"].tap()
        let transferred = app.textViews["graphFunction1"]
        XCTAssertTrue(transferred.waitForExistence(timeout: 5)); XCTAssertTrue(transferred.isHittable)
        XCTAssertTrue(app.buttons["graphKey_Plot"].isHittable)
        XCTAssertFalse(app.buttons["graphFunction0"].exists)
        auditShot("Transferred Greek subscript equation editor")
        app.buttons["graphKey_Plot"].tap()
        let preview = app.buttons["graphFunction1"]
        if !preview.isHittable { app.swipeUp() }
        XCTAssertTrue(preview.waitForExistence(timeout: 5))
        preview.tap()
        XCTAssertTrue(transferred.isHittable)
        app.buttons["graphKey_Vars"].tap()
        let custom = app.textFields["graphCustomVariable"]
        custom.tap(); custom.typeText("β_2")
        app.buttons["insertGraphVariable"].tap()
        XCTAssertTrue((transferred.value as? String ?? "").contains("β_2"))
        app.buttons["graphKey_AC"].tap()
        for key in ["x","^","2","Plot"] { app.buttons["graphKey_"+key].tap() }
        app.buttons["graphAxes"].tap()
        let lock = app.buttons["graphAxisLockX"]
        lock.tap(); XCTAssertEqual(lock.value as? String, "Locked")
        lock.tap(); XCTAssertEqual(lock.value as? String, "Unlocked")
        app.buttons["applyGraphAxes"].tap()
        auditShot("Graph transfer and axis controls")
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        if !app.buttons["graphFunction1"].isHittable { app.swipeUp() }
        app.buttons["graphFunction1"].tap()
        XCTAssertTrue(transferred.isHittable); XCTAssertTrue(app.windows.firstMatch.frame.contains(transferred.frame)); XCTAssertTrue(app.buttons["graphKey_Plot"].isHittable)
        auditShot("Landscape second graph editor")
    }
}

extension UITests {
    func testWorkspaceDockingAndAllModeKeypads() {
        let app = freshAuditApp()
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        let position = app.buttons["keypadPosition"]
        if !position.waitForExistence(timeout: 3) { XCUIDevice.shared.orientation = .portrait }
        let wideOrientation = XCUIDevice.shared.orientation
        XCTAssertTrue(position.waitForExistence(timeout: 10))
        position.tap(); app.buttons["Keypad on left"].tap()
        let editor = app.textViews["expressionEditor"]
        XCTAssertLessThan(app.buttons["key_7"].frame.midX, editor.frame.midX)
        let handle = app.otherElements["keypadDragHandle"]
        let start = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let travel = abs(editor.frame.midX - app.otherElements["workspaceKeypad"].frame.midX)
        start.press(forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: travel * 0.2, dy: 0)))
        XCTAssertLessThan(app.buttons["key_7"].frame.midX, editor.frame.midX, "Releasing before halfway returns to the original side")
        start.press(forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: travel, dy: 0)))
        XCTAssertGreaterThan(app.buttons["key_7"].frame.midX, editor.frame.midX)
        XCTAssertGreaterThan(handle.frame.minY, app.buttons["key_="].frame.maxY)
        auditShot("Landscape keypad docked right")
        for (mode, firstKey, lastKey) in [("CAS", "key_x", "key_="), ("Unit converter", "convertKey_7", "convertKey_Copy"), ("Programmer", "programKey_Bits", "programKey_="), ("Quick Calc", "numberPad_7", "numberPad_Next"), ("Series / parallel", "numberPad_7", "numberPad_Next")] {
            chooseMode(mode, in: app)
            let first = app.buttons[firstKey], last = app.buttons[lastKey]
            XCTAssertTrue(first.isHittable, mode); XCTAssertTrue(last.isHittable, mode)
            XCTAssertGreaterThan(last.frame.maxY - first.frame.minY, app.windows.firstMatch.frame.height * 0.55, mode)
            auditShot(mode + " shared landscape keypad")
        }
        chooseMode("Calculator", in: app)
        XCUIDevice.shared.orientation = wideOrientation == .portrait ? .landscapeLeft : .portrait
        XCTAssertTrue(app.buttons["key_="].isHittable)
        XCTAssertGreaterThan(app.buttons["key_7"].frame.minY, editor.frame.maxY)
        XCTAssertFalse(app.buttons["keypadPosition"].exists)
        auditShot("Portrait keypad below display")
    }
    func testCASIncompleteInputAndRecovery() {
        let app = freshAuditApp()
        chooseMode("CAS", in: app)
        for key in ["5", "+"] { app.buttons["key_" + key].tap() }
        app.buttons["casCalculate"].tap()
        let error = app.staticTexts["calculationError"]
        XCTAssertTrue(error.waitForExistence(timeout: 10))
        XCTAssertTrue(error.label.contains("Incomplete expression"), error.label)
        app.buttons["key_2"].tap(); app.buttons["casCalculate"].tap()
        XCTAssertTrue(app.buttons["copyResult"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons["copyResult"].value as? String, "7")
        auditShot("CAS corrected input")
    }
}


extension UITests {
    func testGraphDisplayLayoutsAndAnimatedEditor() {
        let app = freshAuditApp()
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        chooseMode("Graphing", in: app)
        let graph = app.otherElements["functionGraph"]
        let equation = app.buttons["graphFunction0"]
        XCTAssertTrue(equation.waitForExistence(timeout: 10))
        XCTAssertLessThan(graph.frame.midX, equation.frame.midX)
        auditShot("Graph default plot left")
        let variables = app.buttons["sharedVariables"]
        XCTAssertGreaterThan(variables.frame.midX, graph.frame.midX, "Variables belongs in the equations pane")
        let equationsHandle = app.otherElements["equationsDragHandle"]
        XCTAssertTrue(equationsHandle.isHittable)
        var equationGrip = equationsHandle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        equationGrip.press(forDuration: 0, thenDragTo: equationGrip.withOffset(CGVector(dx: -300, dy: 0)))
        XCTAssertGreaterThan(graph.frame.midX, equation.frame.midX)
        equationGrip = equationsHandle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        equationGrip.press(forDuration: 0, thenDragTo: equationGrip.withOffset(CGVector(dx: 300, dy: 0)))
        XCTAssertLessThan(graph.frame.midX, equation.frame.midX)
        XCTAssertFalse(app.buttons["graphLayout"].exists)
        let handle = app.otherElements["graphDragHandle"]
        var grip = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        grip.press(forDuration: 0, thenDragTo: grip.withOffset(CGVector(dx: 220, dy: 0)))
        XCTAssertGreaterThan(graph.frame.midX, equation.frame.midX)
        grip = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        grip.press(forDuration: 0, thenDragTo: grip.withOffset(CGVector(dx: 0, dy: -180)))
        XCTAssertLessThan(graph.frame.midY, equation.frame.midY)
        grip = handle.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        grip.press(forDuration: 0, thenDragTo: grip.withOffset(CGVector(dx: -220, dy: 0)))
        equation.tap()
        let editor = app.textViews["graphFunction0"]
        XCTAssertTrue(editor.isHittable)
        let settled = NSPredicate { _, _ in editor.frame.midY > graph.frame.maxY }
        expectation(for: settled, evaluatedWith: app)
        waitForExpectations(timeout: 3)
        let keypad = app.otherElements["workspaceKeypad"]
        XCTAssertGreaterThan(keypad.frame.width, app.windows.firstMatch.frame.width * 0.35)
        XCTAssertTrue(app.buttons["graphKey_Plot"].isHittable)
        auditShot("Graph editor below plot with half-screen keypad")
        app.buttons["graphKey_Plot"].tap()
        XCTAssertFalse(app.buttons["graphKey_Plot"].exists)
        XCTAssertLessThan(graph.frame.midX, equation.frame.midX)
        app.buttons["graphFullScreen"].tap()
        // The command may interrupt the shared pane/key morph. Assert the
        // settled fullscreen state instead of its first accessibility frame.
        expectation(for: NSPredicate { _, _ in
            !equation.exists && graph.frame.width > app.windows.firstMatch.frame.width * 0.75
        }, evaluatedWith: app)
        waitForExpectations(timeout: 3)
        XCTAssertFalse(equation.exists)
        XCTAssertGreaterThan(graph.frame.width, app.windows.firstMatch.frame.width * 0.75)
        auditShot("Full-screen plot")
        app.buttons["graphFullScreen"].tap()
        XCTAssertTrue(equation.isHittable)
        XCTAssertLessThan(graph.frame.midX, equation.frame.midX)
        chooseMode("CAS", in: app)
        XCTAssertTrue(app.buttons["casCalculate"].isHittable)
        chooseMode("Graphing", in: app)
        XCTAssertTrue(equation.isHittable)
    }
}


extension UITests {
    func testLockedGraphGesturesRevealReset() {
        let app = freshAuditApp()
        chooseMode("Graphing", in: app)
        auditShot("Before opening graph axes")
        app.buttons["graphAxes"].tap()
        XCTAssertTrue(app.buttons["graphAxisLockX"].waitForExistence(timeout: 3), "Axes state: \(String(describing: app.buttons["graphAxes"].value))")
        auditShot("After opening graph axes")
        app.buttons["graphAxisLockX"].tap(); app.buttons["graphAxisLockY"].tap()
        app.buttons["applyGraphAxes"].tap()
        XCTAssertFalse(app.buttons["Zoom in"].exists)
        XCTAssertFalse(app.buttons["Zoom out"].exists)
        XCTAssertFalse(app.buttons["graphReset"].exists)
        let graph = app.otherElements["functionGraph"]
        let original = graph.value as? String
        let start = graph.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.5))
        start.press(forDuration: 0, thenDragTo: start.withOffset(CGVector(dx: 45, dy: 30)))
        XCTAssertTrue(app.buttons["graphReset"].waitForExistence(timeout: 5))
        XCTAssertNotEqual(graph.value as? String, original)
        app.buttons["graphReset"].tap()
        XCTAssertEqual(graph.value as? String, original)
        XCTAssertFalse(app.buttons["graphReset"].exists)
        graph.pinch(withScale: 1.5, velocity: 1)
        XCTAssertTrue(app.buttons["graphReset"].waitForExistence(timeout: 5))
        XCTAssertNotEqual(graph.value as? String, original)
        app.buttons["graphReset"].tap()
        XCTAssertEqual(graph.value as? String, original)
        auditShot("Locked axes after gesture Reset")
    }
}


extension UITests {
    func testUndoRedoAcrossModes() {
        let app = freshAuditApp()
        let undo = app.buttons["undoEdit"], redo = app.buttons["redoEdit"]
        XCTAssertFalse(undo.isEnabled); XCTAssertFalse(redo.isEnabled)
        app.buttons["key_1"].tap(); app.buttons["key_2"].tap()
        undo.tap(); XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "1")
        redo.tap(); XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "12")
        app.buttons["key_AC"].tap(); undo.tap()
        XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "12")
        chooseMode("CAS", in: app)
        app.buttons["key_AC"].tap(); app.buttons["key_2"].tap(); app.buttons["key_x"].tap()
        undo.tap(); XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "2")
        redo.tap(); XCTAssertEqual(app.textViews["expressionEditor"].value as? String, "2x")
        chooseMode("Unit converter", in: app)
        app.buttons["convertKey_7"].tap()
        undo.tap(); XCTAssertEqual(app.staticTexts["conversionInput"].label, "0")
        redo.tap(); XCTAssertEqual(app.staticTexts["conversionInput"].label, "7")
        chooseMode("Programmer", in: app)
        app.buttons["programKey_7"].tap(); app.buttons["programKey_8"].tap()
        undo.tap(); XCTAssertEqual(app.buttons["base_10"].value as? String, "7")
        redo.tap(); XCTAssertEqual(app.buttons["base_10"].value as? String, "78")
        chooseMode("Quick Calc", in: app)
        app.textFields["powerInput2"].tap(); app.buttons["numberPad_9"].tap()
        undo.tap(); XCTAssertNotEqual(app.textFields["powerInput2"].value as? String, "9")
        redo.tap(); XCTAssertEqual(app.textFields["powerInput2"].value as? String, "9")
        chooseMode("Series / parallel", in: app)
        app.segmentedControls["networkConnection"].buttons["Parallel"].tap()
        undo.tap(); XCTAssertTrue(app.segmentedControls["networkConnection"].buttons["Series"].isSelected)
        redo.tap(); XCTAssertTrue(app.segmentedControls["networkConnection"].buttons["Parallel"].isSelected)
        chooseMode("Graphing", in: app)
        app.buttons["graphFunction0"].tap(); app.buttons["graphKey_AC"].tap(); app.buttons["graphKey_x"].tap()
        undo.tap(); XCTAssertEqual(app.textViews["graphFunction0"].value as? String, "")
        redo.tap(); XCTAssertEqual(app.textViews["graphFunction0"].value as? String, "x")
        auditShot("Graph undo redo controls")
    }
}
