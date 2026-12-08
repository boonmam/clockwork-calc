import SwiftUI

/// Geometry is collected from the real keys, so every mode keeps its own layout
/// and hit targets. Only the short transition is drawn by the shared overlay.
struct KeypadCell: Equatable {
    var title: String
    var frame: CGRect
    var accent: Bool = false
    var prominent: Bool = false
    var fontSize: CGFloat = 23
    var mode: String = ""
    var isEquationSurface = false
    var isPlotSurface = false
    var isDisplaySurface = false
}
struct KeypadCellsPreference: PreferenceKey {
    static var defaultValue: [KeypadCell] = []
    static func reduce(value: inout [KeypadCell], nextValue: () -> [KeypadCell]) { value += nextValue() }
}
private struct KeypadMorphModeKey: EnvironmentKey { static let defaultValue = "" }
private struct KeypadMorphHiddenKey: EnvironmentKey { static let defaultValue = false }
private struct KeypadEquationOpacityKey: EnvironmentKey { static let defaultValue: Double = 1 }

enum KeypadMorphTiming {
    static let duration = 0.74
    static let settlingMilliseconds = 780
    static func eased(_ fraction: CGFloat) -> CGFloat {
        let t = min(1, max(0, fraction))
        return t * t * t * (t * (t * 6 - 15) + 10)
    }
}
extension EnvironmentValues {
    var keypadEquationOpacity: Double {
        get { self[KeypadEquationOpacityKey.self] }
        set { self[KeypadEquationOpacityKey.self] = newValue }
    }
    var keypadMorphMode: String {
        get { self[KeypadMorphModeKey.self] }
        set { self[KeypadMorphModeKey.self] = newValue }
    }
    var keypadMorphHidden: Bool {
        get { self[KeypadMorphHiddenKey.self] }
        set { self[KeypadMorphHiddenKey.self] = newValue }
    }
}

/// A common subdivision of both layouts. Every piece has real area at both
/// ends: children start as joined portions of a parent, never as tiny seeds.
struct KeypadPartition {
    struct Piece {
        let source: KeypadCell
        let target: KeypadCell
        let sourceSlot: CGRect
        let targetSlot: CGRect
        let sourceRect: CGRect
        let targetRect: CGRect
        let sourceCorners: [CGFloat]
        let targetCorners: [CGFloat]
        func slot(at p: CGFloat) -> CGRect { KeypadPartition.mix(sourceSlot, targetSlot, p) }
        func rect(at p: CGFloat) -> CGRect {
            let cell = slot(at: p)
            // Move the cells first; then let material fill/drain the gutters.
            // The symmetric phase makes division the exact reverse of fusion.
            let flow = KeypadMorphTiming.eased((p-0.2)/0.6)
            func gap(_ a: CGFloat, _ b: CGFloat) -> CGFloat { max(0, a+(b-a)*flow) }
            let left = gap(sourceRect.minX-sourceSlot.minX, targetRect.minX-targetSlot.minX)
            let right = gap(sourceSlot.maxX-sourceRect.maxX, targetSlot.maxX-targetRect.maxX)
            let top = gap(sourceRect.minY-sourceSlot.minY, targetRect.minY-targetSlot.minY)
            let bottom = gap(sourceSlot.maxY-sourceRect.maxY, targetSlot.maxY-targetRect.maxY)
            return CGRect(x: cell.minX+left, y: cell.minY+top,
                          width: max(0, cell.width-left-right), height: max(0, cell.height-top-bottom))
        }
        func path(at p: CGFloat) -> Path {
            let r = rect(at: p)
            let cell = slot(at: p)
            let left = max(0, r.minX-cell.minX), right = max(0, cell.maxX-r.maxX)
            let top = max(0, r.minY-cell.minY), bottom = max(0, cell.maxY-r.maxY)
            let exposed = [max(left, top), max(right, top), max(right, bottom), max(left, bottom)]
            let corners = sourceCorners.indices.map { index in
                let original = sourceCorners[index] + (targetCorners[index]-sourceCorners[index])*p
                // Soften exposed divider junctions, but keep joined interiors
                // sealed and preserve the exact start/end key silhouettes.
                let divider = min(10, exposed[index]*3) * sin(.pi*min(1, max(0, p)))
                return min(min(r.width, r.height)/2, max(original, divider))
            }
            return UnevenRoundedRectangle(topLeadingRadius: corners[0], bottomLeadingRadius: corners[3],
                                          bottomTrailingRadius: corners[2], topTrailingRadius: corners[1]).path(in: r)
        }
    }
    let pieces: [Piece]
    let source: [KeypadCell]
    let target: [KeypadCell]
    let sourceBounds: CGRect
    let targetBounds: CGRect
    struct Row {
        let cells: [KeypadCell]
        let top: CGFloat
        let bottom: CGFloat
    }
    struct Band { let parent: Int; let lower: CGFloat; let upper: CGFloat }

