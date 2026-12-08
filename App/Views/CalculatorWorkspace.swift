import SwiftUI

/// All modes share the same two panes. Only the display may scroll.
struct CalculatorWorkspaceGeometry {
    let display: CGRect
    let keypad: CGRect
    let horizontal: Bool

    init(size: CGSize, left: Bool, folded: Bool = false, hingeCenter: CGPoint? = nil) {
        horizontal = size.width >= 500 && size.width > size.height
        let gap: CGFloat = folded ? 24 : 12
        if horizontal {
            let center = Self.divider(hingeCenter?.x, extent: size.width)
            let leading = CGRect(x: 0, y: 0, width: max(0, center - gap / 2), height: size.height)
            let trailing = CGRect(x: center + gap / 2, y: 0, width: max(0, size.width - center - gap / 2), height: size.height)
            display = left ? trailing : leading
            keypad = left ? leading : trailing
        } else {
            let center = Self.divider(hingeCenter?.y, extent: size.height)
            display = CGRect(x: 0, y: 0, width: size.width, height: max(0, center - gap / 2))
            keypad = CGRect(x: 0, y: center + gap / 2, width: size.width, height: max(0, size.height - center - gap / 2))
        }
    }
    private static func divider(_ hinge: CGFloat?, extent: CGFloat) -> CGFloat {
        // A split app window that does not span the hinge uses its own midpoint.
        guard let hinge, hinge > extent * 0.2, hinge < extent * 0.8 else { return extent / 2 }
        return hinge
    }
}

private struct FoldedKey: EnvironmentKey { static let defaultValue = false }
private struct HingeCenterKey: EnvironmentKey { static let defaultValue: CGPoint? = nil }
private struct DisplayTargetFrameKey: EnvironmentKey { static let defaultValue: CGRect? = nil }
private struct ClosedKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var calculatorDisplayTargetFrame: CGRect? {
        get { self[DisplayTargetFrameKey.self] }
        set { self[DisplayTargetFrameKey.self] = newValue }
    }
    var calculatorHingeCenter: CGPoint? {
        get { self[HingeCenterKey.self] }
        set { self[HingeCenterKey.self] = newValue }
    }
    var calculatorFolded: Bool {
        get { self[FoldedKey.self] }
        set { self[FoldedKey.self] = newValue }
    }
    var calculatorClosed: Bool {
        get { self[ClosedKey.self] }
        set { self[ClosedKey.self] = newValue }
    }

}

struct CalculatorFoldReader: ViewModifier {
    @State private var folded = false
    @State private var closed = false
    func body(content: Content) -> some View {
        if #available(iOS 27.1, *) {
            content.environment(\.calculatorFolded, folded)
                .environment(\.calculatorClosed, closed)
                .onHingeChange { _, context in
                    folded = context.hinge?.status == .partiallyOpen
                    closed = context.hinge?.status == .closed
                }
        } else { content }
    }
}

