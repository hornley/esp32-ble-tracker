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

    @Published private(set) var bluetoothState: BluetoothState = .starting
    @Published private(set) var latestRSSI: Int?
    @Published private(set) var lastSeen: Date?

    private static let trackerService = CBUUID(string: "CBB44291-EC02-435F-BF96-56A809BD2C17")
    private let detectionTimeout: TimeInterval = 5
    private let readingLimit = 5
    private var recentRSSI: [Int] = []
    private var isForeground = false
    private var central: CBCentralManager!

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
        refreshAuthorizationState()
    }

    var smoothedSignal: String {
        guard !recentRSSI.isEmpty else { return "Waiting for signal" }
        let mean = Double(recentRSSI.reduce(0, +)) / Double(recentRSSI.count)
        if mean >= -60 { return "Strong" }
        if mean >= -75 { return "Fair" }
        return "Weak"
    }

    func setForegroundActive(_ active: Bool) {
        isForeground = active
        updateScanning()
    }

    func isDetected(at now: Date = .now) -> Bool {
        guard let lastSeen else { return false }
        return now.timeIntervalSince(lastSeen) < detectionTimeout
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
        let value = RSSI.intValue
        lastSeen = .now
        guard value != 127 else { return }

        latestRSSI = value
        recentRSSI.append(value)
        if recentRSSI.count > readingLimit {
            recentRSSI.removeFirst(recentRSSI.count - readingLimit)
        }
    }
}
