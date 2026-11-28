import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var scanner = BluetoothScanner()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let detected = scanner.isDetected(at: timeline.date)
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("BLE Tracker")
                        .font(.largeTitle.bold())
                    Text(bluetoothMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 16) {
                    Text("Prototype tracker")
                        .font(.title2.weight(.semibold))
                    if scanner.bluetoothState == .poweredOn {
                        Label(
                            detected ? "Currently detected" : "Not currently detected",
                            systemImage: detected ? "dot.radiowaves.left.and.right" : "antenna.radiowaves.left.and.right.slash"
                        )
                        .foregroundStyle(detected ? .green : .secondary)
                    } else {
                        Label("Detection unavailable", systemImage: "exclamationmark.bluetooth")
                            .foregroundStyle(.secondary)
                    }

                    metric(title: "Latest signal", value: scanner.latestRSSI.map { "\($0) dBm" } ?? "—")
                    metric(title: "Signal quality", value: scanner.smoothedSignal)
                    metric(title: "Last seen this session", value: scanner.lastSeen.map {
                        $0.formatted(date: .omitted, time: .standard)
                    } ?? "Not seen yet")
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20))

                Text("Signal strength is a radio measurement and does not indicate exact distance.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Color(uiColor: .systemGroupedBackground))
            .onAppear { scanner.setForegroundActive(scenePhase == .active) }
            .onChange(of: scenePhase) { phase in
                scanner.setForegroundActive(phase == .active)
            }
        }
    }

    private var bluetoothMessage: String {
        switch scanner.bluetoothState {
        case .starting: return "Checking Bluetooth…"
        case .poweredOn: return "Bluetooth is on"
        case .poweredOff: return "Bluetooth is off. Turn it on to scan."
        case .unauthorized: return "Bluetooth access is not authorized."
        case .unsupported: return "Bluetooth is not supported on this device."
        case .unavailable: return "Bluetooth is currently unavailable."
        }
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.body.weight(.medium))
        }
    }
}
