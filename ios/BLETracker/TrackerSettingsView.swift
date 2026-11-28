import Foundation
import SwiftUI

struct TrackerSettingsView: View {
    @ObservedObject var scanner: BluetoothScanner
    @State private var editingID: UUID?
    @State private var draftName = ""

    private var trackers: [BluetoothScanner.TrackerSnapshot] {
        scanner.trackers.values.sorted { $0.id.uuidString < $1.id.uuidString }
    }

    var body: some View {
        List {
            if trackers.isEmpty {
                Section {
                    Label("No trackers saved", systemImage: "dot.radiowaves.left.and.right")
                        .foregroundStyle(.secondary)
                }
            } else {
                Section("Trackers") {
                    ForEach(trackers) { tracker in
                        trackerRow(tracker)
                    }
                }
            }

            Section {
                Text("Names are saved only on this iPhone. Tracker identity uses its local Bluetooth identifier.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func trackerRow(_ tracker: BluetoothScanner.TrackerSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(tracker.displayName)
                        .font(.body.weight(.medium))
                    Text("ID · \(tracker.id.uuidString.suffix(6))")
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if editingID != tracker.id {
                    Button("Edit") { beginEditing(tracker) }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Edit name for \(tracker.displayName)")
                }
            }

            if editingID == tracker.id {
                TextField("Tracker name", text: $draftName)
                    .textInputAutocapitalization(.words)
                    .submitLabel(.done)
                    .accessibilityLabel("Tracker name")

                HStack {
                    Button("Cancel", role: .cancel) {
                        cancelEditing()
                    }
                    .buttonStyle(.borderless)

                    Spacer()

                    Button("Save") {
                        saveName(for: tracker.id)
                    }
                    .fontWeight(.semibold)
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(.vertical, 5)
    }

    private func beginEditing(_ tracker: BluetoothScanner.TrackerSnapshot) {
        editingID = tracker.id
        draftName = tracker.customName ?? ""
    }

    private func cancelEditing() {
        editingID = nil
        draftName = ""
    }

    private func saveName(for id: UUID) {
        let trimmedName = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        scanner.renameTracker(id, customName: trimmedName.isEmpty ? nil : trimmedName)
        cancelEditing()
    }
}
