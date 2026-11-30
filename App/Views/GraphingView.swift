import SwiftUI
import Photos
import ImageIO
import UniformTypeIdentifiers

private struct GraphRequest: Hashable {
    let equations: String
    let constants: String
    let centerX: Double
    let centerY: Double
    let spanX: Double
    let spanY: Double
    let options: String
}
struct GraphingView: View {
    @State private var equations: [GraphEquation]
    @State private var window = GraphWindow()
    @State private var constants: [GraphConstant] = []
    @State private var variablesPresented = false
    @State private var variableLetters = false
    @State private var uppercaseVariables = false
    @State private var sampledRequest: GraphRequest?
    @State private var exportFile: GraphExportFile?
    @State private var exportURL: URL?
    @State private var exportError: String?
    @AppStorage("graphPrintExport") private var printExport = false
    @AppStorage("graphX3Export") private var x3Export = false
    @AppStorage("graphX3PaperWidth") private var x3PaperWidth = 80
    @State private var savingPhoto = false
    @State private var photoSaved = false
    #if CLOCKWORK_X3_EXPANSION
    @State private var x3PrintPresented = false
    #endif
    @State private var axesPresented = false
    @State private var equationOptions: UUID?
    @State private var constantEditor: GraphConstant?
    @State private var curves: [GraphCurve] = []
    @State private var traceX: Double?
    @State private var editing: UUID?
    @State private var graphKeyboardVisible = false
    @State private var selections: [UUID: NSRange] = [:]
    private let colors = GraphPlotCanvas.colors
    init() {
        let saved = UserDefaults.standard.data(forKey: "graphEquations")
        let decoded = saved.flatMap { try? JSONDecoder().decode([GraphEquation].self, from: $0) }
        _equations = State(initialValue: decoded.map { Array($0.prefix(12)) }.flatMap { $0.isEmpty ? nil : $0 } ?? [GraphEquation()])
        if let data = UserDefaults.standard.data(forKey: "graphWindow"), let saved = try? JSONDecoder().decode(GraphWindow.self, from: data), saved.isValid { _window = State(initialValue: saved) }
        if let data = UserDefaults.standard.data(forKey: "graphConstants"), let saved = try? JSONDecoder().decode([GraphConstant].self, from: data) {
            var names = Set<String>()
            _constants = State(initialValue: Array(saved.filter { (try? $0.validate()) != nil && names.insert($0.name).inserted }.prefix(8)))
        }
    }
    private var x3PrintingAvailable: Bool {
        #if CLOCKWORK_X3_EXPANSION
        true
        #else
        false
        #endif
    }
    private var activeInput: String { equations.first(where: { $0.id == editing })?.independentVariable ?? "x" }
    private var activeOutput: String { equations.first(where: { $0.id == editing })?.dependentVariable ?? "y" }
    private var constantValues: [String: Double] { Dictionary(uniqueKeysWithValues: constants.map { ($0.name, $0.value) }) }
    private var request: GraphRequest {
        GraphRequest(equations: equations.map { "\($0.id):\($0.visible):\($0.independentVariable ?? "x"):\($0.dependentVariable ?? "y"):\($0.expression)" }.joined(separator: "|"), constants: constants.map { "\($0.name)=\($0.value)" }.joined(separator: "|"), centerX: window.centerX, centerY: window.centerY, spanX: window.spanX, spanY: window.spanY, options: "\(window.horizontalScale.rawValue)|\(window.verticalScale.rawValue)|\(window.engineeringLabels ?? false)|\(window.inputName)|\(window.outputName)|\(window.markers ?? [])")
    }
    var body: some View {
        GeometryReader { geometry in
            let height = max(0, geometry.size.height-12)
            let keypad = editing != nil && !graphKeyboardVisible
            let wide = geometry.size.width >= 620
            Group {
                if keypad && wide {
                    HStack(spacing: 12) {
                        VStack(spacing: 10) {
                            plot
                            controls.frame(height: min(260, height*0.43))
                        }
                        graphKeypad(height: min(72, max(26, (height-30)/6)))
                            .frame(width: (geometry.size.width-36)*0.49)
                    }
                } else {
                    VStack(spacing: 10) {
                        plot
                        controls.frame(height: keypad ? min(210, height*0.3) : min(300, height*0.46))
                        if keypad { graphKeypad(height: max(24, (height*0.44-30)/6)).frame(height: height*0.44) }
                    }
                }
            }
            .padding(.horizontal, 12).padding(.bottom, 12)
        }
        .ignoresSafeArea(.keyboard, edges: axesPresented ? .bottom : [])
        .task(id: equations) {
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            let updated = GraphConstant.addingMissing(for: window.normalized(equations), to: constants)
            if updated != constants { constants = updated }
        }
        .task(id: request) {
            guard !Task.isCancelled else { return }
            let equations = equations, window = window, values = constantValues, target = request
            let sampling = Task.detached(priority: .userInitiated) {
                GraphSampler.sampleAll(equations, window: window, constants: values)
            }
            let sampled = await withTaskCancellationHandler(operation: { await sampling.value }, onCancel: { sampling.cancel() })
            if !Task.isCancelled { curves = sampled; sampledRequest = target }
        }
        .onChange(of: equations) { _, value in
            if let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data, forKey: "graphEquations") }
        }
        .onChange(of: constants) { _, value in
            if let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data, forKey: "graphConstants") }
        }
        .onAppear { synchronizeAxisVariables() }
        .onChange(of: window) { _, value in
            if value.isValid, let data = try? JSONEncoder().encode(value) { UserDefaults.standard.set(data, forKey: "graphWindow") }
        }
        #if CLOCKWORK_X3_EXPANSION
        .sheet(isPresented: $x3PrintPresented) {
            OrgbroX3PrintView(paperWidth: x3PaperWidth) {
                try GraphJPEGExport.write(equations: equations, window: window, curves: curves, constants: constants, monochrome: true, x3PaperWidth: x3PaperWidth)
            }
        }
        #endif
        .sheet(item: $exportFile, onDismiss: {
            if let exportURL { try? FileManager.default.removeItem(at: exportURL) }
            exportURL = nil
        }) { file in GraphShareSheet(url: file.url) }
        .alert("Could not export plot", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
            Button("OK") { exportError = nil }
        } message: { Text(exportError ?? "") }
        .alert("Saved to Photos", isPresented: $photoSaved) {
            Button("OK", role: .cancel) {}
        } message: { Text("Your JPEG plot, legend, and equations were saved.") }
        .sheet(item: $constantEditor) { constant in
            GraphConstantEditor(constant: constant, usedNames: constants.filter { $0.id != constant.id }.map(\.name)) { updated in
                if let index = constants.firstIndex(where: { $0.id == updated.id }) { constants[index] = updated }
                else { constants.append(updated) }
            }
        }
    }
    private func synchronizeAxisVariables() {
        for index in equations.indices {
            if equations[index].independentVariable == nil { equations[index].independentVariable = window.inputName }
            if equations[index].dependentVariable == nil { equations[index].dependentVariable = window.outputName }
        }
    }
    private func equationPreview(_ equation: GraphEquation) -> some View {
        let displayExpression = GraphWindow().renamed([equation], input: equation.independentVariable ?? "x", output: equation.dependentVariable ?? "y")[0].expression
        let latex = NativeMath().graphLatex(displayExpression)
        return Group {
            if let latex {
                MathView(calculation: Calculation(id: equation.id, date: .distantPast, expression: equation.expression, text: "", latex: "", inputLatex: latex, approximate: false, warnings: []), expressionOnly: true)
                    .allowsHitTesting(false).accessibilityHidden(true)
            } else {
                Text(equation.expression.isEmpty ? "Tap to enter an equation" : equation.expression)
                    .font(.system(.body, design: .monospaced)).padding(8)
            }
        }.frame(maxWidth: .infinity, minHeight: 90, maxHeight: 90)
    }
    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Equations").font(.headline)
                Spacer()
                Button { equations.append(GraphEquation(expression: "x", independentVariable: "x", dependentVariable: "y")); editing = equations.last?.id } label: { Image(systemName: "plus") }
                    .disabled(equations.count >= 12).accessibilityLabel("Add graph function")
                Button {
                    let name = ["a", "b", "c", "d", "k", "m", "n", "p"].first { candidate in !constants.contains(where: { $0.name == candidate }) } ?? "a"
                    finishEditing(); constantEditor = GraphConstant(name: name)
                } label: { Image(systemName: "slider.horizontal.3") }
                    .disabled(constants.count >= 8).accessibilityLabel("Add constant slider")
                if editing != nil {
                    Button { graphKeyboardVisible.toggle() } label: { Image(systemName: graphKeyboardVisible ? "square.grid.3x3" : "keyboard") }
                        .accessibilityLabel(graphKeyboardVisible ? "Use graph keypad" : "Use graph keyboard")
                    Button("Done", action: finishEditing)
                }
            }
            ScrollViewReader { reader in
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(Array(equations.enumerated()), id: \.element.id) { index, equation in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Button { equations[index].visible.toggle() } label: {
                                    Image(systemName: equation.visible ? "eye" : "eye.slash").foregroundStyle(colors[index % colors.count]).frame(width: 44, height: 36)
                                }.disabled(equation.definitionName != nil).accessibilityLabel(equation.definitionName.map { "Definition " + $0 } ?? "\(equation.visible ? "Hide" : "Show") equation \(index+1)")
                                Text("\(index+1)").font(.caption.bold()).foregroundStyle(colors[index % colors.count])
                                Text("\(equation.independentVariable ?? "x") → \(equation.dependentVariable ?? "y")").font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Button { finishEditing(); equationOptions = equation.id } label: { Image(systemName: "ellipsis.circle").frame(width: 44, height: 36) }
                                    .accessibilityLabel("Options for equation \(index+1)")
                                    .popover(isPresented: Binding(get: { equationOptions == equation.id }, set: { if !$0 { equationOptions = nil } })) {
                                        GraphEquationOptions(equation: equation) { updated in
                                            if let row = equations.firstIndex(where: { $0.id == updated.id }) { equations[row] = updated }
                                        }.frame(width: 300).presentationCompactAdaptation(.popover)
                                    }
                                if equations.count > 1 {
                                    Button { equations.remove(at: index) } label: { Image(systemName: "minus.circle").frame(width: 44, height: 36) }.accessibilityLabel("Remove function \(index+1)")
                                }
                            }
                                if editing == equation.id {
                                ExpressionEditor(text: $equations[index].expression,
                                    selection: Binding(get: { selections[equation.id] ?? NSRange(location: equation.expression.utf16.count, length: 0) }, set: { selections[equation.id] = $0 }),
                                    keyboardVisible: Binding(get: { editing == equation.id && graphKeyboardVisible }, set: { if editing == equation.id { graphKeyboardVisible = $0 } }),
                                    calculate: finishEditing, accessibilityIdentifier: "graphFunction\(index)", accessibilityLabel: "Graph function \(index+1)",
                                    onFocus: { editing = equation.id }, focusOnAppear: true)
                                    .frame(height: 88)
                                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                                } else {
                                    Button { editing = equation.id } label: { equationPreview(equation).contentShape(Rectangle()) }
                                        .buttonStyle(.plain).accessibilityIdentifier("graphFunction\(index)")
                                        .accessibilityLabel("Edit graph equation \(index+1): \(equation.expression)")
                                        .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                                }
                            if sampledRequest != request {
                                Label("Checking…", systemImage: "clock").font(.caption2).foregroundStyle(.secondary)
                            } else if let error = curves.first(where: { $0.id == equation.id })?.error {
                                Label(error.hasPrefix("No visible") ? "Valid · no visible points" : "Invalid: " + error, systemImage: error.hasPrefix("No visible") ? "exclamationmark.triangle" : "xmark.circle.fill")
                                    .font(.caption2).foregroundStyle(error.hasPrefix("No visible") ? Color.orange : Color.red)
                                if error.hasPrefix("No visible") { Text(error).font(.caption2).foregroundStyle(.secondary) }
                            } else {
                                Label("Valid", systemImage: "checkmark.circle.fill").font(.caption2).foregroundStyle(.green)
                            }
                            if let name = equation.definitionName { Text("Defines \(name)").font(.caption2).foregroundStyle(.secondary) }
                            ForEach(curves.filter { $0.id == equation.id && $0.evaluate != nil }, id: \.variant) { curve in
                                HStack(spacing: 6) {
                                    if let label = curve.seriesLabel { Text(label).font(.caption2) }
                                    if let x = traceX, let y = curve.evaluate?(x), window.yFraction(y).isFinite {
                                        Text(String(format: "(%.6g, %.6g)", x, y)).font(.caption.monospacedDigit())
                                            .accessibilityIdentifier(curve.variant == 0 ? "graphPoint\(index)" : "graphPoint\(index)_\(curve.variant)")
                                    }
                                }.foregroundStyle(colors[(index+curve.variant) % colors.count])
                            }
                        }.id(equation.id)
                    }
                    ForEach(Array(constants.enumerated()), id: \.element.id) { index, constant in
                        HStack(spacing: 8) {
                            Button { finishEditing(); constantEditor = constant } label: {
                                Text("\(constant.name) = " + String(format: "%.6g", constant.value)).font(.caption.monospacedDigit())
                            }.accessibilityLabel("Edit slider \(constant.name)")
                            Slider(value: $constants[index].value, in: constant.minimum...constant.maximum, step: constant.step)
                                .accessibilityLabel("Constant \(constant.name)").accessibilityIdentifier("graphSlider_\(constant.name)")
                            Button { constants.remove(at: index) } label: { Image(systemName: "minus.circle") }.accessibilityLabel("Remove slider \(constant.name)")
                        }
                    }
                }
            }
            .onChange(of: editing) { _, id in
                if let id { withAnimation(.easeOut(duration: 0.2)) { reader.scrollTo(id, anchor: .top) } }
            }
            }
            if editing == nil {
                Text("Tap an equation to edit · Hold ( or ) for brackets").font(.caption2).foregroundStyle(.secondary)
            }
        }
    }
    private var variableNames: [String] {
        Array(Set(constants.map(\.name) + equations.compactMap(\.definitionName))).sorted()
    }
    private func finishEditing() {
        editing = nil; graphKeyboardVisible = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
    private func insertGraphKey(_ key: String) {
        guard let index = equations.firstIndex(where: { $0.id == editing }) else { return }
        CalculatorHaptics.keyPress()
        if key == "Plot" { finishEditing(); return }
        let source = equations[index].expression as NSString
        let selection = selections[equations[index].id] ?? NSRange(location: source.length, length: 0)
        let start = min(selection.location, source.length)
        let range = NSRange(location: start, length: min(selection.length, source.length-start))
        if key == "AC" {
            equations[index].expression = ""; selections[equations[index].id] = NSRange(location: 0, length: 0); return
        }
        if key == "⌫" {
            guard start > 0 || range.length > 0 else { return }
            let removing = range.length > 0 ? range : source.rangeOfComposedCharacterSequence(at: start-1)
            equations[index].expression = source.replacingCharacters(in: removing, with: "")
            selections[equations[index].id] = NSRange(location: removing.location, length: 0); return
        }
        var value = ["π": "pi", "sin": "sin(", "cos": "cos(", "tan": "tan(", "ln": "ln(", "√": "sqrt(", "×": "*", "÷": "/", "−": "-" ][key] ?? (key == "x" ? activeInput : key == "y" ? activeOutput : key)
        if key == "EE" {
            let prefix = source.substring(to: start).trimmingCharacters(in: .whitespaces)
            if prefix.range(of: #"(?<![A-Za-z_0-9.])(?:[0-9]+(?:\.[0-9]*)?|\.[0-9]+)$"#, options: .regularExpression) != nil { value = "e" }
            else { value = prefix.last.map { $0.isNumber || $0.isLetter || $0 == ")" } == true ? "*10^" : "10^" }
        }
        equations[index].expression = source.replacingCharacters(in: range, with: value)
        selections[equations[index].id] = NSRange(location: start + value.utf16.count, length: 0)
    }
    private func graphKeypad(height: CGFloat) -> some View {
        let keys = ["ƒ", "Vars", "^", "AC", "⌫", "x", "y", "=", "(", ")", "7", "8", "9", "EE", "÷", "4", "5", "6", "π", "×", "1", "2", "3", ",", "−", "0", ".", "√", "+", "Plot"]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 5), spacing: 6) {
            ForEach(keys, id: \.self) { key in
                if key == "Vars" {
                    Button { variablesPresented = true } label: { graphKeyLabel(key, height: height) }
                        .buttonStyle(.plain).accessibilityIdentifier("graphKey_Vars")
                        .popover(isPresented: $variablesPresented) {
                            variablePicker.frame(width: 230)
                                .presentationCompactAdaptation(.popover)
                        }
                } else if key == "ƒ" {
                    Menu {
                        Section("Trigonometry") {
                            ForEach(["sin", "cos", "tan", "asin", "acos", "atan"], id: \.self) { name in
                                Button(name) { insertGraphKey(name + "(") }
                            }
                        }
                        Section("Functions") {
                            ForEach(["ln", "exp", "abs", "floor", "ceil"], id: \.self) { name in
                                Button(name) { insertGraphKey(name + "(") }
                            }
                        }
                        Section("Constants and symbols") {
                            Button("π") { insertGraphKey("pi") }
                            Button("e") { insertGraphKey("e") }
                            ForEach(["[", "]"], id: \.self) { symbol in Button(symbol) { insertGraphKey(symbol) } }
                        }
                    } label: { graphKeyLabel(key, height: height) }
                        .accessibilityLabel("Functions").accessibilityIdentifier("graphKey_Functions")
                } else if key == "(" || key == ")" {
                    let bracket = key == "(" ? "[" : "]"
                    graphKeyLabel(key, height: height)
                        .overlay(alignment: .topTrailing) {
                            Text(bracket).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary).padding(5)
                        }
                        .contentShape(Rectangle())
                        .gesture(LongPressGesture(minimumDuration: 0.4).exclusively(before: TapGesture()).onEnded { value in
                            switch value {
                            case .first: insertGraphKey(bracket)
                            case .second: insertGraphKey(key)
                            }
                        })
                        .accessibilityElement(children: .ignore)
                        .accessibilityAddTraits(.isButton)
                        .accessibilityLabel(key)
                        .accessibilityHint("Hold to insert \(bracket)")
                        .accessibilityAction { insertGraphKey(key) }
                        .accessibilityAction(named: Text("Insert \(bracket)")) { insertGraphKey(bracket) }
                        .accessibilityIdentifier("graphKey_\(key)")
                } else {
                    Button { insertGraphKey(key) } label: { graphKeyLabel(key, height: height) }
                        .buttonStyle(.plain).accessibilityIdentifier("graphKey_\(key)")
                }
            }
        }
    }
    private func chooseVariable(_ name: String) {
        insertGraphKey(name)
        variablesPresented = false
    }
    private var variablePicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Variables").font(.headline)
                Spacer()
                Button("Done") { variablesPresented = false }
            }
            Picker("Variable selection", selection: $variableLetters) {
                Text("In use").tag(false)
                Text("Letters").tag(true)
            }.pickerStyle(.segmented)
            if variableLetters {
                Picker("Letter case", selection: $uppercaseVariables) {
                    Text("abc").tag(false)
                    Text("ABC").tag(true)
                }.pickerStyle(.segmented)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 8) {
                    ForEach(Array((uppercaseVariables ? "ABCDEFGHIJKLMNOPQRSTUVWXYZ" : "abcdefghijklmnopqrstuvwxyz").map(String.init)), id: \.self) { name in
                        Button(name) { chooseVariable(name) }.frame(maxWidth: .infinity, minHeight: 32)
                    }
                }.buttonStyle(.bordered).controlSize(.mini)
                Text("Combine letters for names. New constants get sliders automatically.").font(.caption).foregroundStyle(.secondary)
            } else {
                HStack {
                    ForEach(["x", "y"], id: \.self) { name in
                        Button(name) { chooseVariable(name) }.frame(maxWidth: .infinity)
                    }
                }.buttonStyle(.bordered)
                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(variableNames, id: \.self) { name in
                            Button { chooseVariable(name) } label: {
                                HStack {
                                    Text(name).font(.body.monospaced().bold()).frame(minWidth: 32, alignment: .leading)
                                    Text(variableDetail(name)).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    Spacer(minLength: 0)
                                }.padding(8).frame(maxWidth: .infinity, alignment: .leading)
                                    .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 8))
                            }.buttonStyle(.plain).accessibilityLabel(name).accessibilityValue(variableDetail(name))
                        }
                    }
                }.frame(maxHeight: 140)
                Text("Quick letters").font(.caption).foregroundStyle(.secondary)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 8) {
                    ForEach(["M", "C", "n", "a", "b", "c", "k", "t"].filter { !variableNames.contains($0) }, id: \.self) { name in
                        Button(name) { chooseVariable(name) }.frame(maxWidth: .infinity, minHeight: 32)
                    }
                }.buttonStyle(.bordered)
            }
        }.padding(16)
    }
    private func variableDetail(_ name: String) -> String {
        if let equation = equations.first(where: { $0.definitionName == name }), let equal = equation.expression.firstIndex(of: "=") {
            return "= " + equation.expression[equation.expression.index(after: equal)...].trimmingCharacters(in: .whitespaces)
        }
        if let constant = constants.first(where: { $0.name == name }) { return "= " + String(format: "%.6g", constant.value) + " · slider" }
        return ""
    }
    private func graphKeyLabel(_ key: String, height: CGFloat) -> some View {
        Text(key == "x" ? activeInput : key == "y" ? activeOutput : key).font(.system(size: key.count > 2 ? 18 : 23, weight: .medium, design: .rounded))
            .frame(maxWidth: .infinity).frame(height: height)
            .foregroundStyle(key == "Plot" ? Color.calculatorAccentText : (["÷", "×", "−", "+", "^", "√", "AC", "⌫", "EE"].contains(key) ? Color.calculatorAccent : Color.primary))
            .background(key == "Plot" ? Color.calculatorAccent : Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
    }
    private var plot: some View {
        VStack(spacing: 6) {
            HStack {
                Button { window.zoom(0.5) } label: { Image(systemName: "plus.magnifyingglass") }.accessibilityLabel("Zoom in")
                Button { window.zoom(2) } label: { Image(systemName: "minus.magnifyingglass") }.accessibilityLabel("Zoom out")
                Button("Reset") { var reset = GraphWindow(); reset.engineeringLabels = window.engineeringLabels; reset.xLocked = window.xLocked; reset.yLocked = window.yLocked; reset.markers = window.markers; window = reset; traceX = nil }.accessibilityIdentifier("graphReset")
                Button("Axes") { finishEditing(); axesPresented = true }.accessibilityIdentifier("graphAxes")
                    .popover(isPresented: $axesPresented, arrowEdge: .top) {
                        GraphAxesEditor(window: $window).frame(width: 330)
                            .presentationCompactAdaptation(.popover)
                    }
                Spacer(minLength: 0)
                Menu {
                    Toggle("Black & white for printing", isOn: Binding(get: { printExport || x3Export }, set: { printExport = $0 }))
                        .disabled(x3Export).accessibilityIdentifier("graphPrintExport")
                    Menu("Advanced") {
                        #if CLOCKWORK_X3_EXPANSION
                        Button("Print directly to ORGBRO X3…", systemImage: "printer") {
                            finishEditing(); x3PrintPresented = true
                        }.accessibilityIdentifier("printGraphX3")
                        Divider()
                        #endif
                        Toggle("Optimize for ORGBRO X3", isOn: $x3Export).accessibilityIdentifier("graphX3Export")
                        if x3Export || x3PrintingAvailable {
                            Picker("Paper width", selection: $x3PaperWidth) {
                                Text("80 mm roll").tag(80)
                                Text("50 mm roll").tag(50)
                            }
                        }
                    }.accessibilityIdentifier("graphAdvancedExport")
                    Divider()
                    Button { savePlotToPhotos() } label: { Label("Save to Photos", systemImage: "photo.on.rectangle") }
                        .accessibilityIdentifier("saveGraphToPhotos")
                    Button { exportPlot() } label: { Label("Share JPEG…", systemImage: "square.and.arrow.up") }
                        .accessibilityIdentifier("shareGraphJPEG")
                } label: {
                    if savingPhoto { ProgressView() }
                    else { Image(systemName: "square.and.arrow.up") }
                }
                .accessibilityLabel("Export plot").accessibilityIdentifier("exportGraphJPEG")
                .disabled(savingPhoto || sampledRequest != request || !curves.contains { !$0.segments.isEmpty })
            }.buttonStyle(.bordered)
            GeometryReader { geometry in
                GraphPlotCanvas(equations: equations, window: window, curves: curves, traceX: traceX)
                    .background(Color(uiColor: .secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance: 8).onEnded { value in
                        window.pan(x: -value.translation.width / geometry.size.width, y: value.translation.height / geometry.size.height)
                        traceX = nil; finishEditing()
                    })
                    .simultaneousGesture(MagnificationGesture().onEnded { scale in window.zoom(1 / scale); traceX = nil; finishEditing() })
                    .simultaneousGesture(SpatialTapGesture().onEnded { value in
                        traceX = window.xValue(value.location.x/geometry.size.width); finishEditing()
                    })
                    .accessibilityLabel("Function graph")
                    .accessibilityValue(graphDescription)
                    .accessibilityIdentifier("functionGraph")
                    .overlay(alignment: .topTrailing) {
                        let entries = GraphLegendEntry.entries(equations: equations, curves: curves, compact: true)
                        if !entries.isEmpty {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 5) {
                                    ForEach(entries) { entry in GraphLegendRow(entry: entry).font(.caption2) }
                                }.padding(7)
                            }
                            .frame(width: min(140, geometry.size.width * 0.48), height: min(CGFloat(entries.count) * 20 + 14, geometry.size.height * 0.48))
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                            .padding(6).accessibilityIdentifier("graphLegend")
                        }
                    }
            }
        }
    }
    private var graphDescription: String {
        "\(curves.filter { !$0.segments.isEmpty }.count) curves; x from \(window.xMin) to \(window.xMax); y from \(window.yMin) to \(window.yMax)"
    }
    @MainActor private func savePlotToPhotos() {
        guard !savingPhoto else { return }
        finishEditing()
        savingPhoto = true
        Task { @MainActor in
            defer { savingPhoto = false }
            do {
                let url = try GraphJPEGExport.write(equations: equations, window: window, curves: curves, constants: constants, monochrome: printExport, x3PaperWidth: x3Export ? x3PaperWidth : nil)
                defer { try? FileManager.default.removeItem(at: url) }
                let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
                guard status == .authorized || status == .limited else {
                    throw CalculationError(message: "Allow Clockwork Calc to add photos in Settings, then try Save to Photos again.")
                }
                try await PHPhotoLibrary.shared().performChanges {
                    PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
                }
                photoSaved = true
            } catch { exportError = error.localizedDescription }
        }
    }
    @MainActor private func exportPlot() {
        finishEditing()
        do {
            let url = try GraphJPEGExport.write(equations: equations, window: window, curves: curves, constants: constants, monochrome: printExport, x3PaperWidth: x3Export ? x3PaperWidth : nil)
            exportURL = url; exportFile = GraphExportFile(url: url)
        } catch { exportError = error.localizedDescription }
    }

}