    init?(source: [KeypadCell], target: [KeypadCell], fromSurface: CGRect? = nil, toSurface: CGRect? = nil) {
        let from = source.isEmpty ? fromSurface.map { [KeypadCell(title: "", frame: $0)] } ?? [] : source
        let to = target.isEmpty ? toSurface.map { [KeypadCell(title: "", frame: $0)] } ?? [] : target
        guard !from.isEmpty, !to.isEmpty else { return nil }
        self.source = source; self.target = target
        sourceBounds = from.reduce(CGRect.null) { $0.union($1.frame) }
        targetBounds = to.reduce(CGRect.null) { $0.union($1.frame) }
        let fromRows = Self.rows(from, bounds: sourceBounds), toRows = Self.rows(to, bounds: targetBounds)
        let rowCount = max(fromRows.count, toRows.count)
        let fromBands = Self.refine(fromRows.map { ($0.top, $0.bottom) }, count: rowCount)
        let toBands = Self.refine(toRows.map { ($0.top, $0.bottom) }, count: rowCount)
        var result: [Piece] = []
        for row in 0..<rowCount {
            let a = fromBands[row], b = toBands[row]
            let old = fromRows[a.parent].cells, new = toRows[b.parent].cells
            let columns = max(old.count, new.count)
            let oldCuts = Self.columns(old, bounds: sourceBounds), newCuts = Self.columns(new, bounds: targetBounds)
            let oldBands = Self.refine(oldCuts, count: columns), newBands = Self.refine(newCuts, count: columns)
            for column in 0..<columns {
                let x = oldBands[column], y = newBands[column]
                let sourceSlot = CGRect(x: x.lower, y: a.lower, width: x.upper-x.lower, height: a.upper-a.lower)
                let targetSlot = CGRect(x: y.lower, y: b.lower, width: y.upper-y.lower, height: b.upper-b.lower)
                let sourceCell = old[x.parent], targetCell = new[y.parent]
                let sr = sourceSlot.intersection(sourceCell.frame), tr = targetSlot.intersection(targetCell.frame)
                result.append(Piece(source: sourceCell, target: targetCell,
                                    sourceSlot: sourceSlot, targetSlot: targetSlot, sourceRect: sr, targetRect: tr,
                                    sourceCorners: Self.corners(sr, parent: sourceCell.frame),
                                    targetCorners: Self.corners(tr, parent: targetCell.frame)))
            }
        }
        pieces = result
    }
    static func mix(_ a: CGRect, _ b: CGRect, _ p: CGFloat) -> CGRect {
        CGRect(x: a.minX+(b.minX-a.minX)*p, y: a.minY+(b.minY-a.minY)*p,
               width: a.width+(b.width-a.width)*p, height: a.height+(b.height-a.height)*p)
    }
    private static func corners(_ rect: CGRect, parent: CGRect) -> [CGFloat] {
        let l = abs(rect.minX-parent.minX) < 0.1, r = abs(rect.maxX-parent.maxX) < 0.1
        let t = abs(rect.minY-parent.minY) < 0.1, b = abs(rect.maxY-parent.maxY) < 0.1
        return [l && t, r && t, r && b, l && b].map { $0 ? CalculatorDesign.controlRadius : 0 }
    }
    private static func refine(_ intervals: [(CGFloat, CGFloat)], count: Int) -> [Band] {
        intervals.indices.flatMap { i -> [Band] in
            let children = (i+1)*count/intervals.count - i*count/intervals.count
            let (low, high) = intervals[i]
            return (0..<children).map { n in
                Band(parent: i, lower: low+(high-low)*CGFloat(n)/CGFloat(children),
                     upper: low+(high-low)*CGFloat(n+1)/CGFloat(children))
            }
        }
    }
    private static func columns(_ cells: [KeypadCell], bounds: CGRect) -> [(CGFloat, CGFloat)] {
        cells.indices.map { i in
            (i == 0 ? bounds.minX : (cells[i-1].frame.maxX+cells[i].frame.minX)/2,
             i == cells.count-1 ? bounds.maxX : (cells[i].frame.maxX+cells[i+1].frame.minX)/2)
        }
    }
    private static func rows(_ cells: [KeypadCell], bounds: CGRect) -> [Row] {
        var groups: [[KeypadCell]] = []
        for cell in cells.sorted(by: { $0.frame.midY < $1.frame.midY }) {
            if let last = groups.last, abs(last[0].frame.midY-cell.frame.midY) < 1 {
                groups[groups.count-1].append(cell)
            } else { groups.append([cell]) }
        }
        return groups.indices.map { i in
            Row(cells: groups[i].sorted { $0.frame.minX < $1.frame.minX },
                top: i == 0 ? bounds.minY : (groups[i-1][0].frame.maxY+groups[i][0].frame.minY)/2,
                bottom: i == groups.count-1 ? bounds.maxY : (groups[i][0].frame.maxY+groups[i+1][0].frame.minY)/2)
        }
    }
}

