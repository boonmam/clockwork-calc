import SwiftUI

struct CalculatorView: View {
    @EnvironmentObject private var model: CalculatorModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var modeTransitioning = false
    @State private var retainsGraphDuringExit = false
    @State private var historyPresented = false
    @State private var aboutPresented = false
    @State private var keyboardVisible = false
    @State private var matrixPresented = false
    @State private var notesPresented = false
    @State private var variablesPresented = false
    @State private var casVariablesPresented = false
    @State private var networkMode = false
    @State private var graphMode = false
    @State private var transferDraft: GraphTransferDraft?
    @StateObject private var programmer = ProgrammerModel()
    @State private var quickCalcMode = false
    @State private var conversionMode = false
    @State private var programmerMode = false
    @State private var verticalToolbar = false
    @AppStorage("casKeypadVariable") private var keypadVariable = "x"
    private var keys: [String] {
        if model.mode == .cas {
            return ["x", "y", "z", "AC", "⌫",
                    "abc", "[", "]", ",", ";",
                    "ƒ", "√", "^", "EE", "÷",
                    "7", "8", "9", "π", "×",
                    "4", "5", "6", "Ans", "−",
                    "1", "2", "3", "(", "+",
                    "0", ".", "Run", ")", "="]
        }
        return ["sin", "cos", "tan", "AC", "⌫",
         "ln", "√", "^", "EE", "÷",
         "7", "8", "9", "π", "×",
         "4", "5", "6", "Ans", "−",
         "1", "2", "3", "(", "+",
         "0", ".", "to", ")", "="]
    }

