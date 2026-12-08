import SwiftUI

struct ConversionCategory: Identifiable {
    let name: String
    let units: [Dimension]
    var id: String { name }
    func convert(_ value: Double, from: Int, to: Int) -> Double {
        Measurement(value: value, unit: units[from]).converted(to: units[to]).value
    }
    static let all: [Self] = [
        .init(name: "Length", units: [UnitLength.meters, UnitLength.centimeters, UnitLength.millimeters, UnitLength.kilometers, UnitLength.inches, UnitLength.feet, UnitLength.yards, UnitLength.miles]),
        .init(name: "Area", units: [UnitArea.squareMeters, UnitArea.squareKilometers, UnitArea.squareFeet, UnitArea.squareInches, UnitArea.acres, UnitArea.hectares]),
        .init(name: "Volume", units: [UnitVolume.liters, UnitVolume.milliliters, UnitVolume.cubicMeters, UnitVolume.cups, UnitVolume.pints, UnitVolume.quarts, UnitVolume.gallons, UnitVolume.imperialGallons]),
        .init(name: "Weight & mass", units: [UnitMass.kilograms, UnitMass.grams, UnitMass.milligrams, UnitMass.ounces, UnitMass.pounds, UnitMass.metricTons]),
        .init(name: "Temperature", units: [UnitTemperature.celsius, UnitTemperature.fahrenheit, UnitTemperature.kelvin]),
        .init(name: "Speed", units: [UnitSpeed.metersPerSecond, UnitSpeed.kilometersPerHour, UnitSpeed.milesPerHour, UnitSpeed.knots]),
        .init(name: "Time", units: [UnitDuration.seconds, UnitDuration.minutes, UnitDuration.hours, UnitDuration.milliseconds]),
        .init(name: "Energy", units: [UnitEnergy.joules, UnitEnergy.kilojoules, UnitEnergy.calories, UnitEnergy.kilocalories, UnitEnergy.kilowattHours]),
        .init(name: "Power", units: [UnitPower.watts, UnitPower.kilowatts, UnitPower.megawatts, UnitPower.horsepower]),
        .init(name: "Pressure", units: [UnitPressure.newtonsPerMetersSquared, UnitPressure.kilopascals, UnitPressure.bars, UnitPressure.poundsForcePerSquareInch, UnitPressure.millimetersOfMercury]),
        .init(name: "Angle", units: [UnitAngle.degrees, UnitAngle.radians, UnitAngle.revolutions])
    ]
    static func label(_ unit: Dimension) -> String {
        if unit == UnitVolume.gallons { return "US gallons (gal)" }
        if unit == UnitVolume.imperialGallons { return "Imperial gallons (imp gal)" }
        if unit == UnitVolume.cups { return "US cups" }
        if unit == UnitVolume.pints { return "US pints" }
        if unit == UnitVolume.quarts { return "US quarts" }
        let formatter = MeasurementFormatter()
        formatter.unitStyle = .long
        return "\(formatter.string(from: unit)) (\(unit.symbol))"
    }
}

