import XCTest
import SwiftUI
@testable import ClockworkCalc

final class WorkspaceTests: XCTestCase {
    func testLandscapeUsesEqualFullHeightPanesAndCanSwap() {
        for size in [CGSize(width: 1000, height: 620), CGSize(width: 800, height: 300)] {
            let right = CalculatorWorkspaceGeometry(size: size, left: false)
            let left = CalculatorWorkspaceGeometry(size: size, left: true)
            XCTAssertTrue(right.horizontal)
            XCTAssertEqual(right.display.width, right.keypad.width)
            XCTAssertEqual(right.keypad.height, size.height)
            XCTAssertEqual(left.keypad, right.display)
            XCTAssertEqual(left.display, right.keypad)
            XCTAssertFalse(right.display.intersects(right.keypad))
        }
    }
    func testPortraitAndNarrowSplitAlwaysKeepKeypadBelowDisplay() {
        for size in [CGSize(width: 390, height: 700), CGSize(width: 600, height: 900), CGSize(width: 400, height: 350)] {
            for left in [true, false] {
                let layout = CalculatorWorkspaceGeometry(size: size, left: left, folded: true)
                XCTAssertFalse(layout.horizontal)
                XCTAssertEqual(layout.display.height, layout.keypad.height)
                XCTAssertEqual(layout.keypad.width, size.width)
                XCTAssertGreaterThan(layout.keypad.minY, layout.display.maxY)
                XCTAssertEqual(layout.keypad.maxY, size.height)
            }
        }
    }
    func testFoldReservesSpaceInEitherOrientation() {
        for size in [CGSize(width: 1000, height: 700), CGSize(width: 700, height: 1000)] {
            let layout = CalculatorWorkspaceGeometry(size: size, left: false, folded: true)
            XCTAssertEqual(layout.horizontal ? layout.keypad.minX - layout.display.maxX : layout.keypad.minY - layout.display.maxY, 24)
        }
    }
}

extension WorkspaceTests {
    func testBookModeAlignsToPhysicalHingeDespiteSidebarInsets() {
        let size = CGSize(width: 900, height: 600)
        let hinge = CGPoint(x: 510, y: 260)
        for left in [false, true] {
            let layout = CalculatorWorkspaceGeometry(size: size, left: left, folded: true, hingeCenter: hinge)
            let leading = left ? layout.keypad : layout.display
            let trailing = left ? layout.display : layout.keypad
            XCTAssertEqual(leading.maxX, 498)
            XCTAssertEqual(trailing.minX, 522)
            XCTAssertEqual(trailing.maxX, size.width)
        }
    }
    func testLaptopModeAccountsForNavigationAboveDisplay() {
        let layout = CalculatorWorkspaceGeometry(size: CGSize(width: 600, height: 900), left: true, folded: true, hingeCenter: CGPoint(x: 300, y: 400))
        XCTAssertEqual(layout.display.maxY, 388)
        XCTAssertEqual(layout.keypad.minY, 412)
    }
    func testSinglePaneSplitWindowIgnoresHingeOutsideItsBounds() {
        let layout = CalculatorWorkspaceGeometry(size: CGSize(width: 400, height: 600), left: true, folded: true, hingeCenter: CGPoint(x: 450, y: -30))
        XCTAssertEqual(layout.display.height, layout.keypad.height)
    }
}