    var body: some View {
        NavigationStack {
            calculator
        }
        .sheet(isPresented: $historyPresented) { NavigationStack { HistoryView(onRecall: { selectMode(model.mode.rawValue) }).navigationTitle("History").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { historyPresented = false } } } } }
        .sheet(isPresented: $aboutPresented) { AboutView() }
        .sheet(item: $transferDraft) { GraphTransferView(source: $0.source) }
        .onChange(of: model.graphTransfer) { _, rows in if !rows.isEmpty { selectMode("graph") } }
        .onChange(of: model.expression) { old, new in
            if model.mode == .cas, !CASSolveInput.isPlainEquation(old), CASSolveInput.isPlainEquation(new) { model.casSolve = true }
        }
        .alert("Calculation notes", isPresented: $notesPresented) { Button("Done", role: .cancel) {} } message: {
            Text(model.result?.warnings.joined(separator: "\n\n") ?? "")
        }
        .sheet(isPresented: $matrixPresented) { MatrixEditor { text in model.mode = .cas; model.insert(text) } }
    }
    private var calculationSettings: some View {
        VStack(spacing: 12) {
            HStack {
                Menu {
                    Picker("Result format", selection: Binding(get: { model.notation }, set: model.setNotation)) {
                        ForEach(ResultNotation.allCases, id: \.self) { notation in
                            Text(notation.title).tag(notation)
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Text(model.notation.title).lineLimit(1).minimumScaleFactor(0.6)
                        Image(systemName: "chevron.up.chevron.down").font(.caption2)
                    }
                }.accessibilityLabel("Result format").accessibilityValue(model.notation.title)
                    .accessibilityIdentifier("resultNotation").disabled(model.busy)
                Spacer(minLength: 12)
                if model.mode == .cas {
                    Text("Radians · symbolic").font(.caption).foregroundStyle(.secondary)
                } else { Picker("Angle unit", selection: $model.degrees) {
                    Text("RAD").tag(false); Text("DEG").tag(true)
                }.pickerStyle(.segmented).frame(width: 125) }
            }
        }
    }
    private var casControls: some View {
        VStack(spacing: 8) {
            Picker("CAS action", selection: $model.casSolve) {
                Text("Solve").tag(true)
                Text("Evaluate").tag(false)
            }.pickerStyle(.segmented).accessibilityIdentifier("casAction")
            if model.casSolve {
                HStack {
                    Button { casVariablesPresented = true } label: {
                        HStack(spacing: 5) {
                            Text("Find: \(model.effectiveCASVariables.isEmpty ? "choose variables" : model.effectiveCASVariables)")
                                .lineLimit(1).minimumScaleFactor(0.7)
                            Image(systemName: "chevron.down").font(.caption2)
                        }
                    }.buttonStyle(.bordered).accessibilityIdentifier("casVariablePicker")
                        .accessibilityValue(model.effectiveCASVariables)
                        .popover(isPresented: $casVariablesPresented) {
                            casVariableOptions.frame(width: 300).padding(14).presentationCompactAdaptation(.popover)
                        }
                    Spacer(minLength: 8)
                    Button { model.addCASEquation() } label: { Label("Add equation", systemImage: "plus") }
                        .font(.subheadline).accessibilityIdentifier("casAddEquation")
                }
            } else {
                Button("Evaluate simplifies expressions · Solve finds unknowns") { model.casSolve = true }
                    .font(.caption).frame(maxWidth: .infinity, alignment: .leading)
            }
        }.disabled(model.busy).calculatorAnimate(value: model.casSolve)
    }
    private var casVariableOptions: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("Unknown variables").font(.headline); Spacer(); Button("Done") { casVariablesPresented = false }.accessibilityIdentifier("casVariablesDone") }
            Text("Choose the variables whose values you want to find.").font(.subheadline).foregroundStyle(.secondary)
            HStack {
                TextField("Names, separated by commas", text: Binding(get: { model.effectiveCASVariables }, set: { model.casVariables = $0 }))
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder).accessibilityIdentifier("casVariables")
                Button("Auto") { model.casAutoVariables = true }
                    .buttonStyle(.bordered).tint(model.casAutoVariables ? Color.calculatorAccent : .secondary)
                    .accessibilityIdentifier("casAutoVariables")
            }
            ScrollView {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 8) {
                    ForEach(model.casVariableChoices, id: \.self) { variable in
                        let selected = model.effectiveCASVariables.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) }.contains(variable)
                        Button { model.toggleCASSolveVariable(variable) } label: {
                            HStack(spacing: 4) { if selected { Image(systemName: "checkmark") }; Text(variable) }.frame(maxWidth: .infinity)
                        }.buttonStyle(.bordered).tint(selected ? Color.calculatorAccent : .secondary)
                            .accessibilityIdentifier("casSolveFor_\(variable)")
                            .accessibilityValue(selected ? "Selected" : "Not selected")
                    }
                }
            }.frame(maxHeight: 130)
            Text("Auto finds unknowns; saved variables stay coefficients unless selected here. Systems support up to eight linear equations.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
    private var casCalculateButton: some View {
            Button {
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                model.calculate()
            } label: {
                HStack { if model.busy { ProgressView() }; Text(model.casSolve ? "Solve" : "Evaluate") }
                    .frame(maxWidth: .infinity)
            }.buttonStyle(.borderedProminent).foregroundStyle(Color.calculatorAccentText).disabled(model.busy || model.expression.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("casCalculate")
    }
    private var resultPanel: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Expression").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Spacer()
                    Menu {
                        Button("Graph expression") { transferDraft = GraphTransferDraft(source: model.expression) }
                        if let result = model.result { Button("Graph result") { transferDraft = GraphTransferDraft(source: result.text) } }
                    } label: { Label("Graph", systemImage: "chart.xyaxis.line") }
                        .font(.caption).disabled(model.expression.isEmpty).accessibilityIdentifier("sendToGraph")
                    Text(model.mode == .cas ? "SYMBOLIC" : "CALCULATOR")
                        .font(.system(size: 10, weight: .semibold, design: .rounded)).tracking(1)
                        .foregroundStyle(Color.calculatorAccent)
                }.padding(.horizontal, 16).padding(.top, 16)
                Group {
                    if model.mode == .cas && model.casSolve { casEquationInputs }
                    else { expressionInput }
                }.padding(.horizontal, 8).id("expressionEntry")
                if model.mode == .cas { casCalculateButton.padding(.horizontal, 16).padding(.bottom, 12) }
                if let result = model.result {
                    Divider().padding(.horizontal, 16)
                    MathView(calculation: result).frame(height: 240).id("calculationOutput")
                    HStack {
                        if model.busy { ProgressView().controlSize(.small) }
                        Spacer()
                        if model.mode == .calculator || model.mode == .cas {
                            Button("Save Ans") { variablesPresented = true }.accessibilityIdentifier("saveAnswer")
                        }
                        Button { model.insert("(" + result.text + ")") } label: { Label("Use result", systemImage: "arrow.down.left") }
                        Button { UIPasteboard.general.string = result.text } label: { Label("Copy", systemImage: "doc.on.doc") }
                            .accessibilityIdentifier("copyResult").accessibilityValue(result.text)
                    }.font(.caption).buttonStyle(.borderless).padding(.horizontal, 16).padding(.bottom, 12)
                } else {
                    HStack(spacing: 8) {
                        Image(systemName: "equal.circle")
                        Text(model.error == nil ? "Enter an expression to calculate." : "Correct the expression, then calculate again.")
                    }.font(.callout).foregroundStyle(.secondary)
                        .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .modifier(CalculatorPanel())
            .layoutPriority(1)
            if model.busy && model.mode == .cas { Button("Cancel calculation", action: model.cancelCalculation).accessibilityIdentifier("cancelCalculation") }
            if let error = model.error {
                Label(error, systemImage: "exclamationmark.circle").font(.callout).foregroundStyle(.red)
                    .accessibilityIdentifier("calculationError").frame(maxWidth: .infinity, alignment: .leading)
            } else if let warning = model.result?.warnings.first {
                Button { notesPresented = true } label: {
                    Label(warning, systemImage: "info.circle").font(.caption).lineLimit(2)
                }.buttonStyle(.plain).foregroundStyle(.secondary).accessibilityIdentifier("calculationNotes")
            }
        }
    }
    private var expressionInput: some View {
            HStack(alignment: .center, spacing: 8) {
                ExpressionEditor(text: $model.expression, selection: $model.selection, keyboardVisible: $keyboardVisible, calculate: model.calculate, onFocus: model.beginEditingExpression)
                    .frame(height: model.mode == .cas ? max(keyboardVisible ? 90 : 64, min(170, 28 * CGFloat(model.expression.components(separatedBy: "\n").count) + 24)) : (keyboardVisible ? 90 : 64))
                if !keyboardVisible {
                    Button { keyboardVisible = true } label: {
                        Image(systemName: "keyboard")
                    }.accessibilityLabel("Show keyboard")
                }
                if keyboardVisible {
                    Button { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } label: { Image(systemName: "keyboard.chevron.compact.down").font(.title2) }.accessibilityLabel("Hide keyboard")
                }
            }.padding(.horizontal, 4)
    }
    private var casEquationInputs: some View {
        VStack(spacing: 8) {
            ForEach(model.casEquationRanges.indices, id: \.self) { index in
                let active = model.activeCASEquation == index
                HStack(spacing: 4) {
                    Text("\(index + 1)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                        .frame(width: 20)
                    ExpressionEditor(
                        text: Binding(get: { model.casEquation(at: index) }, set: { model.setCASEquation($0, at: index) }),
                        selection: Binding(get: {
                            let ranges = model.casEquationRanges
                            guard ranges.indices.contains(index) else { return NSRange(location: 0, length: 0) }
                            let range = ranges[index]
                            let start = active ? min(max(0, model.selection.location - range.location), range.length) : range.length
                            return NSRange(location: start, length: active ? min(model.selection.length, range.length - start) : 0)
                        }, set: { local in
                            let ranges = model.casEquationRanges
                            guard ranges.indices.contains(index) else { return }
                            model.selection = NSRange(location: ranges[index].location + local.location, length: local.length)
                        }),
                        keyboardVisible: Binding(get: { active && keyboardVisible }, set: { if model.activeCASEquation == index { keyboardVisible = $0 } }),
                        calculate: model.calculate,
                        accessibilityIdentifier: index == 0 ? "expressionEditor" : "casEquation_\(index)", accessibilityLabel: "Equation \(index + 1)",
                        onFocus: { model.selectCASEquation(index) })
                        .frame(height: 64)
                    Button {
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { model.removeCASEquation(at: index) }
                        CalculatorHaptics.keyPress()
                    } label: { Image(systemName: "trash").frame(width: 40, height: 44) }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                        .accessibilityLabel("Delete equation \(index + 1)").accessibilityIdentifier("casDeleteEquation_\(index)")
                }
                .background(Color.primary.opacity(0.035), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).stroke(active ? Color.calculatorAccent : Color.primary.opacity(0.12), lineWidth: active ? 1.5 : 1))
                .id("casRow_\(index)")
            }
            HStack {
                Spacer()
                Button {
                    if keyboardVisible { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
                    else { keyboardVisible = true }
                } label: { Label(keyboardVisible ? "Hide keyboard" : "Keyboard", systemImage: keyboardVisible ? "keyboard.chevron.compact.down" : "keyboard") }
                    .font(.caption).accessibilityLabel(keyboardVisible ? "Hide keyboard" : "Show keyboard")
            }
        }.padding(.vertical, 10).padding(.horizontal, 4)
    }
    private func keypad(keyHeight: CGFloat) -> some View {
        Group {
            if !keyboardVisible {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                    ForEach(keys, id: \.self) { key in
                        if key == "abc" || key == "ƒ" {
                            Menu {
                                if key == "abc" {
                                    ForEach(["x", "y", "z", "u", "v", "t", "a", "b", "c", "n", "α", "β", "θ", "φ"], id: \.self) { variable in
                                        Button(variable) { model.insert(variable); CalculatorHaptics.keyPress() }
                                    }
                                    Button("Subscript _") { model.insert("_") }
                                } else {
                                    Section("Algebra") {
                                        ForEach(["simplify", "expand", "factor", "subst"], id: \.self) { function in
                                            Button(function) { model.insert(function + "("); CalculatorHaptics.keyPress() }
                                        }
                                    }
                                    Section("Trigonometry") {
                                        ForEach(["sin", "cos", "tan", "asin", "acos", "atan"], id: \.self) { function in
                                            Button(function) { model.insert(function + "("); CalculatorHaptics.keyPress() }
                                        }
                                    }
                                    Section("Functions and calculus") {
                                        ForEach(["ln", "log", "exp", "abs", "diff", "integrate", "matrix"], id: \.self) { function in
                                            Button(function) { model.insert(function + "("); CalculatorHaptics.keyPress() }
                                        }
                                    }
                                }
                            } label: {
                                CalculatorKeyLabel(title: key == "abc" ? "Vars" : key, height: keyHeight, accent: true)
                            }.buttonStyle(CalculatorKeyStyle()).accessibilityIdentifier("key_\(key)")
                                .accessibilityLabel(key == "abc" ? "More variables and subscripts" : "Functions")
                        } else {
                        Button { press(key) } label: {
                            CalculatorKeyLabel(title: key == "to" ? "Units" : key == "x" ? keypadVariable : key == ";" ? "New Eq" : key == "Run" ? (model.casSolve ? "Solve" : "Evaluate") : key,
                                               height: keyHeight, accent: isOperator(key), prominent: key == "Run" || key == "=" && model.mode != .cas)
                        }.buttonStyle(CalculatorKeyStyle()).accessibilityLabel(key == "x" ? keypadVariable : key == "Run" ? (model.casSolve ? "Solve" : "Evaluate") : key == "=" && model.mode == .cas ? "Insert equals sign" : accessibilityName(key)).accessibilityIdentifier("key_\(key)")
                            .disabled((key == "=" || key == "Run") && model.busy)
                            .contextMenu {
                                if key == "x" {
                                    ForEach(["x", "y", "z", "u", "v", "t", "a", "b", "c", "n"], id: \.self) { variable in
                                        Button(variable) { keypadVariable = variable; CalculatorHaptics.keyPress() }
                                            .accessibilityIdentifier("casVariable_\(variable)")
                                    }
                                }
                            }
                            .accessibilityHint(key == "x" ? "Touch and hold to choose a variable" : "")
                        }
                    }
                }
            } else if model.mode != .cas {
                Button(action: model.calculate) { HStack { if model.busy { ProgressView() }; Text("Calculate").bold() }.frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent).disabled(model.busy).accessibilityIdentifier("calculateButton")
            }        }
    }
    private struct EditState: Equatable {
        let expression: String
        let solve: Bool
        let variables: String
        let autoVariables: Bool
        let degrees: Bool
        let notation: ResultNotation
    }
    private var editState: EditState {
        EditState(expression: model.expression, solve: model.casSolve, variables: model.casVariables, autoVariables: model.casAutoVariables, degrees: model.degrees, notation: model.notation)
    }
    private func calculatorContent(size: CGSize) -> some View {
        CalculatorWorkspace(showsKeypad: !keyboardVisible) { _ in
            VStack(spacing: 12) {
                calculationSettings
                Button { variablesPresented.toggle() } label: {
                    Label("Variables · \(model.storedVariables.count)", systemImage: "tray.full")
                }.buttonStyle(CalculatorKeyStyle()).foregroundStyle(Color.calculatorAccent).accessibilityIdentifier("storedVariables")
                ScrollViewReader { scroll in
                    ScrollView {
                        VStack(spacing: 12) {
                            if model.mode == .cas { casControls }
                            resultPanel
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize).accessibilityIdentifier("resultScroll")
                    .onChange(of: model.result?.id) { _, id in
                        guard model.mode == .cas, id != nil else { return }
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.25)) { scroll.scrollTo("calculationOutput", anchor: .center) }
                    }
                    .onChange(of: model.expression) { _, _ in
                        guard model.mode == .cas, model.result != nil else { return }
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { scroll.scrollTo("expressionEntry", anchor: .top) }
                    }
                    .onChange(of: model.activeCASEquation) { _, index in
                        guard model.mode == .cas, model.casSolve else { return }
                        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { scroll.scrollTo("casRow_\(index)", anchor: .center) }
                    }
                }
                if variablesPresented {
                    StoredVariablesView { variablesPresented = false }
                        .transition(.opacity.combined(with: .move(edge: .bottom)))
                }
            }
            .calculatorAnimate(value: variablesPresented)
        } keypad: { pad in
            let rows = CGFloat(keys.count / 5)
            keypad(keyHeight: max(0, (pad.height - (rows - 1) * 8) / rows))
        }
        .undoable(editState, enabled: !model.busy) { saved in
            model.expression = saved.expression
            model.selection = NSRange(location: saved.expression.utf16.count, length: 0)
            model.casSolve = saved.solve; model.casVariables = saved.variables; model.degrees = saved.degrees
            model.casAutoVariables = saved.autoVariables
            model.beginEditingExpression(); model.error = nil
            if model.notation != saved.notation { model.setNotation(saved.notation) }
        }
        .padding(.horizontal, CalculatorDesign.inset).padding(.bottom, 12)
        .frame(width: size.width, height: size.height)
        .background(Color(uiColor: .systemBackground))
    }
    private var selectedMode: String {
        networkMode ? "network" : graphMode ? "graph" : quickCalcMode ? "quick" : programmerMode ? "programmer" : conversionMode ? "conversion" : model.mode.rawValue
    }
    private var calculator: some View {
        GeometryReader { geometry in
            KeypadMorphHost(mode: selectedMode) {
                ZStack {
                    if !graphMode {
                        Group {
                            if networkMode { ComponentNetworkView() }
                            else if quickCalcMode { QuickCalcView() }
                            else if programmerMode { ProgrammerView(model: programmer) }
                            else if conversionMode { UnitConverterView() }
                            else { calculatorContent(size: geometry.size) }
                        }
                        .environment(\.keypadMorphMode, selectedMode)
                        .id(selectedMode)
                        .transition(.identity)
                    }
                    if graphMode || retainsGraphDuringExit {
                        GraphingView()
                            .environment(\.keypadMorphMode, "graph")
                            .opacity(graphMode ? 1 : 0)
                            .allowsHitTesting(graphMode)
                            .accessibilityHidden(!graphMode)
                            .animation(reduceMotion ? nil : .easeInOut(duration: KeypadMorphTiming.duration), value: graphMode)
                    }
                }
            }
            .clipped()
        }
        .environment(\.calculatorModeTransitioning, modeTransitioning)
        .task(id: selectedMode) {
            if graphMode { retainsGraphDuringExit = true }
            modeTransitioning = !reduceMotion
            if !reduceMotion {
                try? await Task.sleep(for: .milliseconds(820))
                guard !Task.isCancelled else { return }
            }
            modeTransitioning = false
            if !graphMode { retainsGraphDuringExit = false }
        }
        .modifier(CalculatorFoldReader())
        .background {
            if #available(iOS 27.1, *) { ToolbarEdgeReader() }
        }
        .onPreferenceChange(VerticalToolbarPreference.self) { verticalToolbar = $0 }
        .navigationTitle("Clockwork Calc").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if verticalToolbar {
                ToolbarItem(placement: .topBarLeading) { sideModeMenu }
                if #available(iOS 26.0, *) {
                    ToolbarSpacer(.fixed, placement: .topBarLeading)
                }
            }
            ToolbarItem(placement: .topBarLeading) {
                Button { historyPresented = true } label: { Image(systemName: "clock.arrow.circlepath") }.accessibilityLabel("History")
            }
            ToolbarItem(placement: .topBarTrailing) {
                if !verticalToolbar { modePicker }
            }
            ToolbarItemGroup(placement: .topBarTrailing) {
                Menu {
                    Button("Fractions") { showExample("1/2 + 1/3", mode: .calculator) }
                    Section("Computer algebra") {
                        Button("Expand polynomial") { showExample("expand((x+1)^3)", mode: .cas) }
                        Button("Factor polynomial") { showExample("factor(x^2-1)", mode: .cas) }
                        Button("Symbolic integral") { showExample("integrate(x^2*sin(x),x)", mode: .cas) }
                        Button("Infinite interval") { showExample("integrate(exp(-x),x,0,Infinity)", mode: .cas) }
                        Button("Singular endpoint") { showExample("integrate(1/sqrt(x),x,0,1)", mode: .cas) }
                        Button("Definite integral") { showExample("integrate(x^2,x,0,1)", mode: .cas) }
                        Button("Numerical integral") { showExample("nint(exp(-x^2),x,0,1)", mode: .cas) }
                        Button("Matrix inverse") { showExample("invert(matrix([1,2],[3,4]))", mode: .cas) }
                        Button("Linear system") { showExample("linsolve([x+y=3,x-y=1],[x,y])", mode: .cas) }
                        Button("Insert a matrix…") { matrixPresented = true }
                    }
                    Button("Unit conversion") { showExample("5 ft + 3 in to cm", mode: .calculator) }
                    Button("Solve an equation") { showExample("solve(x^2 = 9, x)", mode: .cas) }
                    Button("Differentiate") { showExample("diff(x^3, x)", mode: .cas) }
                    Button("Complex numbers") { showExample("sqrt(-1)") }
                } label: { Image(systemName: "sparkles") }.accessibilityLabel("Examples")
                Button { aboutPresented = true } label: { Image(systemName: "info.circle") }.accessibilityLabel("About")
            }
        }
    }
    private var sideModeMenu: some View {
        Menu {
            Button("Calculator") { selectMode("calculator") }
            Button("CAS") { selectMode("cas") }
            Button("Unit converter") { selectMode("conversion") }
            Button("Programmer") { selectMode("programmer") }
            Button("Quick Calc") { selectMode("quick") }
            Button("Graphing") { selectMode("graph") }
            Button("Series / parallel") { selectMode("network") }
        } label: { Image(systemName: "square.grid.2x2") }
            .accessibilityLabel("Calculation mode")
            .accessibilityIdentifier("calculationMode")
            .disabled(model.busy)
    }
    private func selectMode(_ value: String) {
        if value != selectedMode { modeTransitioning = !reduceMotion }
        keyboardVisible = false
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        networkMode = value == "network"
        graphMode = value == "graph"
        quickCalcMode = value == "quick"
        programmerMode = value == "programmer"
        conversionMode = value == "conversion"
        if let mode = CalculationMode(rawValue: value) { model.mode = mode }
    }
    private func showExample(_ expression: String, mode: CalculationMode? = nil) {
        selectMode((mode ?? model.mode).rawValue)
        model.example(expression, mode: mode)
    }
    private var modePicker: some View {
        Picker("Calculation mode", selection: Binding<String>(
            get: { networkMode ? "network" : graphMode ? "graph" : quickCalcMode ? "quick" : programmerMode ? "programmer" : conversionMode ? "conversion" : model.mode.rawValue },
            set: selectMode)) {
                Text("Calculator").tag("calculator")
                Text("CAS").tag("cas")
                Text("Unit converter").tag("conversion")
                Text("Programmer").tag("programmer")
                Text("Quick Calc").tag("quick")
                Text("Graphing").tag("graph")
                Text("Series / parallel").tag("network")
            }.pickerStyle(.menu).disabled(model.busy).accessibilityIdentifier("calculationMode")
    }
    private func isOperator(_ key: String) -> Bool { ["÷", "×", "−", "+", "^", "√", "to", "AC", "⌫", "EE", "=", ";", ",", "[", "]"].contains(key) }
    private func accessibilityName(_ key: String) -> String {
        if key == "AC", model.mode == .cas, model.casSolve { return "Clear all equations" }
        return ["to":"Convert units", "EE":"Enter exponent, times ten to the power", "÷":"Divide", "×":"Multiply", "−":"Subtract", "+":"Add", "=":"Equals", "⌫":"Backspace", "AC":"Clear expression", "√":"Square root", "^":"Power", "Ans":"Last answer", ";":"Add equation", ",":"Comma", "[":"Open bracket", "]":"Close bracket"][key] ?? key
    }
    private func press(_ key: String) {
        CalculatorHaptics.keyPress()
        switch key {
        case "Run": model.calculate()
        case ";": model.addCASEquation()
        case "=":
            if model.mode == .cas { model.insert("=") } else { model.calculate() }
        case "AC": model.clear()
        case "EE": model.insertExponent()
        case "⌫": model.backspace()
        case "Ans": model.insertLastAnswer()
        case "√": model.insert("sqrt(")
        case "sin", "cos", "tan", "ln": model.insert(key + "(")
        case "÷": model.insertOperator("/")
        case "×": model.insertOperator("*")
        case "−": model.insertOperator("-")
        case "+", "^": model.insertOperator(key)
        case "x": model.insert(keypadVariable)
        case "to": model.insert(" to ")
        case "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", ".": model.insertDigit(key)
        default: model.insert(key)
        }
    }
}

