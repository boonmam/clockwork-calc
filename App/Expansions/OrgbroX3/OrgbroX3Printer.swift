#if CLOCKWORK_X3_EXPANSION
// Ported from OpenLabel (MIT). See bundled OpenLabel.txt.
import CoreBluetooth
import Combine

final class OrgbroX3Printer: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var devices: [CBPeripheral] = []
    @Published var status = "Bluetooth starting…"
    @Published var connected = false
    @Published var busy = false
    @Published var progress = 0.0
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writer: CBCharacteristic?
    private var pending = Data()
    private var total = 0
    private var timer: Timer?
    private var timeout: Timer?
    private var lastWrite = Date()
    private var scanRequested = false
    override init() { super.init(); status = "Scan to connect your X3" }
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        status = central.state == .poweredOn ? "Ready to scan" : "Enable Bluetooth and allow access in Settings"
        if central.state != .poweredOn { reset() }
        else if scanRequested { scanRequested = false; scan() }
    }
    func scan() {
        if central == nil { scanRequested = true; central = CBCentralManager(delegate: self, queue: .main); return }
        guard central.state == .poweredOn, !busy else { return }
        devices = []; status = "Searching nearby devices…"
        central.scanForPeripherals(withServices: nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
            guard let self else { return }; self.central.stopScan()
            if self.peripheral == nil { self.status = self.devices.isEmpty ? "No devices found. Turn on your X3 and close Snap & Tag." : "Select your X3 to connect" }
        }
    }
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        if peripheral.name != nil && !devices.contains(where: { $0.identifier == peripheral.identifier }) { devices.append(peripheral) }
    }
    func connect(_ device: CBPeripheral) {
        guard !busy else { return }; disconnect(); central.stopScan(); peripheral = device; device.delegate = self
        status = "Connecting to \(device.name ?? "printer")…"; central.connect(device)
        timeout = Timer.scheduledTimer(withTimeInterval: 15, repeats: false) { [weak self] _ in
            guard let self, !self.connected else { return }; self.disconnect(); self.status = "Connection timed out. Wake your printer and retry."
        }
    }
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) { guard self.peripheral === peripheral else { return }; peripheral.discoverServices(nil) }
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard self.peripheral === peripheral else { return }
        if let error { fail(error.localizedDescription); return }
        for service in peripheral.services ?? [] { peripheral.discoverCharacteristics(nil, for: service) }
    }
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard self.peripheral === peripheral else { return }
        if let error { fail(error.localizedDescription); return }
        for c in service.characteristics ?? [] {
            if c.uuid == CBUUID(string: "FF02"), c.properties.contains(.writeWithoutResponse) {
                writer = c; connected = true; timeout?.invalidate(); status = "Connected · \(peripheral.name ?? "X3")"
            }
        }
    }
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) { guard self.peripheral === peripheral else { return }; fail(error?.localizedDescription ?? "Connection failed") }
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard self.peripheral?.identifier == peripheral.identifier else { return }
        reset(); status = error?.localizedDescription ?? "Disconnected"
    }
    func disconnect() { central?.stopScan(); scanRequested = false; timeout?.invalidate(); if let peripheral { central?.cancelPeripheralConnection(peripheral) }; reset() }
    private func reset() { timeout?.invalidate(); timer?.invalidate(); pending.removeAll(); busy = false; connected = false; writer = nil; peripheral = nil }
    private func fail(_ message: String) { disconnect(); status = message }
    func printRaster(_ raster: [UInt8], compatibilityMode: Bool = false, feed: Int = 200) {
        guard connected, !busy, !raster.isEmpty, raster.count % 108 == 0 else { return }
        lastWrite = Date()
        pending = OrgbroX3Protocol.job(raster: raster, feed: feed); total = pending.count; progress = 0; busy = true; status = "Sending plot…"
        timer = Timer.scheduledTimer(withTimeInterval: compatibilityMode ? 0.08 : 0.002, repeats: true) { [weak self] _ in self?.sendNext() }
    }
    private func sendNext() {
        guard let peripheral, let writer, connected else { fail("Printer disconnected"); return }
        guard peripheral.canSendWriteWithoutResponse else {
            if Date().timeIntervalSince(lastWrite) > 15 { fail("Transfer stalled. Reconnect and retry; part of the plot may have printed.") }; return
        }
        let count = min(240, peripheral.maximumWriteValueLength(for: .withoutResponse), pending.count)
        guard count > 0 else { fail("Printer does not accept data"); return }
        peripheral.writeValue(Data(pending.prefix(count)), for: writer, type: .withoutResponse)
        lastWrite = Date()
        pending.removeFirst(count); progress = Double(total - pending.count) / Double(total)
        if pending.isEmpty {
            timer?.invalidate(); status = "Data sent · waiting for printer…"
            busy = false; status = "Transfer complete · check printed output"
        }
    }
    func cancel() { disconnect(); status = "Transfer stopped. Part of the label may have printed." }
}

#endif