struct GraphPlotCanvas: View {
    let equations: [GraphEquation]
    let window: GraphWindow
    let curves: [GraphCurve]
    var traceX: Double? = nil
    var monochrome = false
    var thermal = false
    static let colors: [Color] = [.cyan, .orange, .pink, .green, .purple, .yellow, .blue, .mint]
    private var colors: [Color] { Self.colors }
    static func lineDash(for curve: GraphCurve, in curves: [GraphCurve]) -> [CGFloat] {
        let index = curves.filter { $0.evaluate != nil }.firstIndex { $0.id == curve.id && $0.variant == curve.variant } ?? 0
        let patterns: [[CGFloat]] = [[], [10, 4], [2, 4], [10, 3, 2, 3], [10, 3, 2, 3, 2, 3], [5, 3], [16, 4], [16, 3, 5, 3],
                                    [2, 2], [5, 2, 2, 2], [16, 3, 2, 3], [5, 5], [10, 5, 5, 5], [2, 6], [16, 3, 2, 3, 2, 3], [5, 2, 5, 2, 2, 2]]
        return patterns[index % patterns.count]
    }
    var body: some View {
        Canvas { context, size in draw(context: &context, size: size) }.clipped()
    }
    private func draw(context: inout GraphicsContext, size: CGSize) {
        func px(_ x: Double) -> CGFloat { window.xFraction(x) * size.width }
        func py(_ y: Double) -> CGFloat { size.height - window.yFraction(y) * size.height }
        let labelFont = Font.system(size: thermal ? 28 : 10)
        let labelColor: Color = thermal ? .black : .secondary
        let labelY = min(size.height-(thermal ? 20 : 10), max(thermal ? 20 : 10, (window.verticalScale == .linear ? py(0) : size.height)+(thermal ? 20 : 10)))
        func xLabel(_ value: Double) -> Text {
            Text(window.axisLabel(value)).font(labelFont).foregroundColor(labelColor)
        }
        let minLabel = context.resolve(xLabel(window.xMin))
        let maxLabel = context.resolve(xLabel(window.xMax))
        let minWidth = minLabel.measure(in: size).width
        let maxWidth = maxLabel.measure(in: size).width
        var grid = Path()
        for x in window.ticks(horizontal: true, sparse: thermal) {
            let screen = px(x)
            grid.move(to: CGPoint(x: screen, y: 0)); grid.addLine(to: CGPoint(x: screen, y: size.height))
            let label = context.resolve(xLabel(x)), labelWidth = context.resolve(xLabel(x)).measure(in: size).width
            if screen > minWidth + 12, screen + labelWidth + 12 < size.width-maxWidth {
                context.draw(label, at: CGPoint(x: screen+3, y: labelY), anchor: .leading)
            }
        }
        for y in window.ticks(horizontal: false, sparse: thermal) {
            let screen = py(y)
            grid.move(to: CGPoint(x: 0, y: screen)); grid.addLine(to: CGPoint(x: size.width, y: screen))
            if y != 0, screen < size.height - (thermal ? 40 : 20) {
                context.draw(Text(window.axisLabel(y)).font(labelFont).foregroundColor(labelColor), at: CGPoint(x: min(size.width-30, max(5, window.horizontalScale == .linear ? px(0)+5 : 5)), y: max(thermal ? 18 : 6,screen-(thermal ? 18 : 6))), anchor: .leading)
            }
        }
        if thermal {
            // Sparse black dots survive the thermal export's monochrome threshold.
            context.stroke(grid, with: .color(.black), style: StrokeStyle(lineWidth: 1, dash: [1, 7]))
            context.stroke(Path(CGRect(origin: .zero, size: size)), with: .color(.black), lineWidth: 2)
        } else { context.stroke(grid, with: .color(.secondary.opacity(0.18)), lineWidth: 0.5) }
        var axes = Path()
        if window.xMin <= 0, window.xMin + window.spanX >= 0 { axes.move(to: CGPoint(x: px(0), y: 0)); axes.addLine(to: CGPoint(x: px(0), y: size.height)) }
        if window.yMin <= 0, window.yMin + window.spanY >= 0 { axes.move(to: CGPoint(x: 0, y: py(0))); axes.addLine(to: CGPoint(x: size.width, y: py(0))) }
        context.stroke(axes, with: .color(thermal ? .black : .secondary), lineWidth: thermal ? 2 : 1)
        for (index, equation) in equations.enumerated() where equation.visible && equation.definitionName == nil {
            for curve in curves.filter({ $0.id == equation.id }) {
                var path = Path()
                for segment in curve.segments {
                    for (offset, point) in segment.enumerated() {
                        let point = CGPoint(x: px(point.x), y: py(point.y))
                        if offset == 0 { path.move(to: point) } else { path.addLine(to: point) }
                    }
                }
                let color = monochrome ? Color.black : colors[(index+curve.variant) % colors.count]
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: thermal ? 3 : 2, dash: monochrome ? Self.lineDash(for: curve, in: curves) : []))
                if let x = traceX, let y = curve.evaluate?(x), window.yFraction(y).isFinite {
                    let circle = Path(ellipseIn: CGRect(x: px(x)-4, y: py(y)-4, width: 8, height: 8))
                    context.fill(circle, with: .color(color))
                }
            }
        }
        for (index, marker) in (window.markers ?? []).enumerated() where marker >= window.xMin && marker <= window.xMax {
            let x = px(marker)
            var line = Path(); line.move(to: CGPoint(x: x,y: 0)); line.addLine(to: CGPoint(x: x,y: size.height))
            context.stroke(line, with: .color(monochrome ? .black : .orange), style: StrokeStyle(lineWidth: thermal ? 2 : 1.5, dash: [6,4]))
            context.draw(Text("M\(index+1): " + window.axisLabel(marker)).font(.system(size: thermal ? 24 : 11, weight: .semibold)).foregroundColor(monochrome ? .black : .orange), at: CGPoint(x: min(size.width-55,max(55,x)),y: CGFloat(index % 3)*CGFloat(thermal ? 28 : 15)+CGFloat(thermal ? 20 : 12)))
        }
        // Keep both bounds inside the plot even when they are not regular grid ticks.
        context.draw(minLabel, at: CGPoint(x: 3, y: labelY), anchor: .leading)
        context.draw(maxLabel, at: CGPoint(x: size.width-3, y: labelY), anchor: .trailing)
    }
}

