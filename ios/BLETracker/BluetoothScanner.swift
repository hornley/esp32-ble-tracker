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
    @Published private(set) var trackers: [UUID: TrackerSnapshot] = [:]

    private static let trackerService = CBUUID(string: "CBB44291-EC02-435F-BF96-56A809BD2C17")
    private static let savedNamesKey = "bleTracker.savedNames"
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
        var snapshot = trackers[id] ?? TrackerSnapshot(id: id, customName: savedNames[id])
        snapshot.lastSeen = now

        let value = RSSI.intValue
        if value != 127 {
            snapshot.record(rssi: value, at: now)
        }

        trackers[id] = snapshot
    }
}