extension WorkspaceTests {
    func testGraphLayoutsAndEditingPlacement() {
        let size = CGSize(width: 1000, height: 650)
        let left = GraphWorkspaceGeometry(size: size, layout: .plotLeft, editing: false, fullScreen: false)
        let right = GraphWorkspaceGeometry(size: size, layout: .plotRight, editing: false, fullScreen: false)
        XCTAssertEqual(left.plot, right.equations)
        XCTAssertEqual(left.equations, right.plot)
        XCTAssertEqual(left.plot.height, size.height)
        for layout in GraphDisplayLayout.allCases {
            let editing = GraphWorkspaceGeometry(size: CGSize(width: 490, height: 650), layout: layout, editing: true, fullScreen: false)
            XCTAssertGreaterThan(editing.equations.minY, editing.plot.maxY)
            XCTAssertEqual(editing.plot.width, 490)
            XCTAssertEqual(editing.equations.maxY, 650)
        }
    }
    func testFullPlotAndNarrowGraphFallback() {
        let size = CGSize(width: 390, height: 700)
        let full = GraphWorkspaceGeometry(size: size, layout: .plotLeft, editing: false, fullScreen: true)
        XCTAssertEqual(full.plot, CGRect(origin: .zero, size: size))
        XCTAssertGreaterThan(full.equations.minX, size.width)
        let narrow = GraphWorkspaceGeometry(size: size, layout: .plotRight, editing: false, fullScreen: false)
        XCTAssertGreaterThan(narrow.equations.minY, narrow.plot.maxY)
    }
    func testGraphBookAndLaptopHingeAlignment() {
        let book = GraphWorkspaceGeometry(size: CGSize(width: 900, height: 600), layout: .plotLeft, editing: false, fullScreen: false, hinge: CGPoint(x: 510, y: 300))
        XCTAssertEqual(book.plot.maxX, 498)
        XCTAssertEqual(book.equations.minX, 522)
        let laptop = GraphWorkspaceGeometry(size: CGSize(width: 700, height: 900), layout: .plotLeft, editing: false, fullScreen: false, hinge: CGPoint(x: 350, y: 410))
        XCTAssertEqual(laptop.plot.maxY, 398)
        XCTAssertEqual(laptop.equations.minY, 422)
    }
}


extension WorkspaceTests {
    func testEitherGraphPaneFollowsFingerAndCommitsAtMidpoint() {
        let size = CGSize(width: 1000, height: 650)
        for pane in [GraphPane.plot, .equations] {
            let direction: CGFloat = pane == .plot ? 1 : -1
            var drag = GraphPaneDrag(pane: pane, layout: .plotLeft, size: size, hinge: nil,
                                     translation: CGSize(width: direction * 100, height: 0))
            XCTAssertEqual(drag.destination, .plotRight)
            XCTAssertEqual(drag.committedLayout, .plotLeft)
            XCTAssertEqual(drag.progress * abs(drag.target.plot.midX-drag.source.plot.midX), 100, accuracy: 0.01)
            drag.translation.width = direction * 400
            XCTAssertEqual(drag.committedLayout, .plotRight)
        }
    }
    func testEquationsCanMoveAboveOrBelowPlot() {
        let size = CGSize(width: 1000, height: 650)
        let up = GraphPaneDrag(pane: .equations, layout: .plotLeft, size: size, hinge: nil, translation: CGSize(width: 0, height: -300))
        XCTAssertEqual(up.committedLayout, .equationsAbove)
        XCTAssertLessThan(up.target.equations.maxY, up.target.plot.minY)
        let down = GraphPaneDrag(pane: .equations, layout: .plotLeft, size: size, hinge: nil, translation: CGSize(width: 0, height: 300))
        XCTAssertEqual(down.committedLayout, .stacked)
        XCTAssertGreaterThan(down.target.equations.minY, down.target.plot.maxY)
    }
}


extension WorkspaceTests {
    func testEditUndoRedoReplayAndNewBranch() {
        var history = EditHistory<String>()
        history.record(from: "", to: "1")
        history.record(from: "1", to: "12")
        XCTAssertEqual(history.undo("12"), "1")
        history.record(from: "12", to: "1")
        XCTAssertEqual(history.redo("1"), "12")
        history.record(from: "1", to: "12")
        XCTAssertEqual(history.undo("12"), "1")
        history.record(from: "12", to: "1")
        history.record(from: "1", to: "13")
        XCTAssertNil(history.redo("13"))
        XCTAssertEqual(history.undo("13"), "1")
    }
}