struct GraphLegendEntry: Identifiable {
    let id: String
    let label: String
    let color: Color
    var dash: [CGFloat] = []
    static func entries(equations: [GraphEquation], curves: [GraphCurve], monochrome: Bool = false, compact: Bool = false) -> [Self] {
        let plotCount = equations.filter { $0.visible && $0.definitionName == nil }.count
        return equations.enumerated().flatMap { index, equation -> [Self] in
            guard equation.visible, equation.definitionName == nil else { return [] }
            return curves.filter { $0.id == equation.id && $0.evaluate != nil }.map { curve in
                let label = curve.seriesLabel.map { (plotCount > 1 ? "\(index+1): " : "") + $0 } ?? (compact ? "\(index+1): \(equation.dependentVariable ?? "y")" : equation.expression)
                return Self(id: "\(equation.id)-\(curve.variant)", label: label,
                            color: monochrome ? .black : GraphPlotCanvas.colors[(index+curve.variant) % GraphPlotCanvas.colors.count],
                            dash: monochrome ? GraphPlotCanvas.lineDash(for: curve, in: curves) : [])
            }
        }
    }
}
private struct GraphLegendRow: View {
    let entry: GraphLegendEntry
    var body: some View {
        HStack(alignment: .center, spacing: 7) {
            Path { path in path.move(to: CGPoint(x: 0, y: 2)); path.addLine(to: CGPoint(x: 38, y: 2)) }
                .stroke(entry.color, style: StrokeStyle(lineWidth: 2, dash: entry.dash)).frame(width: 38, height: 4)
            Text(entry.label).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }.accessibilityElement(children: .combine)
    }
}

