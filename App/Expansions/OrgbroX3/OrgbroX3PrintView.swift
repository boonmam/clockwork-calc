#if CLOCKWORK_X3_EXPANSION
import SwiftUI

struct OrgbroX3PrintView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var printer = OrgbroX3Printer()
    @State private var raster: OrgbroX3Raster?
    @State private var error: String?
    @AppStorage("x3SlowTransfer") private var compatibilityMode = false
    let paperWidth: Int
    let makePlot: () throws -> URL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Experimental X3 printing").font(.headline)
                    Text("Turn on your X3 and close Snap & Tag or other printer apps. Select only your printer below.").font(.callout)
                    Text(printer.status).font(.callout).accessibilityIdentifier("x3PrinterStatus")
                    HStack {
                        Button("Scan for printers", systemImage: "antenna.radiowaves.left.and.right", action: printer.scan)
                            .disabled(printer.connected || printer.busy)
                        if printer.connected { Button("Disconnect", action: printer.disconnect).disabled(printer.busy) }
                    }.buttonStyle(.bordered)
                    Toggle("Slow transfer (compatibility)", isOn: $compatibilityMode)
                        .font(.callout).disabled(printer.busy)
                    Button("Small test print", systemImage: "printer") {
                        do {
                            let test = try OrgbroX3Raster.testPrint(paperWidth: paperWidth)
                            printer.printRaster(test.bytes, compatibilityMode: compatibilityMode, feed: 200)
                        } catch { self.error = error.localizedDescription }
                    }.buttonStyle(.bordered).disabled(!printer.connected || printer.busy)
                        .accessibilityIdentifier("x3SmallTestPrint")
                    Text("Prints a title, line, and black blocks, with extra paper for tearing. Fast transfer is the default.").font(.caption).foregroundStyle(.secondary)
                    if !printer.connected {
                        ForEach(printer.devices, id: \.identifier) { device in
                            Button { printer.connect(device) } label: {
                                VStack(alignment: .leading) {
                                    Text(device.name ?? "Bluetooth printer")
                                    Text(device.identifier.uuidString.suffix(8)).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    if let error { Text(error).foregroundStyle(.red) }
                    if let raster {
                        Text("\(paperWidth) mm roll · centered · \(raster.height) raster rows").font(.caption)
                        Image(uiImage: raster.image).resizable().scaledToFit().border(.gray)
                            .accessibilityLabel("Exact monochrome print preview")
                        if printer.busy {
                            ProgressView(value: printer.progress)
                            Button("Stop transfer", role: .destructive, action: printer.cancel)
                        } else {
                            Button("Print plot", systemImage: "printer.fill") { printer.printRaster(raster.bytes, compatibilityMode: compatibilityMode) }
                                .buttonStyle(.borderedProminent).disabled(!printer.connected)
                                .accessibilityIdentifier("x3PrintPlot")
                        }
                    }
                    Text("Uses the X3 BLE FF02 protocol. Transfer complete means data was sent, not that printing is confirmed. Paper, battery, and printer errors are not reported. Closing this panel or leaving the app stops the connection; part of the plot may already have printed.")
                        .font(.caption).foregroundStyle(.secondary)
                }.padding()
            }
            .navigationTitle("ORGBRO X3").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .task {
                guard raster == nil else { return }
                do {
                    let url = try makePlot(); defer { try? FileManager.default.removeItem(at: url) }
                    guard let image = UIImage(contentsOfFile: url.path) else { throw CalculationError(message: "Could not load plot image.") }
                    raster = try OrgbroX3Raster.render(image, paperWidth: paperWidth)
                } catch { self.error = error.localizedDescription }
            }
            .onDisappear { printer.disconnect() }
            .onChange(of: scenePhase) { _, phase in if phase == .background { printer.cancel() } }
        }
    }
}
#endif