struct CalculatorWorkspace<Display: View, Keypad: View>: View {
    var showsKeypad = true
    @ViewBuilder let display: (CGSize) -> Display
    @ViewBuilder let keypad: (CGSize) -> Keypad
    @AppStorage("keypadOnLeft") private var left = false
    @Environment(\.calculatorFolded) private var folded
    @Environment(\.calculatorClosed) private var closed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.keypadMorphMode) private var morphMode
    @State private var physicalCenter: CGPoint?
    @Environment(\.calculatorUndo) private var undoActions

    var body: some View {
        GeometryReader { geometry in
            let layout = CalculatorWorkspaceGeometry(size: geometry.size, left: left, folded: folded, hingeCenter: folded ? physicalCenter : nil)
            let displayFrame = showsKeypad ? layout.display : CGRect(origin: .zero, size: geometry.size)
            let origin = geometry.frame(in: .named("keypadMorph")).origin
            let toolbarHeight: CGFloat = undoActions.showInWorkspace ? 36 : 0
            let displayTarget = CGRect(x: origin.x + displayFrame.minX, y: origin.y + displayFrame.minY + toolbarHeight,
                                       width: displayFrame.width, height: max(0, displayFrame.height - toolbarHeight))
            MovingWorkspacePanes(layout: layout, displayFrame: displayFrame,
                                 showsKeypad: showsKeypad, closed: closed, left: $left,
                                 display: VStack(spacing: 6) {
                                     if undoActions.showInWorkspace {
                                         HStack { Spacer(); UndoRedoControls() }.frame(height: 30)
                                     }
                                     display(CGSize(width: displayFrame.width, height: max(0, displayFrame.height - (undoActions.showInWorkspace ? 36 : 0))))
                                         .environment(\.calculatorHingeCenter, folded ? physicalCenter : nil)
                                         .environment(\.calculatorDisplayTargetFrame, displayTarget)
                                 },
                                 keypad: keypad(CGSize(width: layout.keypad.width,
                                                       height: max(0, layout.keypad.height - (closed ? 0 : 34)))))
            .coordinateSpace(name: "calculatorWorkspace")
            .background(PhysicalScreenCenter(center: $physicalCenter))
            .background {
                Color.clear.preference(key: KeypadCellsPreference.self, value: [
                    KeypadCell(title: "", frame: displayTarget, mode: morphMode, isDisplaySurface: true)
                ])
            }
            .animation(reduceMotion || morphMode == "graph" ? nil : .easeInOut(duration: 0.28), value: showsKeypad)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: folded)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: closed)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: geometry.size)
        }
    }

}

/// Own motion in this lightweight container so dragging doesn't reconstruct the
/// expression or plot. Both panes follow the same fixed-coordinate translation.
private struct MovingWorkspacePanes<Display: View, Keypad: View>: View {
    let layout: CalculatorWorkspaceGeometry
    let displayFrame: CGRect
    let showsKeypad: Bool
    let closed: Bool
    @Binding var left: Bool
    let display: Display
    let keypad: Keypad
    @Environment(\.keypadMorphMode) private var morphMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private struct Pickup {
        let keypadOrigin: CGFloat
        let displayOrigin: CGFloat
        let startedLeft: Bool
        var translation: CGFloat = 0

        var distance: CGFloat { displayOrigin - keypadOrigin }
        var progress: CGFloat { distance == 0 ? 0 : min(1, max(0, translation / distance)) }
        var movement: CGFloat { distance * progress }
        var destinationLeft: Bool { progress > 0.5 ? !startedLeft : startedLeft }
    }
    @GestureState(resetTransaction: Transaction(animation: .easeOut(duration: 0.22))) private var pickup: Pickup?

    var body: some View {
        ZStack(alignment: .topLeading) {
            display.frame(width: displayFrame.width, height: displayFrame.height)
                .position(x: pickup.map { $0.displayOrigin - $0.movement } ?? displayFrame.midX,
                          y: displayFrame.midY)
            if showsKeypad {
                VStack(spacing: 6) {
                    keypad.frame(maxWidth: .infinity, maxHeight: .infinity)
                    if !closed { handle.transition(.opacity) }
                }
                .frame(width: layout.keypad.width, height: layout.keypad.height)
                .modifier(CalculatorPanePickup(active: pickup != nil))
                .position(x: pickup.map { $0.keypadOrigin + $0.movement } ?? layout.keypad.midX,
                          y: layout.keypad.midY)
                .zIndex(1)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("workspaceKeypad")
                .transition(morphMode == "graph" ? .identity : .opacity)
            }
        }
        .transaction { if reduceMotion { $0.animation = nil } }
        .onChange(of: pickup != nil) { _, lifted in
            if lifted { CalculatorHaptics.pickUp() }
            else { CalculatorHaptics.putDown() }
        }
    }