@MainActor enum GraphJPEGExport {
    static func write(equations: [GraphEquation], window: GraphWindow, curves: [GraphCurve], constants: [GraphConstant], monochrome: Bool = false, x3PaperWidth: Int? = nil) throws -> URL {
        if let width = x3PaperWidth, ![50, 80].contains(width) { throw CalculationError(message: "Choose a 50 mm or 80 mm roll for the X3 preset.") }
        let thermal = x3PaperWidth != nil
        let blackAndWhite = monochrome || thermal
        // Paper dimensions and 300 DPI follow ORGBRO's X3 specification; 2 mm margins are layout padding.
        let width = x3PaperWidth.map { (Double($0) * 300 / 25.4).rounded() } ?? 1000
        let entries = GraphLegendEntry.entries(equations: equations, curves: curves, monochrome: blackAndWhite)
        let content = VStack(alignment: .leading, spacing: thermal ? 22 : 18) {
            Text("Clockwork Calc · Plot").font(.system(size: thermal ? 34 : 24, weight: .semibold))
            GraphPlotCanvas(equations: equations, window: window, curves: curves, monochrome: blackAndWhite, thermal: thermal)
                .frame(height: thermal ? width * 0.8 : 620)
                .background(blackAndWhite ? Color.white : Color(white: 0.10))
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: thermal ? 1 : 2), alignment: .leading, spacing: thermal ? 16 : 10) {
                ForEach(entries) { entry in GraphLegendRow(entry: entry).font(.system(size: thermal ? 30 : 17)) }
            }
            Text("\(window.inputName) (\(window.horizontalScale.rawValue)): \(window.axisLabel(window.xMin)) to \(window.axisLabel(window.xMax))    \(window.outputName) (\(window.verticalScale.rawValue)): \(window.axisLabel(window.yMin)) to \(window.axisLabel(window.yMax))")
                .font(.system(size: thermal ? 28 : 14)).foregroundStyle(thermal ? Color.black : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: thermal ? 12 : 7) {
                ForEach(Array(equations.enumerated()).filter { $0.element.visible || $0.element.definitionName != nil }, id: \.element.id) { index, equation in
                    Text("\(index+1): \(equation.expression)").font(.system(size: thermal ? 28 : 15, design: .monospaced)).fixedSize(horizontal: false, vertical: true)
                }
                if !constants.isEmpty {
                    Text(constants.map { $0.name + " = " + String(format: "%.6g", $0.value) }.joined(separator: "   ·   "))
                        .font(.system(size: thermal ? 28 : 15, design: .monospaced)).fixedSize(horizontal: false, vertical: true)
                }
            }
        }.padding(thermal ? 24 : 28).frame(width: width)
            .background(blackAndWhite ? Color.white : Color.black).foregroundStyle(blackAndWhite ? Color.black : Color.white)
            .environment(\.colorScheme, blackAndWhite ? .light : .dark)
        let renderer = ImageRenderer(content: content)
        renderer.scale = thermal ? 1 : 2
        renderer.isOpaque = true
        guard var image = renderer.uiImage?.cgImage else {
            throw CalculationError(message: "The plot image could not be created. Please try again.")
        }
        if blackAndWhite {
            guard let gray = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width,
                                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else {
                throw CalculationError(message: "The print image could not be created.")
            }
            gray.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            if thermal, let pixels = gray.data?.assumingMemoryBound(to: UInt8.self) {
                for index in 0..<(gray.bytesPerRow * image.height) { pixels[index] = pixels[index] < 200 ? 0 : 255 }
            }
            guard let converted = gray.makeImage() else { throw CalculationError(message: "The print image could not be created.") }
            image = converted
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Clockwork-Calc-Plot-" + UUID().uuidString + ".jpg")
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil) else {
            throw CalculationError(message: "The JPEG file could not be created.")
        }
        let dpi = thermal ? 300 : 144
        let properties: [CFString: Any] = [kCGImageDestinationLossyCompressionQuality: thermal ? 1.0 : 0.95,
                                         kCGImagePropertyDPIWidth: dpi, kCGImagePropertyDPIHeight: dpi,
                                         kCGImagePropertyJFIFDictionary: [kCGImagePropertyJFIFXDensity: dpi, kCGImagePropertyJFIFYDensity: dpi, kCGImagePropertyJFIFDensityUnit: 1]]
        CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            try? FileManager.default.removeItem(at: url)
            throw CalculationError(message: "The JPEG file could not be saved.")
        }
        return url
    }

}
private struct GraphExportFile: Identifiable {
    let id = UUID()
    let url: URL
}
private struct GraphShareSheet: UIViewControllerRepresentable {
    let url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

private struct GraphAxesEditor: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var window: GraphWindow
    @State private var original: GraphWindow
    @State private var fields: [String]
    @State private var xLocked: Bool
    @State private var yLocked: Bool
    @State private var xScale: GraphAxisScale
    @State private var yScale: GraphAxisScale
    @State private var engineering: Bool
    @State private var markerText: String
    @State private var active: Int?
    @State private var numericSelection = NSRange(location: 0, length: 0)
    @State private var error: String?
    private let labels = ["X min", "X max", "Y min", "Y max"]
    private var edits: [String] { fields + [xScale.rawValue,yScale.rawValue,String(engineering),markerText,String(xLocked),String(yLocked)] }
    init(window: Binding<GraphWindow>) {
        _window = window
        let initial = window.wrappedValue
        _original = State(initialValue: initial)
        _fields = State(initialValue: [initial.xMin,initial.xMax,initial.yMin,initial.yMax].map { String(format: "%.12g", $0) })
        _xLocked = State(initialValue: initial.xLocked ?? false); _yLocked = State(initialValue: initial.yLocked ?? false)
        _xScale = State(initialValue: initial.horizontalScale); _yScale = State(initialValue: initial.verticalScale)
        _engineering = State(initialValue: initial.engineeringLabels ?? false)
        _markerText = State(initialValue: (initial.markers ?? []).map { initial.axisLabel($0) }.joined(separator: ", "))
    }
    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Axes & markers").font(.headline); Spacer()
                Button("Done") { dismiss() }.disabled(error != nil).accessibilityIdentifier("applyGraphAxes")
            }
            ForEach(0..<2) { axis in
                HStack(spacing: 6) {
                    axisLockButton(axis)
                    ForEach(0..<2) { bound in
                        let index = axis*2+bound
                        QuickNumberEntry(text: $fields[index], active: $active, selection: $numericSelection, index: index,
                                         style: .keyboard, placeholder: labels[index], label: labels[index], identifier: "graphAxis\(index)").frame(height: 32)
                    }
                }
                Picker(axis == 0 ? "Horizontal scale" : "Vertical scale", selection: axis == 0 ? $xScale : $yScale) {
                    ForEach(GraphAxisScale.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented)
            }
            Toggle("Engineering labels (100M, 100G)", isOn: $engineering).font(.caption)
            TextField("X markers, e.g. 100M, 100G", text: $markerText)
                .textFieldStyle(.roundedBorder).textInputAutocapitalization(.never).autocorrectionDisabled()
                .accessibilityIdentifier("graphMarkers")
            Text(error ?? "Tap X or Y to lock its pan and zoom. Log / octave bounds must be positive.")
                .font(.caption2).foregroundStyle(error == nil ? Color.secondary : .red).fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Cancel") { window = original; dismiss() }; Spacer()
                Button("Reset") { xScale = .linear; yScale = .linear; fields = ["-10","10","-10","10"]; markerText = "" }
            }.font(.caption)
        }.padding(12)
            .onChange(of: edits) { _, _ in apply() }
    }
    private func axisLockButton(_ axis: Int) -> some View {
        let name = axis == 0 ? "X" : "Y"
        let locked = axis == 0 ? xLocked : yLocked
        return Button {
            CalculatorHaptics.keyPress()
            if axis == 0 { xLocked.toggle() } else { yLocked.toggle() }
        } label: {
            HStack(spacing: 4) {
                Text(name).font(.callout.bold())
                Image(systemName: locked ? "lock.fill" : "lock.open")
                    .font(.caption2)
            }
            .frame(width: 52, height: 44)
            .foregroundStyle(locked ? Color.accentColor : Color.secondary)
            .background(locked ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(name) axis lock")
        .accessibilityValue(locked ? "Locked" : "Unlocked")
        .accessibilityHint(locked ? "Tap to allow panning and zooming this axis." : "Tap to prevent panning and zooming this axis.")
        .accessibilityIdentifier("graphAxisLock\(name)")
    }
    private func apply() {
        do {
            let numbers = try fields.map(GraphWindow.axisNumber)
            var candidate = try GraphWindow.bounds(xMin: numbers[0], xMax: numbers[1], yMin: numbers[2], yMax: numbers[3])
            candidate.xScale = xScale; candidate.yScale = yScale
            candidate.xLocked = xLocked; candidate.yLocked = yLocked
            guard candidate.isValid else { throw CalculationError(message: "Log and octave axes require minimum and maximum greater than zero.") }
            let markers = try markerText.split(separator: ",").map { try GraphWindow.axisNumber(String($0)) }
            guard markers.count <= 16 else { throw CalculationError(message: "Use at most 16 x-axis markers.") }
            candidate.engineeringLabels = engineering; candidate.markers = markers
            window = candidate; error = nil
        } catch { self.error = error.localizedDescription }
    }
}

private struct GraphConstantEditor: View {
    @Environment(\.dismiss) private var dismiss
    let constant: GraphConstant
    let usedNames: [String]
    let save: (GraphConstant) -> Void
    @State private var name: String
    @State private var fields: [String]
    @State private var active: Int?
    @State private var numericSelection = NSRange(location: 0, length: 0)
    @State private var error: String?
    private let labels = ["Value", "Minimum", "Maximum", "Step"]
    init(constant: GraphConstant, usedNames: [String], save: @escaping (GraphConstant) -> Void) {
        self.constant = constant; self.usedNames = usedNames; self.save = save
        _name = State(initialValue: constant.name)
        _fields = State(initialValue: [constant.value,constant.minimum,constant.maximum,constant.step].map { String(format: "%.12g", $0) })
    }
    var body: some View {
        NavigationStack {
            Form {
                Section("Constant") {
                    TextField("Name (a, b, gain…)", text: $name).textInputAutocapitalization(.never).autocorrectionDisabled().accessibilityIdentifier("graphConstantName")
                    ForEach(0..<4) { index in
                        HStack {
                            Text(labels[index])
                            QuickNumberEntry(text: $fields[index], active: $active, selection: $numericSelection, index: index,
                                             style: .keyboard, placeholder: labels[index], label: labels[index], identifier: "graphConstantField\(index)")
                                .frame(height: 34)
                        }
                    }
                }
                Text("Use the name in your function, for example a*sin(x). Moving the slider updates every curve that uses it.")
                if let error { Text(error).foregroundStyle(.red) }
            }
            .navigationTitle("Constant slider").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        do {
                            let numbers = try fields.map { text -> Double in
                                guard let value = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { throw CalculationError(message: "Enter a number in each field.") }
                                return value
                            }
                            var updated = constant
                            updated.name = name.trimmingCharacters(in: .whitespacesAndNewlines)
                            updated.value = numbers[0]; updated.minimum = numbers[1]; updated.maximum = numbers[2]; updated.step = numbers[3]
                            try updated.validate()
                            guard !usedNames.contains(updated.name) else { throw CalculationError(message: "A slider with this name already exists.") }
                            save(updated); dismiss()
                        } catch { self.error = error.localizedDescription }
                    }.accessibilityIdentifier("saveGraphConstant")
                }
            }
        }
    }
}

