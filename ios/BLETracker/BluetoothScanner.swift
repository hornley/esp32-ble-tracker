import Combine
import CoreBluetooth
import Foundation

@MainActor
final class BluetoothScanner: NSObject, ObservableObject {
    enum BluetoothState: Equatable {
        case starting
        case poweredOn
        case poweredOff
        case unauthorized
        case unsupported
        case unavailable
    }

    struct TrackerSnapshot: Identifiable, Equatable {
        let id: UUID
        var customName: String?
        var latestRSSI: Int?
        var lastSeen: Date?
        private var recentRSSI: [Int]

        var displayName: String {
            if let customName, !customName.isEmpty { return customName }
            return "Prototype tracker · \(id.uuidString.suffix(6))"
        }

        var smoothedSignal: String {
            guard !recentRSSI.isEmpty else { return "Waiting for signal" }
            let mean = Double(recentRSSI.reduce(0, +)) / Double(recentRSSI.count)
            if mean >= -60 { return "Strong" }
            if mean >= -75 { return "Fair" }
            return "Weak"
        }

        fileprivate init(
            id: UUID,
            customName: String? = nil,
            latestRSSI: Int? = nil,
            lastSeen: Date? = nil,
            recentRSSI: [Int] = []
        ) {
            self.id = id
            self.customName = customName
            self.latestRSSI = latestRSSI
            self.lastSeen = lastSeen
            self.recentRSSI = recentRSSI
        }

        func isDetected(at now: Date = .now) -> Bool {
            guard let lastSeen else { return false }
            return now.timeIntervalSince(lastSeen) < 5
        }

        fileprivate mutating func record(rssi: Int, at date: Date) {
            latestRSSI = rssi
            lastSeen = date
            recentRSSI.append(rssi)
            if recentRSSI.count > 5 {
                recentRSSI.removeFirst(recentRSSI.count - 5)
            }
        }
    }

    @Published private(set) var bluetoothState: BluetoothState = .starting
    @Published private(set) var disconnecting = false
    @Published private(set) var findingID: UUID?
    @Published private(set) var findStatus: String?
    @Published private(set) var trackers: [UUID: TrackerSnapshot] = [:]

    private static let trackerService = CBUUID(string: "CBB44291-EC02-435F-BF96-56A809BD2C17")
    private static let commandUUID = CBUUID(string: "CBB44293-EC02-435F-BF96-56A809BD2C17")
    private static let savedNamesKey = "bleTracker.savedNames"
    private var peripherals: [UUID: CBPeripheral] = [:]
    private var findingPeripheral: CBPeripheral?
    private var disconnectingPeripheral: CBPeripheral?
    private var commandCharacteristic: CBCharacteristic?
    private var findTimer: Timer?
    private var findStarted = false
    private var pendingRSSI = false
    private var savedNames: [UUID: String] = [:]
    private var isForeground = false
    private var central: CBCentralManager!

    override init() {
        super.init()
        restoreSavedTrackers()
        central = CBCentralManager(delegate: self, queue: .main)
        refreshAuthorizationState()
    }

    func renameTracker(_ id: UUID, customName: String?) {
        let trimmedName = customName?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let trimmedName, !trimmedName.isEmpty {
            savedNames[id] = trimmedName
        } else {
            savedNames.removeValue(forKey: id)
        }
        persistSavedNames()

        var snapshot = trackers[id] ?? TrackerSnapshot(id: id)
        snapshot.customName = savedNames[id]
        trackers[id] = snapshot
    }

    func setForegroundActive(_ active: Bool) {
        isForeground = active
        updateScanning()
    }

