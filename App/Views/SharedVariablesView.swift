import SwiftUI

/// The same compact variable library is available beside each mode's inputs.
struct SharedVariablesButton: View {
    @EnvironmentObject private var model: CalculatorModel
    var value: String? = nil
    let insert: (String) -> Void
    @State private var presented = false
    var body: some View {
        Button { presented = true } label: { Label("Variables", systemImage: "tray.full") }
            .font(.caption).buttonStyle(CalculatorKeyStyle()).foregroundStyle(Color.calculatorAccent).accessibilityIdentifier("sharedVariables")
            .popover(isPresented: $presented) {
                SharedVariablesPanel(value: value) { name in insert(name); presented = false }
                    .frame(width: 320).padding(12).presentationCompactAdaptation(.popover)
            }
    }
}
struct SharedVariablesPanel: View {
    @EnvironmentObject private var model: CalculatorModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = "a"
    @State private var value: String
    @State private var message: String?
    let insert: (String) -> Void
    init(value: String?, insert: @escaping (String) -> Void) {
        _value = State(initialValue: value ?? ""); self.insert = insert
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack { Text("Saved variables").font(.headline); Spacer(); Button("Done") { dismiss() } }
            Text("Available in every mode, even after reopening the app.").font(.caption).foregroundStyle(.secondary)
            HStack {
                TextField("Name", text: $name).frame(width: 75).accessibilityIdentifier("sharedVariableName")
                Text("=")
                TextField("Value or expression", text: $value).accessibilityIdentifier("sharedVariableValue")
            }.textFieldStyle(.roundedBorder).textInputAutocapitalization(.never).autocorrectionDisabled()
            Button(model.storedVariables[name] == nil ? "Save" : "Replace") {
                do { try model.storeValue(value, as: name); message = nil }
                catch { message = error.localizedDescription }
            }.buttonStyle(.borderedProminent).foregroundStyle(Color.calculatorAccentText)
                .disabled(value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityIdentifier("saveSharedVariable")
            if let message { Text(message).font(.caption).foregroundStyle(.red) }
            if model.storedVariables.isEmpty { Text("Save a value above to reuse it.").font(.caption).foregroundStyle(.secondary) }
            ScrollView {
                VStack(spacing: 4) {
                    ForEach(model.storedVariables.keys.sorted(), id: \.self) { key in
                        HStack {
                            Button { insert(key) } label: {
                                Text("\(key) = \(model.displayedVariableValue(key))")
                                    .font(.callout.monospaced()).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading).frame(minHeight: 44)
                            }.accessibilityIdentifier("sharedInsert_\(key)")
                            Menu {
                                Button("Edit") { name = key; value = model.storedVariables[key] ?? "" }
                                Button("Delete", role: .destructive) {
                                    do { try model.removeVariable(key) } catch { message = error.localizedDescription }
                                }
                            } label: { Image(systemName: "ellipsis.circle").frame(width: 44, height: 44) }
                                .accessibilityLabel("Options for saved variable \(key)")
                        }
                    }
                }
            }.frame(maxHeight: 180)
            Text("Tap a variable to insert it. Graph axes and CAS solve/integration variables stay symbolic.")
                .font(.caption2).foregroundStyle(.secondary)
        }
        .calculatorAnimate(value: model.storedVariables.keys.sorted())
        .calculatorAnimate(value: message)
    }
}