extension WorkspaceTests {
    private func grid(rows: Int, columns: Int) -> [KeypadCell] {
        (0..<rows).flatMap { row in (0..<columns).map { column in
            KeypadCell(title: "\(row),\(column)", frame: CGRect(x: CGFloat(column)*300/CGFloat(columns),
                y: CGFloat(row)*360/CGFloat(rows), width: 300/CGFloat(columns)-8, height: 360/CGFloat(rows)-8))
        }}
    }
    func testCellPartitionsConserveSpaceThroughoutDivisionAndFusion() throws {
        let from = grid(rows: 6, columns: 5), to = grid(rows: 4, columns: 4)
        for (source, target) in [(from, to), (to, from)] {
            let plan = try XCTUnwrap(KeypadPartition(source: source, target: target))
            for step in 0...20 {
                let p = CGFloat(step)/20
                let bounds = KeypadPartition.mix(plan.sourceBounds, plan.targetBounds, p)
                let slots = plan.pieces.map { $0.slot(at: p) }
                let area = slots.reduce(CGFloat(0)) { $0 + $1.width*$1.height }
                XCTAssertEqual(area, bounds.width*bounds.height, accuracy: 0.001)
                XCTAssertEqual(slots.reduce(CGRect.null) { $0.union($1) }, bounds)
                for i in slots.indices { for j in slots.indices where j > i {
                    let overlap = slots[i].intersection(slots[j])
                    XCTAssertTrue(overlap.isNull || overlap.width*overlap.height < 0.001)
                }}
            }
            XCTAssertTrue(plan.pieces.allSatisfy { $0.sourceRect.width > 0 && $0.sourceRect.height > 0 && $0.targetRect.width > 0 && $0.targetRect.height > 0 })
        }
    }
    func testDaughterCellsStartAsJoinedPiecesOfExistingKeys() throws {
        let parent = KeypadCell(title: "0", frame: CGRect(x: 0, y: 0, width: 200, height: 80))
        let children = [KeypadCell(title: "0", frame: CGRect(x: 0, y: 0, width: 96, height: 80)),
                        KeypadCell(title: ".", frame: CGRect(x: 104, y: 0, width: 96, height: 80))]
        let plan = try XCTUnwrap(KeypadPartition(source: [parent], target: children))
        XCTAssertEqual(plan.pieces.count, 2)
        XCTAssertEqual(plan.pieces[0].sourceRect.maxX, plan.pieces[1].sourceRect.minX)
        XCTAssertEqual(plan.pieces[0].sourceRect.width, 100)
        XCTAssertEqual(plan.pieces[1].sourceRect.width, 100)
        XCTAssertEqual(plan.pieces[0].sourceCorners[1], 0)
        XCTAssertEqual(plan.pieces[1].sourceCorners[0], 0)
        XCTAssertEqual(plan.pieces[1].targetRect.minX-plan.pieces[0].targetRect.maxX, 8)
        // A division starts joined, drains the gap, then finishes separating.
        XCTAssertEqual(plan.pieces[1].rect(at: 0.1).minX-plan.pieces[0].rect(at: 0.1).maxX, 0, accuracy: 0.001)
        XCTAssertEqual(plan.pieces[1].rect(at: 0.5).minX-plan.pieces[0].rect(at: 0.5).maxX, 4, accuracy: 0.001)
        XCTAssertEqual(plan.pieces[1].rect(at: 0.9).minX-plan.pieces[0].rect(at: 0.9).maxX, 8, accuracy: 0.001)
        let reverse = try XCTUnwrap(KeypadPartition(source: children, target: [parent]))
        for step in 0...10 {
            let p = CGFloat(step)/10
            for index in plan.pieces.indices {
                let a = plan.pieces[index].rect(at: p), b = reverse.pieces[index].rect(at: 1-p)
                XCTAssertEqual(a.minX, b.minX, accuracy: 0.001)
                XCTAssertEqual(a.width, b.width, accuracy: 0.001)
            }
        }
    }
    func testGraphPanelIsOneContinuousSourceOrDestination() throws {
        let keys = grid(rows: 6, columns: 5)
        let panel = CGRect(x: 400, y: 20, width: 350, height: 450)
        let splitting = try XCTUnwrap(KeypadPartition(source: [], target: keys, fromSurface: panel))
        let merging = try XCTUnwrap(KeypadPartition(source: keys, target: [], toSurface: panel))
        XCTAssertEqual(splitting.pieces.count, merging.pieces.count)
        for i in splitting.pieces.indices {
            XCTAssertEqual(splitting.pieces[i].sourceRect, merging.pieces[i].targetRect)
        }
        XCTAssertEqual(splitting.pieces.reduce(CGFloat(0)) { $0+$1.sourceRect.width*$1.sourceRect.height }, panel.width*panel.height, accuracy: 0.001)
    }
    func testGraphPanesUseExactlyTheSameProgressAsKeys() {
        let a = CGRect(x: 0, y: 0, width: 400, height: 500), b = CGRect(x: 0, y: 0, width: 400, height: 240)
        let c = CGRect(x: 410, y: 0, width: 400, height: 500), d = CGRect(x: 0, y: 250, width: 400, height: 250)
        let scene = KeypadMorphScene(progress: 0.37, plotFrom: a, plotTo: b, equationsFrom: c, equationsTo: d)
        XCTAssertEqual(scene.plot, KeypadPartition.mix(a, b, 0.37))
        XCTAssertEqual(scene.equations, KeypadPartition.mix(c, d, 0.37))
    }
    func testKeypadMorphEasingHasGentleEndsAndLongerDuration() {
        XCTAssertEqual(KeypadMorphTiming.eased(-1), 0)
        XCTAssertEqual(KeypadMorphTiming.eased(2), 1)
        XCTAssertEqual(KeypadMorphTiming.eased(0.5), 0.5, accuracy: 0.001)
        XCTAssertLessThan(KeypadMorphTiming.eased(0.05), 0.002)
        XCTAssertGreaterThan(KeypadMorphTiming.duration, 0.7)
        XCTAssertLessThan(KeypadMorphTiming.duration, 1)
    }

