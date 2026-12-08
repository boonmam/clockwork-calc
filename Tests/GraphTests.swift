import XCTest
import UIKit
import ImageIO
@testable import ClockworkCalc
final class GraphTests: XCTestCase {
    func testCompiledFunctionsAndDomains() throws {
        let sine = try NativeMath().graphFunction("y = sin(x)")
        XCTAssertEqual(sine(.pi/2)!, 1, accuracy: 1e-12)
        let polynomial = try NativeMath().graphFunction("x^2-2*x+1")
        XCTAssertEqual(polynomial(3), 4)
        let root = try NativeMath().graphFunction("sqrt(x)")
        XCTAssertNil(root(-1)); XCTAssertEqual(root(9), 3)
        XCTAssertThrowsError(try NativeMath().graphFunction("z+1"))
        XCTAssertThrowsError(try NativeMath().graphFunction("x=2"))
    }
    func testDiscontinuitiesDoNotConnectAcrossZero() {
        let curve = GraphSampler.sample(GraphEquation(expression: "1/x"), window: GraphWindow())
        XCTAssertNil(curve.error)
        XCTAssertGreaterThanOrEqual(curve.segments.count, 2)
        for segment in curve.segments {
            XCTAssertFalse(segment.contains { $0.x < 0 } && segment.contains { $0.x > 0 })
        }
        XCTAssertNotNil(GraphSampler.sample(GraphEquation(expression: "bogus(x)"), window: GraphWindow()).error)
        var window = GraphWindow(); window.zoom(0.5)
        XCTAssertEqual(window.spanX, 10)
        window.zoom(1e-100); XCTAssertEqual(window.spanX, 1e-6)
    }
    func testKeypadSelectionAndExponent() {
        var text = "1000", selection = NSRange(location: 0, length: 4)
        NumberPadEditing.apply("2", text: &text, selection: &selection)
        XCTAssertEqual(text, "2")
        NumberPadEditing.apply("EE", text: &text, selection: &selection)
        NumberPadEditing.apply("3", text: &text, selection: &selection)
        XCTAssertEqual(text, "2e3")
        NumberPadEditing.apply("±", text: &text, selection: &selection)
        XCTAssertEqual(text, "2e-3")
        NumberPadEditing.apply("±", text: &text, selection: &selection)
        NumberPadEditing.apply("⌫", text: &text, selection: &selection)
        XCTAssertEqual(text, "2e")
        NumberPadEditing.apply("AC", text: &text, selection: &selection)
        XCTAssertEqual(text, "")
    }
    @MainActor func testLegacyTabsRetainInputDefaultsAndSaveChoice() throws {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        var tab = QuickTab.starters[0]
        XCTAssertEqual(tab.effectiveInputStyle, .keypad)
        XCTAssertEqual(QuickTab.starters[1].effectiveInputStyle, .keyboard)
        let store = QuickTabStore(defaults: defaults)
        tab.inputStyle = .keyboard; try store.save(tab)
        XCTAssertEqual(QuickTabStore(defaults: defaults).tabs.first { $0.id == tab.id }?.effectiveInputStyle, .keyboard)
        var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(tab)) as! [String: Any]
        json.removeValue(forKey: "inputStyle")
        let legacy = try JSONDecoder().decode(QuickTab.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertEqual(legacy.effectiveInputStyle, .keypad)
    }
}

