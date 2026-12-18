import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var scanner = BluetoothScanner()
    @State private var showingSettings = false

    private var trackers: [BluetoothScanner.TrackerSnapshot] {
        scanner.trackers.values.sorted { $0.id.uuidString < $1.id.uuidString }
    }

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { timeline in
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        bluetoothStatus
                        if let status = scanner.findStatus {
                            Text(status).font(.subheadline).foregroundStyle(.secondary)
                        }

                        if trackers.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                    .font(.system(size: 34))
                                    .foregroundStyle(.secondary)
                                Text("No trackers yet")
                                    .font(.headline)
                                Text("Keep this screen open while a tracker is nearby.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity, minHeight: 220)
                        } else {
                            LazyVStack(spacing: 12) {
                                ForEach(trackers) { tracker in
                                    TrackerCard(
                                        tracker: tracker,
                                        bluetoothIsOn: scanner.bluetoothState == .poweredOn,
                                        now: timeline.date,
                                        isFinding: scanner.findingID == tracker.id,
                                        canFind: scanner.findingID == nil && !scanner.disconnecting && scanner.bluetoothState == .poweredOn && tracker.isDetected(at: timeline.date),
                                        toggleFind: {
                                            if scanner.findingID == tracker.id { scanner.stopFinding() }
                                            else { scanner.startFinding(tracker.id) }
                                        }
                                    )
                                }
                            }
                        }

                        Text("Signal strength is a radio measurement and does not indicate exact distance.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(20)
                }
                .background(Color(uiColor: .systemGroupedBackground))
            }
            .navigationTitle("BLE Tracker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 8) {
                        Image("TrackerLogo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 26, height: 26)
                            .accessibilityHidden(true)
                        Text("BLE Tracker")
                            .font(.headline)
                    }
                    .accessibilityElement(children: .combine)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.title3.weight(.semibold))
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Settings")
                }
            }
            .navigationDestination(isPresented: $showingSettings) {
                TrackerSettingsView(scanner: scanner)
            }
            .onAppear { scanner.setForegroundActive(scenePhase == .active) }
            .onChange(of: scenePhase) { phase in
                scanner.setForegroundActive(phase == .active)
            }
        }
    }

    private var bluetoothStatus: some View {
        HStack(spacing: 10) {
            Image(systemName: scanner.bluetoothState == .poweredOn ? "bluetooth" : "exclamationmark.bluetooth")
                .font(.title3)
                .foregroundStyle(scanner.bluetoothState == .poweredOn ? .blue : .secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text(bluetoothTitle)
                    .font(.headline)
                Text(bluetoothDetail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 16))
    }

    private var bluetoothTitle: String {
        scanner.bluetoothState == .poweredOn ? "Bluetooth is on" : "Bluetooth status"
    }

    private var bluetoothDetail: String {
        switch scanner.bluetoothState {
        case .starting: return "Checking Bluetooth…"
        case .poweredOn: return "Scanning while this app is open"
        case .poweredOff: return "Turn on Bluetooth to scan."
        case .unauthorized: return "Bluetooth access is not authorized."
        case .unsupported: return "Bluetooth is not supported on this device."
        case .unavailable: return "Bluetooth is currently unavailable."
        }
    }
}

private struct TrackerCard: View {
    let tracker: BluetoothScanner.TrackerSnapshot
    let bluetoothIsOn: Bool
    let now: Date
    let isFinding: Bool
    let canFind: Bool
    let toggleFind: () -> Void

    private var detected: Bool {
        tracker.isDetected(at: now)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(tracker.displayName)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("ID · \(tracker.id.uuidString.suffix(6))")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                detectionLabel
            }

            HStack(alignment: .top, spacing: 16) {
                metric(title: "Latest signal", value: tracker.latestRSSI.map { "\($0) dBm" } ?? "—")
                metric(title: "Signal quality", value: tracker.smoothedSignal)
            }

            Button(isFinding ? "Stop" : "Find", action: toggleFind)
                .buttonStyle(.borderedProminent)
                .disabled(!isFinding && !canFind)

            metric(
                title: "Last seen this session",
                value: tracker.lastSeen?.formatted(date: .omitted, time: .standard) ?? "Not seen yet"
            )
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.background, in: RoundedRectangle(cornerRadius: 18))
    }

    @ViewBuilder
    private var detectionLabel: some View {
        if !bluetoothIsOn {
            Label("Unavailable", systemImage: "exclamationmark.bluetooth")
                .foregroundStyle(.secondary)
        } else {
            Label(
                detected ? "Detected" : "Not detected",
                systemImage: detected ? "dot.radiowaves.left.and.right" : "antenna.radiowaves.left.and.right.slash"
            )
            .foregroundStyle(detected ? .green : .secondary)
        }
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
