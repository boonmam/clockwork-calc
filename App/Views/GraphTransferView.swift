import SwiftUI

struct GraphTransferDraft: Identifiable {
    let id = UUID()
    let source: String
}
struct GraphTransferView: View {
    @EnvironmentObject private var model: CalculatorModel
    @Environment(\.dismiss) private var dismiss
    let source: String
    @State private var input = "x"
    @State private var output = "y"
    @State private var error: String?
    var body: some View {
        NavigationStack {
            Form {
                Section("Equation to graph") { Text(source).font(.body.monospaced()).textSelection(.enabled) }
                Section("Axes") {
                    TextField("Independent variable", text: $input).accessibilityIdentifier("transferInput")
                    TextField("Dependent variable", text: $output).accessibilityIdentifier("transferOutput")
                }.textInputAutocapitalization(.never).autocorrectionDisabled()
                Section {
                    Text("Expressions and y = … equations become curves. Other equalities plot left − right; their zero crossings are solutions. Saved variables are included. Existing graphs are kept.")
                        .font(.callout)
                    if let error { Text(error).foregroundStyle(.red) }
                }
            }
            .navigationTitle("Send to Graphing").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add to graph") {
                        do {
                            model.graphTransfer = try GraphTransfer.equations(source, input: input, output: output)
                            dismiss()
                        } catch { self.error = error.localizedDescription }
                    }.accessibilityIdentifier("confirmGraphTransfer")
                }
            }
        }
    }
}
