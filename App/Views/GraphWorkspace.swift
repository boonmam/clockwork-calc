import SwiftUI

enum GraphDisplayLayout: String, CaseIterable {
    case plotLeft, plotRight, stacked, equationsAbove
    var title: String {
        switch self {
        case .plotLeft: "Plot left · equations right"
        case .plotRight: "Equations left · plot right"
        case .stacked: "Plot above equations"
        case .equationsAbove: "Equations above plot"
        }
    }
}

struct GraphWorkspaceGeometry {
    let plot: CGRect
    let equations: CGRect
    init(size: CGSize, layout: GraphDisplayLayout, editing: Bool, fullScreen: Bool, hinge: CGPoint? = nil) {
        let gap: CGFloat = hinge == nil ? 10 : 24
        if fullScreen && !editing {
            plot = CGRect(origin: .zero, size: size)
            equations = CGRect(x: size.width + gap, y: 0, width: size.width / 2, height: size.height)
        } else if !editing && layout != .stacked && layout != .equationsAbove && size.width >= 650 && !(hinge != nil && size.height > size.width) {
            let center = hinge.flatMap { $0.x > size.width * 0.2 && $0.x < size.width * 0.8 ? $0.x : nil } ?? size.width / 2
            let leading = CGRect(x: 0, y: 0, width: max(0, center-gap/2), height: size.height)
            let trailing = CGRect(x: center+gap/2, y: 0, width: max(0, size.width-center-gap/2), height: size.height)
            plot = layout == .plotLeft ? leading : trailing
            equations = layout == .plotLeft ? trailing : leading
        } else {
            // An editor shares the display half with the plot; the other half is
            // reserved by CalculatorWorkspace for the keypad.
            let controlsHeight = editing ? min(170, size.height * 0.42) : min(300, size.height * 0.46)
            let divider = !editing ? hinge.flatMap { $0.y > size.height * 0.2 && $0.y < size.height * 0.8 ? $0.y : nil } : nil
            let spacing: CGFloat = divider == nil ? 10 : gap
            let plotHeight = max(0, divider.map { $0-spacing/2 } ?? (size.height-controlsHeight-spacing))
            let equationHeight = max(0, size.height-plotHeight-spacing)
            if layout == .equationsAbove && !editing {
                equations = CGRect(x: 0, y: 0, width: size.width, height: equationHeight)
                plot = CGRect(x: 0, y: equationHeight+spacing, width: size.width, height: plotHeight)
            } else {
                plot = CGRect(x: 0, y: 0, width: size.width, height: plotHeight)
                equations = CGRect(x: 0, y: plotHeight+spacing, width: size.width, height: equationHeight)
            }
        }
    }
}

enum GraphPane { case plot, equations }

struct GraphPaneDrag {
    let pane: GraphPane
    let layout: GraphDisplayLayout
    let size: CGSize
    let hinge: CGPoint?
    var translation: CGSize = .zero
    var destination: GraphDisplayLayout {
        if abs(translation.height) > abs(translation.width) {
            let paneAbove = translation.height < 0
            return (pane == .plot) == paneAbove ? .stacked : .equationsAbove
        }
        guard translation.width != 0 else { return layout }
        let paneLeft = translation.width < 0
        return (pane == .plot) == paneLeft ? .plotLeft : .plotRight
    }
    var source: GraphWorkspaceGeometry { GraphWorkspaceGeometry(size: size, layout: layout, editing: false, fullScreen: false, hinge: hinge) }
    var target: GraphWorkspaceGeometry { GraphWorkspaceGeometry(size: size, layout: destination, editing: false, fullScreen: false, hinge: hinge) }
    var progress: CGFloat {
        let from = pane == .plot ? source.plot : source.equations
        let to = pane == .plot ? target.plot : target.equations
        let vertical = abs(translation.height) > abs(translation.width)
        let distance = vertical ? abs(to.midY-from.midY) : abs(to.midX-from.midX)
        let travel = vertical ? abs(translation.height) : abs(translation.width)
        return min(1, travel / max(80, distance))
    }
    var committedLayout: GraphDisplayLayout { progress > 0.5 ? destination : layout }
}