private struct GraphEquationOptions: View {
    @Environment(\.dismiss) private var dismiss
    let equation: GraphEquation
    let save: (GraphEquation) -> Void
    @State private var input: String
    @State private var output: String
    init(equation: GraphEquation, save: @escaping (GraphEquation) -> Void) {
        self.equation = equation; self.save = save
        _input = State(initialValue: equation.independentVariable ?? "x")
        _output = State(initialValue: equation.dependentVariable ?? "y")
    }
    private var valid: Bool {
        input != output && [input, output].allSatisfy {
            $0.range(of: "^[A-Za-z]{1,12}$", options: .regularExpression) != nil &&
            (["x", "y"].contains($0) || !GraphConstant.reserved.contains($0))
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Equation variables").font(.headline)
            Text("Independent · horizontal axis").font(.caption)
            TextField("x", text: $input).accessibilityLabel("Independent variable")
            Text("Dependent · vertical axis").font(.caption)
            TextField("y", text: $output).accessibilityLabel("Dependent variable")
            Text(valid ? "Applies only to this equation. Existing variable names are updated when saved." : "Use two distinct variable names. Functions and constants are reserved.")
                .font(.caption).foregroundStyle(valid ? Color.secondary : .red)
            HStack {
                Button("Cancel") { dismiss() }; Spacer()
                Button("Save") {
                    save(GraphWindow().renamed([equation], input: input, output: output)[0]); dismiss()
                }.disabled(!valid)
            }
        }.textFieldStyle(.roundedBorder).textInputAutocapitalization(.never).autocorrectionDisabled().padding()
    }
}