    func startFinding(_ id: UUID) {
        guard isForeground, bluetoothState == .poweredOn, !disconnecting, let peripheral = peripherals[id] else { return }
        stopFinding()
        findingID = id
        findingPeripheral = peripheral
        findStatus = "Connecting…"
        peripheral.delegate = self
        central.connect(peripheral)
        findTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pollFind() }
        }
        findDeadline = Date().addingTimeInterval(10)
    }

    func stopFinding() {
        findTimer?.invalidate()
        findTimer = nil
        if let peripheral = findingPeripheral {
            if let commandCharacteristic, peripheral.state == .connected {
                peripheral.writeValue(Data([0]), for: commandCharacteristic, type: .withResponse)
            }
            if peripheral.state != .disconnected {
                disconnectingPeripheral = peripheral
                disconnecting = true
                central.cancelPeripheralConnection(peripheral)
            }
        }
        findingID = nil
        findingPeripheral = nil
        commandCharacteristic = nil
        findStarted = false
        pendingRSSI = false
        findStatus = nil
    }

    private var findDeadline = Date.distantPast

    private func failFinding(_ message: String) {
        stopFinding()
        findStatus = message
    }

    private func pollFind() {
        guard let peripheral = findingPeripheral else { return }
        if !findStarted && Date() > findDeadline {
            failFinding("Find stopped: tracker did not respond.")
        } else if findStarted && isForeground && !pendingRSSI {
            pendingRSSI = true
            peripheral.readRSSI()
        }
    }

    private func restoreSavedTrackers() {
        guard let storedNames = UserDefaults.standard.dictionary(forKey: Self.savedNamesKey) as? [String: String] else {
            return
        }

        for (identifier, name) in storedNames {
            guard let id = UUID(uuidString: identifier) else { continue }
            let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedName.isEmpty else { continue }
            savedNames[id] = trimmedName
            trackers[id] = TrackerSnapshot(id: id, customName: trimmedName)
        }
    }

    private func persistSavedNames() {
        let storedNames = Dictionary(uniqueKeysWithValues: savedNames.map { ($0.key.uuidString, $0.value) })
        UserDefaults.standard.set(storedNames, forKey: Self.savedNamesKey)
    }

    private func refreshAuthorizationState() {
        switch CBManager.authorization {
        case .denied, .restricted:
            bluetoothState = .unauthorized
        case .allowedAlways:
            break
        case .notDetermined:
            break
        @unknown default:
            bluetoothState = .unavailable
        }
    }

    private func updateScanning() {
        guard isForeground, bluetoothState == .poweredOn else {
            if central?.isScanning == true { central.stopScan() }
            return
        }

        if central.isScanning == false {
            central.scanForPeripherals(
                withServices: [Self.trackerService],
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
            )
        }
    }
}

extension BluetoothScanner: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            bluetoothState = .poweredOn
        case .poweredOff:
            bluetoothState = .poweredOff
        case .unauthorized:
            bluetoothState = .unauthorized
        case .unsupported:
            bluetoothState = .unsupported
        case .resetting, .unknown:
            bluetoothState = .starting
        @unknown default:
            bluetoothState = .unavailable
        }
        refreshAuthorizationState()
        if bluetoothState != .poweredOn {
            if findingID != nil { failFinding("Find stopped: Bluetooth is unavailable.") }
            disconnectingPeripheral = nil
            disconnecting = false
        }
        updateScanning()
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let now = Date.now
        let id = peripheral.identifier
        peripherals[id] = peripheral
        var snapshot = trackers[id] ?? TrackerSnapshot(id: id, customName: savedNames[id])
        snapshot.lastSeen = now

        let value = RSSI.intValue
        if value != 127 {
            snapshot.record(rssi: value, at: now)
        }

        trackers[id] = snapshot
    }
}

extension BluetoothScanner: CBPeripheralDelegate {
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard peripheral === findingPeripheral else { central.cancelPeripheralConnection(peripheral); return }
        findStatus = "Setting up…"
        peripheral.discoverServices([Self.trackerService])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        if peripheral === disconnectingPeripheral { disconnectingPeripheral = nil; disconnecting = false }
        guard peripheral === findingPeripheral else { return }
        failFinding("Could not connect: \(error?.localizedDescription ?? "unknown error")")
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if peripheral === disconnectingPeripheral { disconnectingPeripheral = nil; disconnecting = false }
        guard peripheral === findingPeripheral else { return }
        failFinding("Find stopped: \(error?.localizedDescription ?? "tracker disconnected")")
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard peripheral === findingPeripheral else { return }
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == Self.trackerService }) else {
            failFinding("Find unavailable: tracker service not found."); return
        }
        peripheral.discoverCharacteristics([Self.commandUUID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard peripheral === findingPeripheral else { return }
        guard error == nil, let characteristic = service.characteristics?.first(where: { $0.uuid == Self.commandUUID && $0.properties.contains(.write) }) else {
            failFinding("Find unavailable: buzzer control not found."); return
        }
        commandCharacteristic = characteristic
        peripheral.writeValue(Data([1]), for: characteristic, type: .withResponse)
    }

    func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        guard peripheral === findingPeripheral else { return }
        pendingRSSI = false
        guard error == nil, (-127...0).contains(RSSI.intValue), var snapshot = trackers[peripheral.identifier] else { return }
        snapshot.record(rssi: RSSI.intValue, at: .now)
        trackers[peripheral.identifier] = snapshot
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard peripheral === findingPeripheral, characteristic.uuid == Self.commandUUID else { return }
        if let error { failFinding("Find stopped: \(error.localizedDescription)"); return }
        findStarted = true
        findStatus = "Find started. The tracker stops after 5 minutes or if the connection or signal is lost."
    }
}