/// Stable view identities let the plot and equations travel between layouts.
struct GraphWorkspacePanels<Plot: View, Controls: View>: View {
    @Binding var layout: GraphDisplayLayout
    let editing: Bool
    let fullScreen: Bool
    let plot: Plot
    let controls: Controls
    @Environment(\.keypadMorphScene) private var morphScene
    @Environment(\.calculatorDisplayTargetFrame) private var displayTarget
    @Environment(\.keypadMorphMode) private var morphMode
    @Environment(\.keypadEquationOpacity) private var equationOpacity
    @Environment(\.calculatorHingeCenter) private var hinge
    @Environment(\.calculatorClosed) private var closed
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @GestureState(resetTransaction: Transaction(animation: .easeOut(duration: 0.22))) private var drag: GraphPaneDrag?

    private func interpolate(_ from: CGRect, _ to: CGRect, _ progress: CGFloat) -> CGRect {
        CGRect(x: from.minX + (to.minX-from.minX)*progress,
               y: from.minY + (to.minY-from.minY)*progress,
               width: from.width + (to.width-from.width)*progress,
               height: from.height + (to.height-from.height)*progress)
    }
    var body: some View {
        GeometryReader { geometry in
            let frames = drag?.source ?? GraphWorkspaceGeometry(size: geometry.size, layout: layout, editing: editing, fullScreen: fullScreen, hinge: editing ? nil : hinge)
            let target = drag?.target ?? frames
            let fraction = drag?.progress ?? 0
            let localOrigin = geometry.frame(in: .named("keypadMorph")).origin
            let plotFrame = morphScene.map { $0.plot.offsetBy(dx: -localOrigin.x, dy: -localOrigin.y) }
                ?? interpolate(frames.plot, target.plot, fraction)
            let equationFrame = morphScene.map { $0.equations.offsetBy(dx: -localOrigin.x, dy: -localOrigin.y) }
                ?? interpolate(frames.equations, target.equations, fraction)
            let finalPlotFrame = displayTarget.map { target in
                GraphWorkspaceGeometry(size: target.size, layout: layout, editing: editing,
                                       fullScreen: fullScreen, hinge: editing ? nil : hinge).plot
                    .offsetBy(dx: target.minX, dy: target.minY)
            } ?? frames.plot.offsetBy(dx: localOrigin.x, dy: localOrigin.y)
            let finalEquationFrame = displayTarget.map { target in
                GraphWorkspaceGeometry(size: target.size, layout: layout, editing: editing,
                                       fullScreen: fullScreen, hinge: editing ? nil : hinge).equations
                    .offsetBy(dx: target.minX, dy: target.minY)
            }
            let canDrag = !editing && !fullScreen && !closed && geometry.size.width >= 650
            let handleFraction: CGFloat = morphScene.map { scene in
                let from: CGFloat = !closed && scene.sourceBrowsing && scene.plotFrom.union(scene.equationsFrom).width >= 650 ? 1 : 0
                let to: CGFloat = !closed && scene.targetBrowsing && scene.plotTo.union(scene.equationsTo).width >= 650 ? 1 : 0
                return from+(to-from)*scene.progress
            } ?? (canDrag ? 1 : 0)
            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    plot
                    handle(.plot, size: geometry.size)
                        .frame(height: 34*handleFraction).clipped().opacity(handleFraction)
                        .allowsHitTesting(canDrag).accessibilityHidden(!canDrag)
                }
                .frame(width: plotFrame.width, height: plotFrame.height)
                .modifier(CalculatorPanePickup(active: drag?.pane == .plot))
                .position(x: plotFrame.midX, y: plotFrame.midY)
                .zIndex(drag?.pane == .plot ? 1 : 0)
                if !fullScreen || editing {
                VStack(spacing: 0) {
                    controls
                    handle(.equations, size: geometry.size)
                        .frame(height: 34*handleFraction).clipped().opacity(handleFraction)
                        .allowsHitTesting(canDrag).accessibilityHidden(!canDrag)
                }
                .frame(width: equationFrame.width, height: equationFrame.height)
                .background {
                    GeometryReader { panel in
                        Color.clear.preference(key: KeypadCellsPreference.self, value: fullScreen && !editing ? [] : [
                            KeypadCell(title: "", frame: finalEquationFrame ?? panel.frame(in: .named("keypadMorph")),
                                       mode: morphMode, isEquationSurface: true)
                        ])
                    }
                }
                .modifier(CalculatorPanePickup(active: drag?.pane == .equations))
                .opacity(fullScreen && !editing ? 0 : equationOpacity)
                .allowsHitTesting(!fullScreen || editing)
                .accessibilityHidden(fullScreen && !editing)
                .position(x: equationFrame.midX, y: equationFrame.midY)
                .zIndex(drag?.pane == .equations ? 1 : 0)
                .transition(.opacity)
                }
            }
            .coordinateSpace(name: "graphWorkspace")
            .background {
                Color.clear.preference(key: KeypadCellsPreference.self, value: [
                    KeypadCell(title: "", frame: finalPlotFrame, mode: morphMode, isPlotSurface: true)
                ])
            }
        }
        .transaction { if reduceMotion || morphScene != nil { $0.animation = nil } }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: layout)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.28), value: fullScreen)
        .onChange(of: drag != nil) { _, active in
            if active { CalculatorHaptics.pickUp() } else { CalculatorHaptics.putDown() }
        }
    }
    private func handle(_ pane: GraphPane, size: CGSize) -> some View {
        CalculatorPaneHandle(active: drag?.pane == pane)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("graphWorkspace"))
                .updating($drag) { value, state, transaction in
                    transaction.animation = nil
                    if state == nil { state = GraphPaneDrag(pane: pane, layout: layout, size: size, hinge: hinge) }
                    state?.translation = value.translation
                }
                .onEnded { value in
                    let final = GraphPaneDrag(pane: pane, layout: layout, size: size, hinge: hinge, translation: value.translation)
                    layout = final.committedLayout
                })
            .accessibilityElement()
            .accessibilityLabel(pane == .plot ? "Move plot" : "Move equations")
            .accessibilityHint("Drag left, right, up, or down to place this pane")
            .accessibilityIdentifier(pane == .plot ? "graphDragHandle" : "equationsDragHandle")
            .accessibilityAction(named: Text("Move left")) { layout = pane == .plot ? .plotLeft : .plotRight }
            .accessibilityAction(named: Text("Move right")) { layout = pane == .plot ? .plotRight : .plotLeft }
            .accessibilityAction(named: Text("Move above")) { layout = pane == .plot ? .stacked : .equationsAbove }
            .accessibilityAction(named: Text("Move below")) { layout = pane == .plot ? .equationsAbove : .stacked }
    }
}

/// Wrap toolbar groups without duplicating popover owners in ViewThatFits.
struct GraphToolbarLayout: Layout {
    private func frames(width: CGFloat, subviews: Subviews) -> [CGRect] {
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        var frames: [CGRect] = []
        for subview in subviews {
            let natural = subview.sizeThatFits(.unspecified)
            let itemWidth = min(width, natural.width)
            let size = subview.sizeThatFits(ProposedViewSize(width: itemWidth, height: nil))
            if x > 0 && x + itemWidth > width { x = 0; y += rowHeight + 4; rowHeight = 0 }
            frames.append(CGRect(x: x, y: y, width: itemWidth, height: size.height))
            x += itemWidth + 6; rowHeight = max(rowHeight, size.height)
        }
        if let last = frames.indices.last { frames[last].origin.x = max(frames[last].minX, width-frames[last].width) }
        return frames
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? subviews.reduce(CGFloat(0)) { $0 + $1.sizeThatFits(.unspecified).width + 6 }
        return CGSize(width: width, height: frames(width: width, subviews: subviews).map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, frame) in frames(width: bounds.width, subviews: subviews).enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX+frame.minX, y: bounds.minY+frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }
}