extension GraphTests {
    func testAxisBoundsAndPersistence() throws {
        let window = try GraphWindow.bounds(xMin: -5, xMax: 15, yMin: -2, yMax: 8)
        XCTAssertEqual(window.centerX, 5); XCTAssertEqual(window.centerY, 3)
        XCTAssertEqual(window.xMin, -5); XCTAssertEqual(window.xMax, 15)
        XCTAssertEqual(window.yMin, -2); XCTAssertEqual(window.yMax, 8)
        XCTAssertEqual(try JSONDecoder().decode(GraphWindow.self, from: JSONEncoder().encode(window)), window)
        XCTAssertThrowsError(try GraphWindow.bounds(xMin: 2, xMax: 2, yMin: -1, yMax: 1))
        XCTAssertThrowsError(try GraphWindow.bounds(xMin: 2, xMax: -2, yMin: -1, yMax: 1))
        XCTAssertThrowsError(try GraphWindow.bounds(xMin: -.infinity, xMax: 1, yMin: -1, yMax: 1))
    }
    func testSliderConstantsEvaluateAndPersist() throws {
        var a = GraphConstant(name: "a", value: 2, minimum: -5, maximum: 5, step: 0.25)
        try a.validate()
        XCTAssertEqual(try JSONDecoder().decode(GraphConstant.self, from: JSONEncoder().encode(a)), a)
        let function = try NativeMath().graphFunction("a*sin(b*x)", constants: ["a": 2, "b": 3])
        XCTAssertEqual(try XCTUnwrap(function(.pi/6)), 2, accuracy: 1e-12)
        let changed = try NativeMath().graphFunction("a*sin(b*x)", constants: ["a": 4, "b": 3])
        XCTAssertEqual(try XCTUnwrap(changed(.pi/6)), 4, accuracy: 1e-12)
        XCTAssertNil(GraphSampler.sample(GraphEquation(expression: "a*x"), window: GraphWindow(), constants: ["a": 0.5]).error)
        XCTAssertThrowsError(try NativeMath().graphFunction("a*x"))
        XCTAssertThrowsError(try NativeMath().graphFunction("x", constants: ["x": 4]))
        a.name = "pi"; XCTAssertThrowsError(try a.validate())
        a.name = "a"; a.step = 0; XCTAssertThrowsError(try a.validate())
        a.step = 0.1; a.value = 6; XCTAssertThrowsError(try a.validate())
    }
}

extension GraphTests {
    func testConstantsAutomaticallyCreateSliders() throws {
        let a = GraphConstant(name: "a", value: 3)
        let equations = [GraphEquation(expression: "a*sin(b*x)+offset+pi+2e-3")]
        let merged = GraphConstant.addingMissing(for: equations, to: [a])
        XCTAssertEqual(merged.map(\.name), ["a", "b", "offset"])
        XCTAssertEqual(merged[0].value, 3)
        XCTAssertEqual(GraphConstant.addingMissing(for: equations, to: merged), merged)
        XCTAssertEqual(try NativeMath().graphConstantNames("y = gain*x+pi+exp(x)"), ["gain"])
        XCTAssertTrue(GraphConstant.addingMissing(for: [GraphEquation(expression: "sin(")], to: []).isEmpty)
        let many = GraphEquation(expression: ["a", "b", "c", "d", "f", "g", "h", "j", "k", "m", "n", "p"].joined(separator: "+"))
        XCTAssertEqual(GraphConstant.addingMissing(for: [many], to: []).count, 8)
    }
}

extension GraphTests {
    func testUserDefinitionAndCapacitanceSweep() throws {
        let equations = [
            GraphEquation(expression: "y = (1-x/50)*(101*M)*C"),
            GraphEquation(expression: "M = 1/(1-(x/120)^n)"),
            GraphEquation(expression: "C = [1u, 10u, 30u, 60u]")]
        let sliders = GraphConstant.addingMissing(for: equations, to: [GraphConstant(name: "M"), GraphConstant(name: "C")])
        XCTAssertEqual(sliders.map(\.name), ["n"])
        let workspace = NativeMath().graphWorkspace(equations, constants: ["n": 2])
        XCTAssertTrue(workspace.errors.isEmpty, "\(workspace.errors)")
        XCTAssertEqual(workspace.curves.count, 4)
        let values = [1e-6, 10e-6, 30e-6, 60e-6]
        for (curve, c) in zip(workspace.curves, values) {
            XCTAssertEqual(try XCTUnwrap(curve.evaluate(0)), 101*c, accuracy: 1e-12)
            XCTAssertEqual(try XCTUnwrap(curve.evaluate(30)), (1-30.0/50)*101/(1-pow(30.0/120,2))*c, accuracy: 1e-12)
            XCTAssertEqual(curve.evaluate(50), 0)
            XCTAssertNil(curve.evaluate(120))
            XCTAssertTrue(curve.label?.hasPrefix("C=") == true)
        }
        let reversed = NativeMath().graphWorkspace(equations.reversed(), constants: ["n": 2])
        XCTAssertTrue(reversed.errors.isEmpty)
        XCTAssertEqual(reversed.curves.count, 4)
    }
    func testNamedDefinitionsAndListErrors() throws {
        let native = NativeMath()
        let good = native.graphWorkspace([GraphEquation(expression: "y=A*x"), GraphEquation(expression: "A=2u")], constants: [:])
        XCTAssertTrue(good.errors.isEmpty)
        XCTAssertEqual(try XCTUnwrap(good.curves.first?.evaluate(3)), 6e-6, accuracy: 1e-12)
        let circular = native.graphWorkspace([GraphEquation(expression: "y=A"), GraphEquation(expression: "A=B+1"), GraphEquation(expression: "B=A+1")], constants: [:])
        XCTAssertTrue(circular.curves.isEmpty)
        XCTAssertTrue(circular.errors.values.contains { $0.contains("Circular") })
        let duplicate = native.graphWorkspace([GraphEquation(expression: "y=A"), GraphEquation(expression: "A=1"), GraphEquation(expression: "A=2")], constants: [:])
        XCTAssertTrue(duplicate.curves.isEmpty)
        XCTAssertTrue(duplicate.errors.values.contains { $0.contains("Duplicate") })
        let oversized = native.graphWorkspace([GraphEquation(expression: "y=A*B"), GraphEquation(expression: "A=[1,2,3,4,5]"), GraphEquation(expression: "B=[1,2,3,4]")], constants: [:])
        XCTAssertTrue(oversized.curves.isEmpty)
        XCTAssertTrue(oversized.errors.values.contains { $0.contains("16") })
        let sampled = GraphSampler.sampleAll([GraphEquation(expression: "y=C*x"), GraphEquation(expression: "C=[1u,10u,30u,60u]")], window: GraphWindow(), constants: [:])
        XCTAssertEqual(sampled.filter { !$0.segments.isEmpty }.count, 4)
    }
}