    private func move(left value: Bool) {
        guard value != left else { return }
        CalculatorHaptics.keyPress()
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) { left = value }
    }

    private var handle: some View {
        HStack(spacing: 0) {
            CalculatorPaneHandle(active: pickup != nil)
                .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("calculatorWorkspace"))
                    .updating($pickup) { value, state, transaction in
                        guard layout.horizontal else { return }
                        transaction.animation = nil
                        if state == nil {
                            state = Pickup(keypadOrigin: layout.keypad.midX,
                                           displayOrigin: displayFrame.midX, startedLeft: left)
                        }
                        state?.translation = value.translation.width
                    }
                    .onEnded { value in
                        guard layout.horizontal else { return }
                        // GestureState may already have reset by onEnded. Commit
                        // from the final gesture value, not that transient state.
                        let final = Pickup(keypadOrigin: layout.keypad.midX,
                                           displayOrigin: displayFrame.midX, startedLeft: left,
                                           translation: value.translation.width)
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.22)) {
                            left = final.destinationLeft
                        }
                    })
                .accessibilityElement()
                .accessibilityLabel(layout.horizontal ? "Move keypad" : "Keypad below display")
                .accessibilityHint(layout.horizontal ? "Drag left or right, or use Keypad position" : "The keypad stays below the display in portrait")
                .accessibilityIdentifier("keypadDragHandle")
                .accessibilityAction(named: Text("Move keypad left")) { if layout.horizontal { move(left: true) } }
                .accessibilityAction(named: Text("Move keypad right")) { if layout.horizontal { move(left: false) } }
            if layout.horizontal {
                Menu {
                    Button("Keypad on left", systemImage: "rectangle.lefthalf.filled") { move(left: true) }
                    Button("Keypad on right", systemImage: "rectangle.righthalf.filled") { move(left: false) }
                } label: {
                    Image(systemName: "arrow.left.arrow.right").font(.caption)
                        .frame(width: 44, height: 28)
                }.accessibilityLabel("Keypad position").accessibilityIdentifier("keypadPosition")
            }
        }.frame(height: 28)
    }
}

/// Convert the physical display midpoint into this workspace's coordinates.
/// This accounts for the Duo sidebar, navigation bars, safe areas, and split windows.
private struct PhysicalScreenCenter: UIViewRepresentable {
    @Binding var center: CGPoint?
    func makeUIView(context: Context) -> CenterView { CenterView() }
    func updateUIView(_ view: CenterView, context: Context) {
        view.changed = { value in if center != value { center = value } }
        view.setNeedsLayout()
    }
    final class CenterView: UIView {
        var changed: ((CGPoint?) -> Void)?
        private var reported: CGPoint?
        override func didMoveToWindow() { super.didMoveToWindow(); setNeedsLayout() }
        override func layoutSubviews() {
            super.layoutSubviews()
            guard let window, let screen = window.windowScene?.screen else { return }
            let middle = CGPoint(x: screen.bounds.midX, y: screen.bounds.midY)
            let inWindow = window.convert(middle, from: screen.coordinateSpace)
            let local = convert(inWindow, from: window)
            guard local != reported else { return }
            reported = local
            DispatchQueue.main.async { [weak self] in self?.changed?(local) }
        }
    }
}

struct CalculatorKeyLabel: View {
    @Environment(\.keypadMorphMode) private var morphMode
    @Environment(\.keypadMorphHidden) private var morphHidden
    let title: String
    let height: CGFloat
    var accent = false
    var prominent = false
    var body: some View {
        Text(title)
            .font(.system(size: min(title.count > 2 ? 18 : 23, max(14, height * 0.48)), weight: prominent ? .semibold : .medium, design: .rounded))
            .lineLimit(1).minimumScaleFactor(0.65)
            .frame(maxWidth: .infinity).frame(height: max(0, height))
            .foregroundStyle(prominent ? Color.calculatorAccentText : (accent ? Color.calculatorAccent : .primary))
            .background(prominent ? Color.calculatorAccent : Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: CalculatorDesign.controlRadius))
            .opacity(morphHidden ? 0 : 1)
            // The overlay replaces only rendering, never the key's hit target.
            .contentShape(Rectangle())
            .allowsHitTesting(true)
            .background {
                GeometryReader { geometry in
                    Color.clear.preference(key: KeypadCellsPreference.self, value: [
                        KeypadCell(title: title, frame: geometry.frame(in: .named("keypadMorph")),
                                   accent: accent, prominent: prominent,
                                   fontSize: min(title.count > 2 ? 18 : 23, max(14, height * 0.48)), mode: morphMode)
                    ])
                }
            }
    }
}
