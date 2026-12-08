import SwiftUI

struct ProgrammerView: View {
    @EnvironmentObject private var calculator: CalculatorModel
    @ObservedObject var model: ProgrammerModel
    private let rows = [["Bits", "±", "MOD", "AC", "⌫"],
                        ["A", "B", "C", "D", "÷"],
                        ["7", "8", "9", "E", "×"],
                        ["4", "5", "6", "F", "−"],
                        ["1", "2", "3", "<<", "+"]]
    var body: some View {
        CalculatorWorkspace { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Picker("Word size", selection: Binding(get: { model.width }, set: model.setWidth)) {
                            ForEach([8,16,32,64], id: \.self) { Text("\($0)-bit").tag($0) }
                        }.accessibilityIdentifier("wordSize")
                        Spacer(minLength: 0)
                        Toggle("Signed", isOn: $model.signed).fixedSize().accessibilityIdentifier("signedInteger")
                    }.font(.caption).frame(minHeight: 44)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 4) {
                    ForEach([16,10,8,2], id: \.self) { base in
                        Button { model.setRadix(base) } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text([16:"HEX",10:"DEC",8:"OCT",2:"BIN"][base]!).font(.caption.bold()).frame(width: 36, alignment: .leading)
                                Text(model.formatted(base: base)).font(.system(.body, design: .monospaced))
                                    .lineLimit(base == 2 ? 2 : 1).minimumScaleFactor(0.45)
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                            }.padding(.horizontal, 8).frame(height: 58)
                                .contentShape(Rectangle())
                                .background(model.radix == base ? Color.calculatorAccent.opacity(0.15) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                        }.buttonStyle(.plain).contentShape(Rectangle()).accessibilityIdentifier("base_\(base)")
                            .accessibilityValue(model.formatted(base: base))
                    }
                    }
                    HStack {
                        SharedVariablesButton(value: model.formatted(base: 10)) { name in model.loadSaved(calculator.storedVariables[name] ?? "") }.labelStyle(.iconOnly)
                        Text(model.error ?? model.operation.map { "\($0) · enter next integer" } ?? "Wraps at \(model.width) bits · shifts by 1")
                            .font(.caption2).foregroundStyle(model.error == nil ? Color.secondary : .red)
                            .lineLimit(2).accessibilityIdentifier("programmerStatus")
                        Spacer(minLength: 0)
                        Button { UIPasteboard.general.string = model.formatted(base: model.radix) } label: {
                            Image(systemName: "doc.on.doc").frame(width: 44, height: 44)
                        }.accessibilityLabel("Copy integer")
                    }
                }.padding(8).modifier(CalculatorPanel())
            }.scrollBounceBehavior(.basedOnSize)
        } keypad: { pad in
            let keyHeight = max(0, (pad.height - 40) / 6)
                Grid(horizontalSpacing: 8, verticalSpacing: 8) {
                    ForEach(rows.indices, id: \.self) { row in
                        GridRow {
                            ForEach(rows[row], id: \.self) { key in
                                if key == "Bits" {
                                    Menu {
                                        ForEach(["AND", "OR", "XOR", "NOT"], id: \.self) { operation in
                                            Button(operation) { press(operation) }.accessibilityIdentifier("programKey_\(operation)")
                                        }
                                    } label: { keyLabel(key, height: keyHeight) }.accessibilityIdentifier("programKey_Bits")
                                } else { keyButton(key, height: keyHeight) }
                            }
                        }
                    }
                    GridRow {
                        keyButton("0", height: keyHeight).gridCellColumns(2)
                        keyButton(">>", height: keyHeight)
                        keyButton("ASR", height: keyHeight)
                        keyButton("=", height: keyHeight)
                    }
                }
        }.undoable(model.editState) { model.editState = $0 }
        .padding(.horizontal, CalculatorDesign.inset).padding(.bottom, 12)
    }
    private func keyLabel(_ key: String, height: CGFloat) -> some View {
        CalculatorKeyLabel(title: key, height: height,
                           accent: ["÷", "×", "−", "+", "AC", "⌫", "<<", ">>", "ASR", "MOD", "±"].contains(key), prominent: key == "=")
    }
    private func keyButton(_ key: String, height: CGFloat) -> some View {
        Button { press(key) } label: { keyLabel(key, height: height) }
            .buttonStyle(CalculatorKeyStyle()).disabled(disabled(key)).opacity(disabled(key) ? 0.3 : 1)
            .accessibilityIdentifier("programKey_\(key)")
            .accessibilityLabel(key == "ASR" ? "Arithmetic right shift" : key == ">>" ? "Logical right shift" : key == "<<" ? "Left shift" : key)
    }
    private func disabled(_ key: String) -> Bool {
        guard key.count == 1, let number = UInt64(key, radix: 16) else { return false }
        return number >= model.radix
    }
    private func press(_ key: String) {
        CalculatorHaptics.keyPress()
        if key.count == 1, UInt64(key, radix: 16) != nil { model.digit(key); return }
        switch key {
        case "AC": model.clear()
        case "⌫": model.backspace()
        case "=": model.evaluate()
        case "NOT", "±", "<<", ">>", "ASR": model.unary(key)
        default: model.choose(key)
        }
    }
}