extension GraphTests {
    @MainActor func testJPEGExportIncludesEverySweepLegendEntry() throws {
        let equations = [GraphEquation(expression: "y=(1-x/50)*(101*M)*C"),
                         GraphEquation(expression: "M=1/(1-(x/120)^n)"),
                         GraphEquation(expression: "C=[1u,10u,30u,60u]")]
        let window = try GraphWindow.bounds(xMin: 0, xMax: 100, yMin: -0.02, yMax: 0.01)
        let curves = GraphSampler.sampleAll(equations, window: window, constants: ["n": 2])
        let entries = GraphLegendEntry.entries(equations: equations, curves: curves)
        XCTAssertEqual(entries.map(\.label), ["C=1 µ", "C=10 µ", "C=30 µ", "C=60 µ"])
        XCTAssertEqual(Set(entries.map(\.id)).count, 4)
        let url = try GraphJPEGExport.write(equations: equations, window: window, curves: curves, constants: [GraphConstant(name: "n", value: 2)])
        defer { try? FileManager.default.removeItem(at: url) }
        let data = try Data(contentsOf: url)
        XCTAssertEqual(Array(data.prefix(3)), [0xff, 0xd8, 0xff])
        let image = try XCTUnwrap(UIImage(data: data)?.cgImage)
        XCTAssertEqual(image.width, 2000)
        XCTAssertGreaterThan(image.height, 1500)
        let attachment = XCTAttachment(contentsOfFile: url); attachment.name = "Four-value plot JPEG"; attachment.lifetime = .keepAlways; add(attachment)
        var hidden = equations; hidden[0].visible = false
        XCTAssertTrue(GraphLegendEntry.entries(equations: hidden, curves: curves).isEmpty)
    }
}