struct UnitConverterView: View {
    @EnvironmentObject private var model: CalculatorModel
    @SceneStorage("converterCategory") private var categoryIndex = 0
    @SceneStorage("converterFrom") private var from = 0
    @SceneStorage("converterTo") private var to = 1
    @SceneStorage("converterInput") private var input = "0"
    private struct EditState: Equatable { let category: Int; let from: Int; let to: Int; let input: String }
    private var editState: EditState { EditState(category: categoryIndex, from: from, to: to, input: input) }
    private var category: ConversionCategory { ConversionCategory.all[categoryIndex] }
    private var output: String {
        guard let value = try? NativeMath().realValue(input, storedVariables: model.storedVariables) else { return "—" }
        let result = category.convert(value, from: from, to: to)
        guard result.isFinite else { return "Out of range" }
        return result.formatted(.number.precision(.significantDigits(1...12)))
    }
    private var numericOutput: String? {
        guard let value = try? NativeMath().realValue(input, storedVariables: model.storedVariables) else { return nil }
        let converted = category.convert(value, from: from, to: to)
        return converted.isFinite ? String(converted) : nil
    }
    var body: some View {
        CalculatorWorkspace { _ in
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Picker("Category", selection: Binding(get: { categoryIndex }, set: { categoryIndex = $0; from = 0; to = 1 })) {
                            ForEach(ConversionCategory.all.indices, id: \.self) { i in
                                Text(ConversionCategory.all[i].name).tag(i)
                            }
                        }.accessibilityIdentifier("conversionCategory")
                        Spacer(minLength: 0)
                        SharedVariablesButton(value: numericOutput) { input = $0 }.labelStyle(.iconOnly)
                        Button { swap(&from, &to) } label: {
                            Image(systemName: "arrow.up.arrow.down").frame(width: 44, height: 44)
                        }.accessibilityLabel("Swap units").accessibilityIdentifier("swapUnits")
                    }
                    HStack {
                        Text("From").font(.caption).foregroundStyle(.secondary).fixedSize()
                        unitPicker("From unit", selection: $from)
                    }.frame(minHeight: 44)
                    Text(input).font(.system(size: 28, weight: .medium, design: .rounded))
                        .lineLimit(1).minimumScaleFactor(0.4).textSelection(.enabled)
                        .accessibilityIdentifier("conversionInput")
                    HStack {
                        Text("To").font(.caption).foregroundStyle(.secondary).fixedSize()
                        unitPicker("To unit", selection: $to)
                    }.frame(minHeight: 44)
                    HStack {
                        Text(output).font(.system(size: 28, weight: .medium, design: .rounded))
                            .lineLimit(1).minimumScaleFactor(0.4).foregroundStyle(Color.calculatorAccent).textSelection(.enabled)
                            .accessibilityIdentifier("conversionResult")
                        Spacer(minLength: 0)
                        Button { UIPasteboard.general.string = output } label: {
                            Image(systemName: "doc.on.doc").frame(width: 44, height: 44)
                        }.accessibilityLabel("Copy result").accessibilityIdentifier("copyConversion")
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(12)
                    .modifier(CalculatorPanel())
            }.scrollBounceBehavior(.basedOnSize)
        } keypad: { pad in
            QuickNumberPad(completion: "Copy", identifierPrefix: "convertKey_", keyHeight: max(0, (pad.height - 24) / 4)) { key in
                if key == "Next" { UIPasteboard.general.string = output }
                else { press(key) }
            }
        }.padding(.horizontal, CalculatorDesign.inset).padding(.bottom, 12)
        .undoable(editState) { saved in
            categoryIndex = saved.category; from = saved.from; to = saved.to; input = saved.input
        }
    }
    private func unitPicker(_ title: String, selection: Binding<Int>) -> some View {
        Picker(title, selection: selection) {
            ForEach(category.units.indices, id: \.self) { i in
                Text(ConversionCategory.label(category.units[i]))
                    .lineLimit(1).minimumScaleFactor(0.6).tag(i)
            }
        }.pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
            .lineLimit(1).minimumScaleFactor(0.6)
            .accessibilityIdentifier(title == "From unit" ? "fromUnit" : "toUnit")
    }
    private func press(_ key: String) {
        if model.storedVariables[input] != nil && (Int(key) != nil || key == ".") { input = "0" }
        switch key {
        case "AC": input = "0"
        case "⌫": input = String(input.dropLast()); if input.isEmpty || input == "-" { input = "0" }
        case "±":
            var selection = NSRange(location: input.utf16.count, length: 0)
            NumberPadEditing.apply(key, text: &input, selection: &selection)
        case "−": if input.hasSuffix("e") { input += "-" } else if !input.contains("e") { input = "-" + input.replacingOccurrences(of: "-", with: "") }
        case "EE": if !input.contains("e") { input += "e" }
        case ".": if !input.contains(".") && !input.contains("e") { input += "." }
        default: if input.count < 32 { input = input == "0" ? key : input + key }
        }
    }
}
