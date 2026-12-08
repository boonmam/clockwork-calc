import SwiftUI

private struct NetworkPart: Identifiable, Equatable {
    let id = UUID()
    var value = "10"
    var scale = 1.0
}

struct ComponentNetworkView: View {
    @EnvironmentObject private var model: CalculatorModel
    @State private var kind = NetworkComponent.resistor
    @State private var connection = NetworkConnection.series
    @State private var parts = [NetworkPart(), NetworkPart(value: "20")]
    @State private var focused: Int?
    @State private var selection = NSRange(location: 0, length: 0)
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private struct EditState: Equatable { let kind: NetworkComponent; let connection: NetworkConnection; let parts: [NetworkPart] }
    private var result: Result<Double, Error> {
        Result {
            let values = try parts.enumerated().map { index, part -> Double in
                let number = try NativeMath().realValue(part.value, storedVariables: model.storedVariables)
                guard number >= 0 else {
                    throw CalculationError(message: "Enter a nonnegative number for \(kind.symbol)\(index + 1).")
                }
                let scaled = number * part.scale
                guard scaled.isFinite, number == 0 || scaled > 0 else {
                    throw CalculationError(message: "Choose a smaller value or different unit for \(kind.symbol)\(index + 1).")
                }
                return scaled
            }
            return try ComponentNetwork.equivalent(values, kind: kind, connection: connection)
        }
    }
    private var answer: String {
        if case .success(let value) = result { return ComponentNetwork.formatted(value, kind: kind) }
        return "—"
    }
    private var numericResult: Double { if case .success(let value) = result { return value }; return 0 }
    private var motion: Animation? { reduceMotion ? nil : .spring(response: 0.48, dampingFraction: 0.72) }
    private func addPart() {
        withAnimation(motion) { parts.append(NetworkPart(scale: kind.defaultScale)) }
        UISelectionFeedbackGenerator().selectionChanged()
    }
    private func removePart(_ id: UUID) {
        focused = nil
        withAnimation(motion) { parts.removeAll { $0.id == id } }
        UISelectionFeedbackGenerator().selectionChanged()
    }
    var body: some View {
        CalculatorWorkspace { _ in
        ScrollView {
            VStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        Text("Series / parallel").font(.headline)
                        Spacer()
                        Button("Reset") { withAnimation(motion) { parts = [NetworkPart(scale: kind.defaultScale), NetworkPart(value: "20", scale: kind.defaultScale)] } }
                            .frame(minHeight: 44).accessibilityIdentifier("networkReset")
                    }
                    Picker("Component", selection: Binding(get: { kind }, set: { value in
                        kind = value
                        withAnimation(motion) { for index in parts.indices { parts[index].scale = kind.defaultScale } }
                    })) {
                        ForEach(NetworkComponent.allCases) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented).accessibilityIdentifier("networkComponent")
                    Picker("Connection", selection: $connection) {
                        ForEach(NetworkConnection.allCases) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented).accessibilityIdentifier("networkConnection")
                    diagram
                    VStack(spacing: 6) {
                        Text("Equivalent \(kind.quantity)").font(.subheadline).foregroundStyle(.secondary)
                        Text(answer).font(.system(size: 40, weight: .semibold, design: .rounded))
                            .monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
                            .foregroundStyle(Color.calculatorAccent)
                            .contentTransition(.numericText(value: numericResult))
                            .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: answer)
                            .accessibilityIdentifier("networkAnswer")
                        Text(ComponentNetwork.usesSum(kind, connection) ? "\(kind.symbol)eq = \(kind.symbol)₁ + \(kind.symbol)₂ + …" : "1/\(kind.symbol)eq = 1/\(kind.symbol)₁ + 1/\(kind.symbol)₂ + …")
                            .font(.caption.monospaced()).foregroundStyle(.secondary)
                    }.frame(maxWidth: .infinity)
                }.padding(16).modifier(CalculatorPanel())
                VStack(spacing: 12) {
                    HStack {
                        Text("Components").font(.headline)
                        Spacer()
                        Text("\(parts.count) of 8").font(.caption).foregroundStyle(.secondary)
                        Button(action: addPart) {
                            Image(systemName: "plus").frame(width: 44, height: 44)
                        }.disabled(parts.count >= 8).accessibilityLabel("Add component")
                    }
                    ForEach(Array(parts.enumerated()), id: \.element.id) { index, part in
                        HStack(spacing: 8) {
                            Text("\(kind.symbol)\(index + 1)").font(.system(.body, design: .rounded).weight(.medium)).frame(width: 30)
                            QuickNumberEntry(text: $parts[index].value, active: $focused, selection: $selection, index: index,
                                             style: .keypad, placeholder: "Value", label: "\(kind.rawValue) \(index + 1) value", identifier: "networkInput\(index)")
                                .frame(height: 34)
                            SharedVariablesButton(value: String(numericResult)) { parts[index].value = $0 }.labelStyle(.iconOnly)
                            Picker("\(kind.symbol)\(index + 1) unit", selection: $parts[index].scale) {
                                ForEach(kind.prefixes, id: \.1) { Text($0.0).tag($0.1) }
                            }.pickerStyle(.menu).frame(minWidth: 64)
                            Button { removePart(part.id) } label: {
                                Image(systemName: "minus.circle").frame(width: 44, height: 44)
                            }.disabled(parts.count <= 2).accessibilityLabel("Remove \(kind.symbol)\(index + 1)")
                        }.transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
                        if index < parts.count - 1 { Divider() }
                    }
                    if case .failure(let error) = result {
                        Label(error.localizedDescription, systemImage: "exclamationmark.circle")
                            .font(.callout).foregroundStyle(.red).frame(maxWidth: .infinity, alignment: .leading)
                    }
                    HStack {
                        Spacer()
                        Button("Copy result", systemImage: "doc.on.doc") { UIPasteboard.general.string = answer }
                            .disabled({ if case .failure = result { return true }; return false }())
                    }.buttonStyle(.bordered).padding(.top, 8)
                }.padding(16).modifier(CalculatorPanel())
                Text("Ideal components of one type. Inductors have no mutual coupling; parasitics and tolerances are excluded. Zero represents a short for R/L and an open for C. The diagram shows connectivity, not current flow.")
                    .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            }.frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        } keypad: { pad in
            QuickNumberPad(keyHeight: max(0, (pad.height - 24) / 4)) { key in
                let index = min(focused ?? 0, parts.count - 1)
                if focused == nil { focused = index; selection = NSRange(location: 0, length: parts[index].value.utf16.count) }
                if key == "Next" { focused = (index + 1) % parts.count; selection = NSRange(location: 0, length: parts[focused!].value.utf16.count) }
                else { NumberPadEditing.apply(key, text: &parts[index].value, selection: &selection) }
            }
        }.padding(.horizontal, CalculatorDesign.inset).padding(.bottom, 12)
        .undoable(EditState(kind: kind, connection: connection, parts: parts)) { saved in
            kind = saved.kind; connection = saved.connection; parts = saved.parts; focused = nil
            selection = NSRange(location: 0, length: 0)
        }
        .onChange(of: kind) { _, _ in UISelectionFeedbackGenerator().selectionChanged() }
        .onChange(of: connection) { _, _ in UISelectionFeedbackGenerator().selectionChanged() }
    }
    private var diagram: some View {
        let parallel = connection == .parallel
        return GeometryReader { geometry in
            let width = geometry.size.width
            let count = CGFloat(parts.count)
            ZStack {
                if parallel {
                    Path { path in
                        for x in [CGFloat(12), width - 12] {
                            path.move(to: CGPoint(x: x, y: 32))
                            path.addLine(to: CGPoint(x: x, y: geometry.size.height - 32))
                        }
                    }.stroke(Color.calculatorAccent.opacity(0.55), lineWidth: 2)
                        .transition(.opacity)
                }
                ForEach(Array(parts.enumerated()), id: \.element.id) { index, part in
                    let branchWidth = parallel ? width - 24 : (width - 24) / count
                    ZStack {
                        ComponentSymbol(kind: kind)
                            .stroke(Color.calculatorAccent.gradient, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                            .frame(height: 24)
                            .id(kind)
                            .transition(.opacity)
                        Text("\(kind.symbol)\(index + 1)")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary).offset(y: -23)
                        if branchWidth >= 70 {
                            Text(part.value + " " + (kind.prefixes.first { $0.1 == part.scale }?.0 ?? kind.unit))
                                .font(.system(size: 10, design: .rounded)).foregroundStyle(.secondary)
                                .lineLimit(1).minimumScaleFactor(0.6).padding(.horizontal, 4)
                                .contentTransition(.numericText()).offset(y: 23)
                        }
                    }
                    .frame(width: branchWidth, height: 64)
                    .position(x: parallel ? width / 2 : 12 + branchWidth * (CGFloat(index) + 0.5),
                              y: parallel ? 32 + (geometry.size.height - 64) * CGFloat(index) / max(1, count - 1) : geometry.size.height / 2)
                    .transition(reduceMotion ? .opacity : .asymmetric(
                        insertion: .offset(x: 65, y: -12).combined(with: .opacity).combined(with: .scale(scale: 0.85)),
                        removal: .offset(x: 45, y: -12).combined(with: .opacity).combined(with: .scale(scale: 0.85))))
                }
            }
            .animation(motion, value: connection)
            .animation(motion, value: parts.map(\.id))
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: kind)
            .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: parts.map { $0.value + String($0.scale) })
        }
        .frame(height: parallel ? min(200, CGFloat(parts.count) * 48) : 80)
        .animation(motion, value: connection)
        .animation(motion, value: parts.map(\.id))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(parts.count) \(kind.rawValue.lowercased())s connected in \(connection.rawValue.lowercased())")
    }
}

