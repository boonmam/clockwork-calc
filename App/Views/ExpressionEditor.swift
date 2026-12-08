import SwiftUI
import UIKit

struct ExpressionEditor: UIViewRepresentable {
    @Binding var text: String
    @Binding var selection: NSRange
    @Binding var keyboardVisible: Bool
    var calculate: () -> Void
    var accessibilityIdentifier = "expressionEditor"
    var accessibilityLabel = "Expression"
    var onFocus: (() -> Void)? = nil
    var focusOnAppear = false
    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.delegate = context.coordinator
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.expressionTapped))
        tap.cancelsTouchesInView = false
        tap.delegate = context.coordinator
        view.addGestureRecognizer(tap)
        view.inputView = context.coordinator.keypadInputView
        view.font = .monospacedSystemFont(ofSize: 21, weight: .regular)
        view.backgroundColor = .clear; view.textColor = .label
        view.autocorrectionType = .no; view.autocapitalizationType = .none
        view.smartQuotesType = .no; view.smartDashesType = .no
        view.keyboardType = .asciiCapable; view.returnKeyType = .go
        view.accessibilityIdentifier = accessibilityIdentifier
        view.accessibilityLabel = accessibilityLabel
        view.textContainerInset = UIEdgeInsets(top: 12, left: 8, bottom: 12, right: 8)
        if focusOnAppear { DispatchQueue.main.async { view.becomeFirstResponder() } }
        return view
    }
    func updateUIView(_ view: UITextView, context: Context) {
        context.coordinator.parent = self
        context.coordinator.synchronize(view, text: text, selection: selection, keyboardVisible: keyboardVisible)
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    final class Coordinator: NSObject, UITextViewDelegate, UIGestureRecognizerDelegate {
        var parent: ExpressionEditor
        let keypadInputView = UIView(frame: .zero)
        var systemKeyboard = false
        private var synchronizing = false
        init(_ parent: ExpressionEditor) { self.parent = parent }
        func synchronize(_ view: UITextView, text: String, selection: NSRange, keyboardVisible: Bool) {
            // Setting UITextView.text can move its selection and synchronously notify
            // the delegate. Keep that transient cursor out of the SwiftUI binding.
            synchronizing = true
            defer { synchronizing = false }
            if keyboardVisible != systemKeyboard {
                systemKeyboard = keyboardVisible
                view.inputView = keyboardVisible ? nil : keypadInputView
                // Focus changes can re-enter SwiftUI's focus graph during a layout
                // update. Wait for the new pane layout before changing responder.
                DispatchQueue.main.async { [weak self, weak view] in
                    guard let self, let view, self.systemKeyboard == keyboardVisible else { return }
                    self.synchronizing = true
                    defer { self.synchronizing = false }
                    if keyboardVisible, view.window != nil, !view.isFirstResponder { view.becomeFirstResponder() }
                    view.reloadInputViews()
                }
            }
            if view.text != text { view.text = text }
            colorBrackets(view)
            let length = (text as NSString).length
            let start = min(selection.location, length)
            let safe = NSRange(location: start, length: min(selection.length, length - start))
            if view.selectedRange != safe { view.selectedRange = safe }
        }
        private func colorBrackets(_ view: UITextView) {
            let source = view.text ?? "", all = NSRange(location: 0, length: (source as NSString).length)
            let palette: [UIColor] = [.systemTeal, .systemOrange, .systemPurple, .systemBlue, .systemPink]
            view.textStorage.beginEditing()
            view.textStorage.addAttribute(.foregroundColor, value: UIColor.label, range: all)
            view.textStorage.removeAttribute(.underlineStyle, range: all)
            var stack: [(unichar, Int, UIColor)] = []
            for (offset, character) in source.utf16.enumerated() {
                if [40,91,123].contains(character) {
                    let color = palette[stack.count % palette.count]
                    stack.append((character,offset,color))
                    view.textStorage.addAttribute(.foregroundColor, value: color, range: NSRange(location: offset,length: 1))
                } else if [41,93,125].contains(character) {
                    let expected: unichar = character == 41 ? 40 : character == 93 ? 91 : 123
                    if let opening = stack.last, opening.0 == expected {
                        stack.removeLast()
                        view.textStorage.addAttribute(.foregroundColor, value: opening.2, range: NSRange(location: offset,length: 1))
                    } else {
                        view.textStorage.addAttribute(.foregroundColor, value: UIColor.systemRed, range: NSRange(location: offset,length: 1))
                        view.textStorage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: NSRange(location: offset,length: 1))
                    }
                }
            }
            for opening in stack {
                view.textStorage.addAttribute(.foregroundColor, value: UIColor.systemRed, range: NSRange(location: opening.1,length: 1))
                view.textStorage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: NSRange(location: opening.1,length: 1))
            }
            view.textStorage.endEditing()
            view.typingAttributes[.foregroundColor] = UIColor.label
        }
        @objc func expressionTapped() { parent.onFocus?() }
        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool { true }
        func textViewDidBeginEditing(_ view: UITextView) { if !synchronizing { parent.onFocus?(); parent.keyboardVisible = systemKeyboard } }
        func textViewDidEndEditing(_ view: UITextView) { if !synchronizing { parent.keyboardVisible = false } }
        func textViewDidChange(_ view: UITextView) {
            guard !synchronizing else { return }
            let text = view.text ?? "", selection = view.selectedRange
            parent.text = text; parent.selection = selection
        }
        func textViewDidChangeSelection(_ view: UITextView) {
            guard !synchronizing else { return }
            if parent.selection != view.selectedRange { parent.selection = view.selectedRange }
        }
        func textView(_ view: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            if text == "\n" { parent.calculate(); view.resignFirstResponder(); return false }
            return true
        }
    }
}