struct KeypadMorphScene {
    let progress: CGFloat
    let plotFrom: CGRect
    let plotTo: CGRect
    let equationsFrom: CGRect
    let equationsTo: CGRect
    var sourceBrowsing = false
    var targetBrowsing = false
    var plot: CGRect { KeypadPartition.mix(plotFrom, plotTo, progress) }
    var equations: CGRect { KeypadPartition.mix(equationsFrom, equationsTo, progress) }
}
private struct KeypadMorphSceneKey: EnvironmentKey { static let defaultValue: KeypadMorphScene? = nil }
extension EnvironmentValues {
    var keypadMorphScene: KeypadMorphScene? {
        get { self[KeypadMorphSceneKey.self] }
        set { self[KeypadMorphSceneKey.self] = newValue }
    }
}

struct KeypadMorphHost<Content: View>: View {
    let mode: String
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.calculatorModeTransitioning) private var modeTransitioning
    @State private var previousMode: String?
    @State private var previousCells: [KeypadCell] = []
    @State private var previousSurface: CGRect?
    @State private var sourceCells: [KeypadCell] = []
    @State private var sourceSurface: CGRect?
    @State private var partition: KeypadPartition?
    @State private var previousPlot: CGRect?
    @State private var previousDisplay: CGRect?
    @State private var sourcePlot: CGRect?
    @State private var sourceDisplay: CGRect?
    @State private var targetPlot: CGRect?
    @State private var targetDisplay: CGRect?
    @State private var targetSurface: CGRect?
    @State private var graphTransition = false
    @State private var enteringSurface = false
    @State private var leavingSurface = false
    @State private var started: Date?
    @State private var generation = 0

    private func scene(at progress: CGFloat) -> KeypadMorphScene? {
        guard let partition, let from = sourcePlot ?? sourceDisplay,
              let to = targetPlot ?? targetDisplay else { return nil }
        return KeypadMorphScene(progress: progress, plotFrom: from, plotTo: to,
                               equationsFrom: sourceSurface ?? partition.sourceBounds,
                               equationsTo: targetSurface ?? partition.targetBounds,
                               sourceBrowsing: sourcePlot != nil && sourceCells.isEmpty,
                               targetBrowsing: targetPlot != nil && partition.target.isEmpty)
    }

    var body: some View {
        TimelineView(.animation(paused: started == nil)) { timeline in
            let elapsed = started.map { min(1, max(0, timeline.date.timeIntervalSince($0) / KeypadMorphTiming.duration)) } ?? 1
            let progress = KeypadMorphTiming.eased(CGFloat(elapsed))
            let scene: KeypadMorphScene? = started != nil && graphTransition ? scene(at: progress) : nil
            ZStack(alignment: .topLeading) {
                content()
                    .environment(\.keypadMorphMode, mode)
                    .environment(\.keypadMorphHidden, started != nil && partition != nil)
                    .environment(\.keypadMorphScene, scene)
                    .environment(\.keypadEquationOpacity, enteringSurface && started != nil ? Double(KeypadMorphTiming.eased((CGFloat(elapsed) - 0.6) / 0.4)) : 1)
                    .environment(\.calculatorModeTransitioning, modeTransitioning || started != nil)
                    .simultaneousGesture(TapGesture().onEnded {
                        // A deliberate new action finishes the visual overlay;
                        // never discard input while a longer morph is playing.
                        if started != nil { started = nil }
                    })
                if started != nil, let partition {
                    KeypadCellCanvas(partition: partition, progress: progress,
                                     enteringSurface: enteringSurface, leavingSurface: leavingSurface)
                        .opacity(enteringSurface ? 1 - Double(KeypadMorphTiming.eased((CGFloat(elapsed) - 0.72) / 0.28)) : 1)
                        .allowsHitTesting(false).accessibilityHidden(true)
                }
            }
        }
        .coordinateSpace(name: "keypadMorph")
        .onPreferenceChange(KeypadCellsPreference.self) { cells in
            let visible = cells.filter { $0.mode == mode && $0.frame.width > 0 && $0.frame.height > 0 }
            let current = visible.filter { !$0.isEquationSurface && !$0.isPlotSurface && !$0.isDisplaySurface }
            let surface = visible.first(where: \.isEquationSurface)?.frame
            targetSurface = surface
            targetPlot = visible.first(where: \.isPlotSurface)?.frame
            targetDisplay = visible.first(where: \.isDisplaySurface)?.frame
            // Graph editor changes keep the same app mode but introduce/remove
            // its keypad. Ordinary typing, resizing and variable pages do not.
            let graphEditorChanged = mode == "graph" && current.isEmpty != previousCells.isEmpty
            if previousMode != mode || graphEditorChanged {
                if previousMode != nil && !reduceMotion && (!previousCells.isEmpty || !current.isEmpty) {
                    graphTransition = mode == "graph" || previousMode == "graph"
                    sourcePlot = previousPlot
                    sourceDisplay = previousDisplay
                    sourceCells = previousCells
                    sourceSurface = previousSurface
                    enteringSurface = current.isEmpty && surface != nil
                    leavingSurface = previousCells.isEmpty && previousSurface != nil
                    partition = KeypadPartition(source: sourceCells, target: current,
                                                      fromSurface: sourceSurface, toSurface: surface)
                    started = .now
                    generation += 1
                } else { started = nil }
                previousMode = mode
            } else if started != nil {
                enteringSurface = current.isEmpty && surface != nil
                leavingSurface = sourceCells.isEmpty && sourceSurface != nil
                // Track the destination while the graph workspace slides into
                // its editing layout; never restart the clock on a resize.
                partition = KeypadPartition(source: sourceCells, target: current,
                                                  fromSurface: sourceSurface, toSurface: surface)
            }
            previousCells = current
            previousSurface = surface
            previousPlot = targetPlot
            previousDisplay = targetDisplay
        }
        .task(id: generation) {
            guard started != nil else { return }
            try? await Task.sleep(for: .milliseconds(KeypadMorphTiming.settlingMilliseconds))
            guard !Task.isCancelled else { return }
            started = nil
        }
        .onChange(of: reduceMotion) { _, reduced in if reduced { started = nil } }
    }
}