extension GraphTests {
    @MainActor func testPrintJPEGUsesWhiteBackgroundAndDistinctMonochromeLines() throws {
        let equations = [GraphEquation(expression: "y=C*x"), GraphEquation(expression: "C=[1u,10u,30u,60u]")]
        let window = try GraphWindow.bounds(xMin: 0, xMax: 10, yMin: 0, yMax: 0.0006)
        let curves = GraphSampler.sampleAll(equations, window: window, constants: [:])
        let entries = GraphLegendEntry.entries(equations: equations, curves: curves, monochrome: true)
        XCTAssertEqual(entries.count, 4)
        XCTAssertEqual(Set(entries.map(\.dash)).count, 4)
        XCTAssertTrue(entries.allSatisfy { $0.color == .black })
        let url = try GraphJPEGExport.write(equations: equations, window: window, curves: curves, constants: [], monochrome: true)
        defer { try? FileManager.default.removeItem(at: url) }
        let image = try XCTUnwrap(UIImage(contentsOfFile: url.path)?.cgImage)
        XCTAssertEqual(image.width, 2000)
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        pixels.withUnsafeMutableBytes { buffer in
            let context = CGContext(data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        }
        XCTAssertGreaterThan(pixels[0], 250)
        var dark = 0
        for index in stride(from: 0, to: pixels.count-4, by: 124) {
            let channels = pixels[index...index+2]
            XCTAssertLessThanOrEqual(Int(channels.max()!)-Int(channels.min()!), 3)
            if pixels[index] < 128 { dark += 1 }
        }
        XCTAssertGreaterThan(dark, 100)
        let attachment = XCTAttachment(contentsOfFile: url); attachment.name = "Black and white print JPEG"; attachment.lifetime = .keepAlways; add(attachment)
    }
}


extension GraphTests {
    @MainActor func testX3ExportPaperSizesResolutionAndLegend() throws {
        let equations = [GraphEquation(expression: "y=C*x"), GraphEquation(expression: "C=[1u,10u,30u,60u]")]
        let window = try GraphWindow.bounds(xMin: 0, xMax: 10, yMin: 0, yMax: 0.0006)
        let curves = GraphSampler.sampleAll(equations, window: window, constants: [:])
        for (millimeters, pixels) in [(80,945), (50,591)] {
            let url = try GraphJPEGExport.write(equations: equations, window: window, curves: curves, constants: [], x3PaperWidth: millimeters)
            defer { try? FileManager.default.removeItem(at: url) }
            let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
            let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
            let properties = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
            XCTAssertEqual(image.width, pixels)
            XCTAssertEqual(properties[kCGImagePropertyDPIWidth] as? Int, 300)
            XCTAssertEqual(image.colorSpace?.model, .monochrome)
            XCTAssertEqual(GraphLegendEntry.entries(equations: equations, curves: curves, monochrome: true).count, 4)
            let attachment = XCTAttachment(contentsOfFile: url); attachment.name = "X3 \(millimeters) mm JPEG"; attachment.lifetime = .keepAlways; add(attachment)
        }
        XCTAssertThrowsError(try GraphJPEGExport.write(equations: equations, window: window, curves: curves, constants: [], x3PaperWidth: 999))
    }
}

extension GraphTests {
    func testLargeEngineeringAxisRanges() throws {
        XCTAssertEqual(try GraphWindow.axisNumber("1000M"), 1e9)
        XCTAssertEqual(try GraphWindow.axisNumber("100G"), 1e11)
        XCTAssertEqual(try GraphWindow.axisNumber("1e11"), 1e11)
        XCTAssertEqual(try GraphWindow.axisNumber("-100 G"), -1e11)
        XCTAssertEqual(try GraphWindow.axisNumber("1m"), 0.001)
        for text in ["G", "100g", "NaN", "Infinity", "1e309", "2MM"] {
            XCTAssertThrowsError(try GraphWindow.axisNumber(text))
        }
        for maximum in ["1000M", "100G", "1T"] {
            let max = try GraphWindow.axisNumber(maximum)
            var window = try GraphWindow.bounds(xMin: 0, xMax: max, yMin: 0, yMax: max)
            XCTAssertTrue(window.isValid)
            XCTAssertEqual(window.xMax, max)
            let curve = GraphSampler.sample(GraphEquation(expression: "x"), window: window)
            XCTAssertNil(curve.error)
            XCTAssertEqual(curve.segments.last?.last?.x, max)
            XCTAssertEqual(curve.segments.last?.last?.y, max)
            window.zoom(2); XCTAssertTrue(window.isValid)
            window.zoom(1e-100); XCTAssertTrue(window.isValid)
        }
        XCTAssertThrowsError(try GraphWindow.bounds(xMin: 0, xMax: 2e12, yMin: 0, yMax: 1))
    }
}

extension GraphTests {
    func testLogOctaveScalesMarkersAndAxisVariables() throws {
        var w = try GraphWindow.bounds(xMin: 1, xMax: 1000, yMin: 1, yMax: 1000)
        w.xScale = .log; w.yScale = .log; w.engineeringLabels = true
        XCTAssertTrue(w.isValid)
        XCTAssertEqual(w.xValue(1.0/3),10,accuracy: 1e-9)
        XCTAssertEqual(w.xFraction(100),2.0/3,accuracy: 1e-9)
        XCTAssertEqual(w.axisLabel(100e6),"100M")
        XCTAssertEqual(w.axisLabel(100e9),"100G")
        XCTAssertEqual(w.axisLabel(0),"0")
        XCTAssertTrue(w.ticks(horizontal: true).contains(100))
        w.independentVariable = "t"; w.dependentVariable = "V"; w.markers = [10,100]
        let rows = [GraphEquation(expression: "V=2t",dependentVariable: "V")]
        XCTAssertNil(rows[0].definitionName)
        let curves = GraphSampler.sampleAll(rows,window: w,constants: [:])
        XCTAssertNil(curves.first?.error)
        XCTAssertEqual(curves.first?.evaluate?(10),20)
        XCTAssertFalse(curves.first?.segments.isEmpty ?? true)
        let restored = try JSONDecoder().decode(GraphWindow.self,from: JSONEncoder().encode(w))
        XCTAssertEqual(restored,w)
        let old = Data(#"{"centerX":0,"centerY":0,"spanX":20,"spanY":20}"#.utf8)
        XCTAssertEqual(try JSONDecoder().decode(GraphWindow.self,from: old).horizontalScale,.linear)
        w.xLocked = true
        let xMin = w.xMin, xMax = w.xMax
        w.zoom(0.5); w.pan(x: 0.1,y: 0.1)
        XCTAssertEqual(w.xMin,xMin); XCTAssertEqual(w.xMax,xMax)
        XCTAssertNotEqual(w.yMin,1)
        w.yLocked = true
        let locked = w; w.zoom(2); w.pan(x: 1,y: 1); XCTAssertEqual(w,locked)
        var octave = try GraphWindow.bounds(xMin: 100,xMax: 800,yMin: -1,yMax: 1)
        octave.xScale = .octave
        XCTAssertEqual(octave.xFraction(200),1.0/3,accuracy: 1e-10)
        XCTAssertEqual(octave.xFraction(400),2.0/3,accuracy: 1e-10)
        var invalid = GraphWindow(); invalid.xScale = .log; XCTAssertFalse(invalid.isValid)
        let hidden = GraphSampler.sampleAll([GraphEquation(expression: "x",visible: false)],window: w,constants: [:])
        XCTAssertTrue(hidden.isEmpty)
        XCTAssertNotNil(NativeMath().graphLatex("V=(1+t)/(2+t^2)"))
        XCTAssertNil(NativeMath().graphLatex("V=(1+t"))
    }
    @MainActor func testLogGraphExportWithMarkers() throws {
        var window = try GraphWindow.bounds(xMin: 1e6,xMax: 100e9,yMin: 1e6,yMax: 100e9)
        window.xScale = .log; window.yScale = .log; window.engineeringLabels = true; window.markers = [100e6,100e9]
        let equations = [GraphEquation(expression: "y=x")]
        let curves = GraphSampler.sampleAll(equations,window: window,constants: [:])
        let url = try GraphJPEGExport.write(equations: equations,window: window,curves: curves,constants: [])
        defer { try? FileManager.default.removeItem(at: url) }
        let data = try Data(contentsOf: url)
        XCTAssertNotNil(UIImage(data: data))
        let attachment = XCTAttachment(data: data,uniformTypeIdentifier: "public.jpeg")
        attachment.name = "Log graph with engineering labels and markers"; attachment.lifetime = .keepAlways; add(attachment)
    }
}

extension GraphTests {
    func testPerEquationVariablesAndRenaming() throws {
        let equations = [
            GraphEquation(expression: "V=2t", independentVariable: "t", dependentVariable: "V"),
            GraphEquation(expression: "I=3f", independentVariable: "f", dependentVariable: "I"),
            GraphEquation(expression: "y=x^2", independentVariable: "x", dependentVariable: "y")
        ]
        let curves = GraphSampler.sampleAll(equations, window: GraphWindow(), constants: [:])
        XCTAssertEqual(curves.count, 3)
        XCTAssertTrue(curves.allSatisfy { $0.error == nil })
        XCTAssertEqual(curves[0].evaluate?(2), 4)
        XCTAssertEqual(curves[1].evaluate?(2), 6)
        XCTAssertEqual(curves[2].evaluate?(2), 4)
        let renamed = GraphWindow().renamed([equations[0]], input: "f", output: "I")[0]
        XCTAssertEqual(renamed.expression, "I=2f")
        XCTAssertEqual(renamed.independentVariable, "f")
        XCTAssertEqual(renamed.dependentVariable, "I")
        XCTAssertEqual(equations[1].expression, "I=3f")
        XCTAssertEqual(try JSONDecoder().decode([GraphEquation].self, from: JSONEncoder().encode(equations)), equations)
    }
}

extension GraphTests {
    func testTransferAndSharedGraphValues() throws {
        let rows = try GraphTransfer.equations("y=gain*x^2; 2x+26=100")
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[1].expression, "(2x+26)-(100)")
        let workspace = NativeMath().graphWorkspace(GraphWindow().normalized(rows), constants: ["gain":3])
        XCTAssertTrue(workspace.errors.isEmpty)
        XCTAssertEqual(workspace.curves[0].evaluate(2), 12)
        XCTAssertEqual(workspace.curves[1].evaluate(37), 0)
        let custom = try GraphTransfer.equations("V=gain*t", input: "t", output: "V")
        XCTAssertEqual(NativeMath().graphWorkspace(GraphWindow().normalized(custom), constants: ["gain":2]).curves.first?.evaluate(3), 6)
        XCTAssertThrowsError(try GraphTransfer.equations("matrix([1,2])"))
        XCTAssertThrowsError(try GraphTransfer.equations("x=", input: "x", output: "y"))
        XCTAssertThrowsError(try GraphTransfer.equations("x", input: "x", output: "x"))
        XCTAssertTrue(GraphConstant.addingMissing(for: rows, to: [], saved: ["gain":3]).isEmpty)
    }
}

extension GraphTests {
    func testGreekAndSubscriptGraphSymbols() throws {
        let rows = [GraphEquation(expression: "V_1=α_1*t+β₂", independentVariable: "t", dependentVariable: "V_1")]
        let workspace = NativeMath().graphWorkspace(GraphWindow().normalized(rows), constants: ["α_1":2,"β_2":3])
        XCTAssertTrue(workspace.errors.isEmpty)
        XCTAssertEqual(workspace.curves.first?.evaluate(4), 11)
        XCTAssertEqual(MathIdentifier.normalized("C₁+α₂"), "C_1+α_2")
        let latex = try XCTUnwrap(NativeMath().graphLatex("α_1*x+C₂"))
        XCTAssertTrue(latex.contains("\\alpha")); XCTAssertTrue(latex.contains("_{1}")); XCTAssertTrue(latex.contains("_{2}"))
        let sliders = GraphConstant.addingMissing(for: [GraphEquation(expression: "α_1*x+β")], to: [])
        XCTAssertEqual(Set(sliders.map(\.name)), Set(["α_1","β"]))
        XCTAssertFalse(NativeMath.validStoredVariable("π"))
    }
}


extension GraphTests {
    func testLockedPlotGesturesCanExploreAndReset() throws {
        var window = try GraphWindow.bounds(xMin: 100, xMax: 1000, yMin: -5, yMax: 20)
        window.xLocked = true; window.yLocked = true
        let original = window
        var navigation = GraphNavigation()
        navigation.pan(&window, x: 0.25, y: -0.2)
        XCTAssertNotEqual(window.centerX, original.centerX)
        XCTAssertNotEqual(window.centerY, original.centerY)
        XCTAssertEqual(navigation.home, original)
        navigation.zoom(&window, factor: 0.5)
        XCTAssertEqual(window.spanX, original.spanX * 0.5, accuracy: 0.0001)
        XCTAssertEqual(navigation.home, original)
        navigation.reset(&window)
        XCTAssertEqual(window, original)
        XCTAssertNil(navigation.home)
    }
    func testLockedLogPlotRestoresItsScaleAndBounds() throws {
        var window = try GraphWindow.bounds(xMin: 1, xMax: 100, yMin: 1, yMax: 64)
        window.xScale = .log; window.yScale = .octave; window.xLocked = true
        let original = window
        var navigation = GraphNavigation()
        navigation.zoom(&window, factor: 0.5)
        XCTAssertTrue(window.isValid)
        XCTAssertNotEqual(window.spanX, original.spanX)
        navigation.pan(&window, x: 0.1, y: 0.1)
        navigation.reset(&window)
        XCTAssertEqual(window, original)
    }
}