struct HistoryView: View {
    @EnvironmentObject private var model: CalculatorModel
    @Environment(\.dismiss) private var dismiss
    var onRecall: () -> Void = {}
    var body: some View {
        List {
            if model.history.isEmpty { ContentUnavailableView("No calculations yet", systemImage: "clock", description: Text("Your last 100 calculations stay on this device.")) }
            ForEach(model.history) { item in
                Button {
                    model.recall(item); onRecall(); dismiss()
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(item.expression).font(.system(.subheadline, design: .monospaced)).foregroundStyle(.primary).lineLimit(2)
                        Text(item.presentedText).font(.headline).foregroundStyle(Color.calculatorAccent).lineLimit(2)
                        Text(item.date, style: .time).font(.caption2).foregroundStyle(.secondary)
                    }.padding(.vertical, 5)
                }.contextMenu {
                    Button("Copy expression") { UIPasteboard.general.string = item.expression }
                    Button("Copy result") { UIPasteboard.general.string = item.text }
                }
            }.onDelete(perform: model.deleteHistory)
        }.listStyle(.insetGrouped)
    }
}

struct AboutView: View {
    private var licenseNotices: String {
        ["App-MIT", "KaTeX-MIT", "Nerdamer-Apache-2.0", "Decimal-MIT", "OpenLabel"].compactMap { name in
            Bundle.main.url(forResource: name, withExtension: "txt", subdirectory: "Licenses")
                .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
        }.joined(separator: "\n\n")
    }
    @AppStorage("appearance") private var appearance = "dark"
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        NavigationStack {
            Form {
                Section("Clockwork Calc for iPhone & iPad") {
                    Text("Calculator mode uses our Swift engine; CAS mode uses offline Nerdamer 2.0. All calculations run on your device.")
                    Text("All calculations run offline. History stays on your device. Choose dark, light, or system appearance below.")
                }
                Section("Appearance") {
                    Picker("Theme", selection: $appearance) { Text("Dark").tag("dark"); Text("Light").tag("light"); Text("System").tag("system") }
                }
                Section("Writing expressions") {
                    Text("Use / for fractions, ^ for powers, and parentheses for grouping. The EE key enters a numeric exponent: 4.7 EE 3 means 4.7 × 10³. The upper-right keypad key deletes the character before the cursor. Results and interpreted expressions use textbook notation.")
                    Text("Try: 5 ft + 3 in to cm\nsolve(x^2 = 9, x)\ndiff(x^3, x)").font(.system(.callout, design: .monospaced))
                    Text("Changing result format updates the displayed answer. RAD/DEG applies to the next calculation. Engineering uses powers of ten in multiples of three (4.7 × 10³). Engineering (SI symbols) uses scale symbols (4.7 k), from q (10⁻³⁰) to Q (10³⁰), with powers of ten outside that range. These modes use decimal evaluation and format numeric coefficients, including matrix entries. SI symbols are display scale factors, not CAS variables. Copy, Ans, and Use result keep the unambiguous numeric value. Calculator expressions are bounded to 256 tokens. CAS uses radians, treats names as symbols rather than units, and has a five-second deadline.")
                }
                Section("Supported syntax") {
                    Text("sin, cos, tan, asin, acos, atan, sqrt, ln, log (base 10), exp, abs, floor, ceil; constants pi, e, i. Complex arguments are supported for arithmetic, powers, sqrt, and abs. Unit names are case-sensitive. See the README for the complete unit list.")
                }
                Section("Current scope") {
                    Text("Exact 64-bit fractions; scientific real functions; complex arithmetic and square roots; common units; elementary derivatives; linear and quadratic equations. Approximate results use about 15 significant digits. CAS adds symbolic algebra, arbitrary-size rational integers within resource limits, matrices, integration, limits, and broader equation solving. Currency rates are not supported. Graphing supports real functions, named definitions, sliders, and lists of values.")
                }
                Section("CAS syntax") {
                    Text("expand((x+1)^3)\nfactor(x^2-1)\nsimplify((x^2-1)/(x-1))\nintegrate(x^2,x)\nintegrate(x^2,x,0,1)\nnint(exp(-x^2),x,0,1)\ninvert(matrix([1,2],[3,4]))\nlinsolve([x+y=3,x-y=1],[x,y])").font(.system(.callout, design: .monospaced))
                    Text("CAS log is natural log; use log10 for base ten. Integrals without bounds return one antiderivative: add C. Improper integrals use verified antiderivatives and separate one-sided limits for supported elementary expressions. Use Infinity or ∞ for an infinite bound. Each side of an interior singularity must converge independently. Divergent and unresolved cases are reported separately; unresolved does not mean divergent. Finite continuous integrals can use numerical quadrature. Unevaluated integrals and partial solver results are reported explicitly.")
                    Text("Matrices support arithmetic, powers, determinant, invert, transpose, rref, and rank. Use the Examples menu to insert a matrix of up to 8 × 8. Symbolic operations can require nonzero denominators; original domain restrictions still apply.")
                }
                Section("Support") {
                    if let address = Bundle.main.object(forInfoDictionaryKey: "SupportEmail") as? String,
                       !address.isEmpty, let url = URL(string: "mailto:" + address) {
                        Link("Email support", destination: url)
                    }
                    Text("Include your app version, device, and a short example. Avoid sending sensitive calculation history.")
                }
                Section("Privacy") {
                    Text("Calculations run on your device. Clockwork Calc has no accounts, advertising, tracking, or analytics and does not send your expressions or history to us. History and settings are stored locally and may be included in backups managed by your device. Copy writes a result to the system clipboard only when you tap Copy. Swipe to delete individual history entries.")
                }
                Section("Open source") {
                    Text("Original app and engine: MIT\nKaTeX renderer and fonts: MIT\nNerdamer 2.0: Apache-2.0\ndecimal.js 10.6: MIT")
                    Text("License notices are included below and in the source repository.")
                    NavigationLink("License notices") { ScrollView { Text(licenseNotices).font(.footnote).padding() }.navigationTitle("Licenses") }
                }
            }.navigationTitle("About").toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

private struct VerticalToolbarPreference: PreferenceKey {
    static var defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

@available(iOS 27.1, *)
private struct ToolbarEdgeReader: View {
    @Environment(\.toolbarVerticalEdge) private var edge
    var body: some View { Color.clear.preference(key: VerticalToolbarPreference.self, value: edge != nil) }
}

private struct StoredVariablesView: View {
    @EnvironmentObject private var model: CalculatorModel
    var close: () -> Void
    @State private var name = "x"
    @State private var message: String?
    @State private var confirmClear = false
    @FocusState private var editingName: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                TextField("Variable name", text: $name)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder).focused($editingName)
                    .accessibilityIdentifier("storedVariableName")
                Button(model.storedVariables[name] == nil ? "Save Ans" : "Replace") {
                    do { try model.storeAnswer(as: name); message = nil; editingName = false }
                    catch { message = error.localizedDescription }
                }.buttonStyle(.borderedProminent).tint(Color.calculatorAccent)
                    .foregroundStyle(Color.calculatorAccentText).fontWeight(.semibold)
                    .disabled(model.result == nil && model.history.isEmpty).accessibilityIdentifier("storeAnswer")
                Menu {
                    Button("Clear all variables", role: .destructive) { confirmClear = true }
                        .disabled(model.storedVariables.isEmpty)
                } label: { Image(systemName: "ellipsis.circle") }.accessibilityLabel("Variable options")
                Button { editingName = false; close() } label: { Image(systemName: "xmark.circle.fill") }
                    .accessibilityLabel("Hide variables")
            }
            if let message { Text(message).font(.caption).foregroundStyle(.red).lineLimit(2) }
            if model.storedVariables.isEmpty {
                Text("Saved across all modes. Save an answer above; tap a variable to insert it.").font(.caption).foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(model.storedVariables.keys.sorted(), id: \.self) { key in
                            Button {
                                editingName = false; model.insertStoredVariable(key)
                            } label: {
                                Text("\(key) = \(model.displayedVariableValue(key))")
                                    .font(.system(.callout, design: .monospaced)).lineLimit(1)
                            }.buttonStyle(.bordered).accessibilityIdentifier("useVariable_\(key)")
                                .contextMenu {
                                    Button("Delete \(key)", role: .destructive) {
                                        do { try model.removeVariable(key) } catch { message = error.localizedDescription }
                                    }
                                }
                        }
                    }
                }.scrollIndicators(.hidden)
            }
        }.padding(10).background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
            .calculatorAnimate(value: model.storedVariables.keys.sorted())
            .calculatorAnimate(value: message)
            .confirmationDialog("Clear all saved variables?", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("Clear all", role: .destructive) {
                    do { try model.clearVariables() } catch { message = error.localizedDescription }
                }
            }
    }
}