struct KeypadCellCanvas: View {
    let partition: KeypadPartition
    let progress: CGFloat
    let enteringSurface: Bool
    let leavingSurface: Bool
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        Canvas { context, _ in
            let backgroundMix = enteringSurface ? progress : leavingSurface ? 1-progress : 0
            let traits = UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
            let key = UIColor.secondarySystemBackground.resolvedColor(with: traits)
            let background = UIColor.systemBackground.resolvedColor(with: traits)
            var ar: CGFloat = 0, ag: CGFloat = 0, ab: CGFloat = 0, aa: CGFloat = 0
            var br: CGFloat = 0, bg: CGFloat = 0, bb: CGFloat = 0, ba: CGFloat = 0
            key.getRed(&ar, green: &ag, blue: &ab, alpha: &aa)
            background.getRed(&br, green: &bg, blue: &bb, alpha: &ba)
            let rgb = zip([ar, ag, ab], [br, bg, bb]).map { $0 + ($1-$0)*backgroundMix }
            let fill = Color(red: rgb[0], green: rgb[1], blue: rgb[2])
            let fluidRadius = 6 * sin(.pi*min(1, max(0, progress)))
            let gapRadius = fluidRadius * 0.8
            let bounds = KeypadPartition.mix(partition.sourceBounds, partition.targetBounds, progress)
            context.clip(to: RoundedRectangle(cornerRadius: CalculatorDesign.controlRadius).path(in: bounds))
            context.drawLayer { surface in
                // A single threshold leaves pointed, diamond-shaped holes at
                // merging junctions. Close the material in two more passes:
                // expand it, then contract it by the same amount. This rounds
                // the *negative* space, letting small pockets drain into round
                // droplets before they disappear (and reopen in reverse).
                // All radii vanish at the endpoints; labels stay outside.
                surface.drawLayer { rounded in
                    rounded.addFilter(.alphaThreshold(min: 0.8, color: fill))
                    rounded.addFilter(.blur(radius: gapRadius))
                    rounded.drawLayer { expanded in
                        expanded.addFilter(.alphaThreshold(min: 0.2, color: .white))
                        expanded.addFilter(.blur(radius: gapRadius))
                        expanded.drawLayer { joined in
                            joined.addFilter(.alphaThreshold(min: 0.46, color: .white))
                            joined.addFilter(.blur(radius: fluidRadius))
                            joined.drawLayer { shapes in
                                for piece in partition.pieces {
                                    shapes.fill(piece.path(at: progress), with: .color(.white))
                                }
                            }
                        }
                    }
                }
                surface.blendMode = .sourceAtop
                surface.drawLayer { accents in
                    accents.addFilter(.blur(radius: fluidRadius))
                    for piece in partition.pieces {
                        let from: CGFloat = piece.source.prominent ? 1 : 0
                        let to: CGFloat = piece.target.prominent ? 1 : 0
                        let opacity = (from+(to-from)*progress)*(1-backgroundMix)
                        accents.fill(piece.path(at: progress), with: .color(.calculatorAccent.opacity(Double(opacity))))
                    }
                }
            }
            // Labels belong to whole parents/children, not each subdivision.
            for cell in partition.source {
                let pieces = partition.pieces.filter { $0.source == cell }
                let frame = pieces.reduce(CGRect.null) { $0.union($1.rect(at: progress)) }
                label(cell, in: frame, opacity: max(0, 1-progress*2), context: context)
            }
            for cell in partition.target {
                let pieces = partition.pieces.filter { $0.target == cell }
                let frame = pieces.reduce(CGRect.null) { $0.union($1.rect(at: progress)) }
                label(cell, in: frame, opacity: max(0, (progress-0.5)*2), context: context)
            }
        }
    }
    private func label(_ cell: KeypadCell, in rect: CGRect, opacity: CGFloat, context: GraphicsContext) {
        guard !rect.isNull else { return }
        var layer = context
        layer.opacity = opacity
        let color: Color = cell.prominent ? .calculatorAccentText : cell.accent ? .calculatorAccent : .primary
        let text = Text(cell.title).font(.system(size: cell.fontSize, weight: cell.prominent ? .semibold : .medium, design: .rounded)).foregroundColor(color)
        layer.draw(text, at: CGPoint(x: rect.midX, y: rect.midY))
    }
}