    @MainActor func testMergingAndSplittingLeaveRoundedNegativeSpace() throws {
        // Inspect the rendered gaps, not just the rounded rectangles: the old
        // single-threshold mask produced concave diamonds between round keys.
        let from = grid(rows: 4, columns: 4), to = grid(rows: 6, columns: 5)
        let width = 320, height = 380
        for (source, target) in [(from, to), (to, from)] {
            let plan = try XCTUnwrap(KeypadPartition(source: source, target: target))
            for p: CGFloat in [0.4, 0.5, 0.6] {
                let renderer = ImageRenderer(content:
                    KeypadCellCanvas(partition: plan, progress: p, enteringSurface: false, leavingSurface: false)
                        .frame(width: CGFloat(width), height: CGFloat(height))
                        .background(Color.black).environment(\.colorScheme, .dark))
                renderer.scale = 2
                let image = try XCTUnwrap(renderer.cgImage)
                var pixels = [UInt8](repeating: 0, count: width*height*4)
                try pixels.withUnsafeMutableBytes { buffer in
                    let context = try XCTUnwrap(CGContext(data: buffer.baseAddress, width: width, height: height,
                        bitsPerComponent: 8, bytesPerRow: width*4, space: CGColorSpaceCreateDeviceRGB(),
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
                    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
                }
                var visited = [Bool](repeating: false, count: width*height)
                var pockets = 0
                for start in visited.indices where !visited[start] && pixels[start*4] < 12 {
                    var queue = [start], area = 0
                    var left = width, right = 0, top = height, bottom = 0
                    visited[start] = true
                    while let index = queue.popLast() {
                        let x = index % width, y = index / width
                        area += 1
                        left = min(left, x); right = max(right, x)
                        top = min(top, y); bottom = max(bottom, y)
                        let neighbors = [x > 0 ? index-1 : -1, x+1 < width ? index+1 : -1,
                                         y > 0 ? index-width : -1, y+1 < height ? index+width : -1]
                        for next in neighbors where next >= 0 && !visited[next] && pixels[next*4] < 12 {
                            visited[next] = true
                            queue.append(next)
                        }
                    }
                    // Ignore the surrounding background and subpixel droplets.
                    guard left > 0, right < width-1, top > 0, bottom < height-1, area > 16 else { continue }
                    pockets += 1
                    let occupancy = Double(area) / Double((right-left+1)*(bottom-top+1))
                    // An ellipse occupies ~79% of its bounds. Sharp concave
                    // diamonds occupied less than half, even with round keys.
                    XCTAssertGreaterThan(occupancy, 0.65, "Pointed gap at progress \(p): \(occupancy)")
                }
                XCTAssertGreaterThan(pockets, 0, "Expected visible rounded gaps at progress \(p)")
            }
        }
    }
}