private struct ComponentSymbol: Shape {
    let kind: NetworkComponent
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = rect.midX, y = rect.midY, half = min(18, rect.width * 0.3)
        let left = center - half, right = center + half
        path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: left, y: y))
        switch kind {
        case .resistor:
            for index in 0...6 {
                path.addLine(to: CGPoint(x: left + (right - left) * CGFloat(index) / 6, y: index == 0 || index == 6 ? y : y + (index.isMultiple(of: 2) ? 7 : -7)))
            }
        case .capacitor:
            path.addLine(to: CGPoint(x: center - 4, y: y))
            path.move(to: CGPoint(x: center - 4, y: y - 9)); path.addLine(to: CGPoint(x: center - 4, y: y + 9))
            path.move(to: CGPoint(x: center + 4, y: y - 9)); path.addLine(to: CGPoint(x: center + 4, y: y + 9))
            path.move(to: CGPoint(x: center + 4, y: y)); path.addLine(to: CGPoint(x: right, y: y))
        case .inductor:
            let radius = (right - left) / 8
            for index in 0..<4 {
                path.addArc(center: CGPoint(x: left + radius * (CGFloat(index) * 2 + 1), y: y), radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            }
        }
        path.move(to: CGPoint(x: right, y: y)); path.addLine(to: CGPoint(x: rect.maxX, y: y))
        return path
    }
}
