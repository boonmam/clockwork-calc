import SwiftUI

struct EditHistory<Value: Equatable> {
    private(set) var past: [Value] = []
    private(set) var future: [Value] = []
    private var replay: Value?
    mutating func record(from old: Value, to new: Value) {
        guard old != new else { return }
        if replay == new { replay = nil; return }
        replay = nil
        past.append(old)
        if past.count > 100 { past.removeFirst() }
        future.removeAll()
    }
    mutating func undo(_ current: Value) -> Value? {
        guard let previous = past.popLast() else { return nil }
        future.append(current); replay = previous; return previous
    }
    mutating func redo(_ current: Value) -> Value? {
        guard let next = future.popLast() else { return nil }
        past.append(current); replay = next; return next
    }
}

struct CalculatorUndoActions {
    var showInWorkspace = false
    var canUndo = false
    var canRedo = false
    var undo: () -> Void = {}
    var redo: () -> Void = {}
}
private struct CalculatorUndoKey: EnvironmentKey {
    static let defaultValue = CalculatorUndoActions()
}
extension EnvironmentValues {
    var calculatorUndo: CalculatorUndoActions {
        get { self[CalculatorUndoKey.self] }
        set { self[CalculatorUndoKey.self] = newValue }
    }
}
struct UndoRedoControls: View {
    @Environment(\.calculatorUndo) private var actions
    var body: some View {
        HStack(spacing: 6) {
            Button { CalculatorHaptics.keyPress(); actions.undo() } label: { Image(systemName: "arrow.uturn.backward") }
                .disabled(!actions.canUndo).accessibilityLabel("Undo").accessibilityIdentifier("undoEdit")
            Button { CalculatorHaptics.keyPress(); actions.redo() } label: { Image(systemName: "arrow.uturn.forward") }
                .disabled(!actions.canRedo).accessibilityLabel("Redo").accessibilityIdentifier("redoEdit")
        }.buttonStyle(.bordered).controlSize(.small)
    }
}
private struct UndoableEdits<Value: Equatable>: ViewModifier {
    let value: Value
    let enabled: Bool
    let toolbar: Bool
    let restore: (Value) -> Void
    @State private var history = EditHistory<Value>()
    func body(content: Content) -> some View {
        content.environment(\.calculatorUndo, CalculatorUndoActions(
            showInWorkspace: toolbar,
            canUndo: enabled && !history.past.isEmpty,
            canRedo: enabled && !history.future.isEmpty,
            undo: { if let previous = history.undo(value) { restore(previous) } },
            redo: { if let next = history.redo(value) { restore(next) } }))
        .onChange(of: value) { old, new in history.record(from: old, to: new) }
    }
}
extension View {
    func undoable<Value: Equatable>(_ value: Value, enabled: Bool = true, toolbar: Bool = true, restore: @escaping (Value) -> Void) -> some View {
        modifier(UndoableEdits(value: value, enabled: enabled, toolbar: toolbar, restore: restore))
    }
}
