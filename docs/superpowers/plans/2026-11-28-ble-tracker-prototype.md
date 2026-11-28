# BLE Tracker Prototype Implementation Plan

> **For agentic workers:** Use the `workflow-implementation` stage to execute this approved plan. Implementation is subagent-only under the project workflow; do not code inline.

**Goal:** Demonstrate one USB-powered ESP32 advertising a BLE identity that a native iPhone app can find in the foreground, with RSSI and session-only last-seen information.

**Architecture:** The ESP32 advertises one custom 128-bit service UUID without a readable device name or personal data. A SwiftUI/CoreBluetooth app scans for that UUID while foregrounded, shows the prototype label and signal state, and keeps last-seen data in memory. The app does not connect; GATT commands, buzzer, location, tracker persistence, background scanning, and battery power remain out of scope.

**Tech Stack:** Arduino IDE with the ESP32 Arduino framework and its supported BLE API; SwiftUI and CoreBluetooth in Xcode; physical ESP32 DevKit V1 Type-C and iPhone.

---

## Scope and workflow status

- The design was approved by the user on 2026-11-28: [approved design](../specs/2026-11-28-ble-tracker-prototype-design.md).
- The user selected local-only work for now. There is no GitHub remote, issue, pull request, or deployment target. Do not create those without a configured repository and a new workflow decision.
- The repository is newly initialized and the design note is untracked. Do not stage or make an initial commit unless the user asks.
- The user requested the implementation stage on 2026-11-28. Follow this plan and its hardware/protocol gates; do not expand the approved scope.
- No wiring is required for the first demo. Keep the board on USB power; do not connect a battery, buzzer, or other component.
- **Implementation status:** chip and UUID are verified; firmware compiled and uploaded with flash hash verification; iOS app source passed review and built for the iPhone SDK. Physical iPhone BLE discovery remains pending because the interactive iPhone surface is locked.

## File map

| Path | Responsibility |
| --- | --- |
| `docs/superpowers/specs/2026-11-28-ble-tracker-prototype-design.md` | Approved behavior, scope, and verified hardware facts. Update hardware facts only after the physical board is inspected. |
| `docs/ble-tracker-protocol.md` | The single source for the UUID and advertisement contract shared by firmware and app. |
| `firmware/ESP32BleTracker/ESP32BleTracker.ino` | ESP32 startup logging and BLE advertisement. |
| `ios/BLETracker/BLETrackerApp.swift` | SwiftUI app entry point. |
| `ios/BLETracker/BluetoothScanner.swift` | CoreBluetooth state, foreground scan, matching, RSSI, and session-only sighting state. |
| `ios/BLETracker/ContentView.swift` | Scanner status, tracker label, RSSI, qualitative signal, and last-seen UI. |
| `ios/BLETracker/Info.plist` | Bluetooth usage description and app configuration. |
| `ios/BLETracker.xcodeproj/` | Xcode project for building and running on the physical iPhone. |

Keep firmware and iOS ownership in separate directories. The coordinator owns the protocol document and integration so parallel coding workers never edit the same files.

## Dependency order

```text
Hardware preflight ─────┐
                        ├─> ESP32 advertiser ───┐
BLE protocol/UUID ──────┤                       ├─> iPhone integration demo
                        └─> iOS scanner ────────┘
```

Hardware preflight and protocol selection can proceed independently. Once both finish, the firmware and iOS scanner tasks can be implemented in parallel in the shared checkout, with exclusive ownership of their listed paths. Integration follows both.

## Task 1: Verify the board and USB development path

**Owner:** Coordinator with the user's physical board  
**Dependencies:** None  
**Files:** Update `docs/superpowers/specs/2026-11-28-ble-tracker-prototype-design.md` with confirmed facts only.

- [x] Connect the board using a USB-C data cable and confirm that a serial port appears in Arduino IDE (`/dev/cu.SLAB_USBtoUART`).
- [x] Read the ESP32 chip family/revision over USB with the Espressif tool bundled with the Arduino ESP32 platform, using the port shown by Arduino IDE.
- [x] Record the detected ESP32-D0WD-V3 revision 3.1 and the visible module/board markings in the design note; the exact module suffix and board revision remain unreadable.
- [x] Check the seller information available in the conversation; exact board revision and regulator details are unavailable, so they remain unverified and battery/current claims remain excluded.
- [x] Select `ESP32 Dev Module` from the installed Arduino core 3.3.2 target definitions only after chip family verification.

**Acceptance:** The chip family/revision and selected Arduino target are recorded. The board powers and exposes serial over USB. No battery, buzzer, or GPIO wiring is introduced.

## Task 2: Freeze the BLE discovery contract

**Owner:** Coordinator  
**Dependencies:** None  
**Files:** Create `docs/ble-tracker-protocol.md`.

- [x] Generate one 128-bit UUID on macOS with `uuidgen`.
- [x] Record the exact UUID in `docs/ble-tracker-protocol.md` and state that firmware and app must use the same value.
- [x] Specify that the advertisement contains the UUID and no readable local name, personal name, or user data.
- [x] Specify that the phone filters for the UUID and labels the match “Prototype tracker.”
- [x] Specify that the first app never connects or pairs; the UUID is used for discovery only. A later buzzer feature may add a writable GATT characteristic under this service.

**Acceptance:** Firmware and app have one exact, shared UUID contract, with no personal identifier in the advertisement.

## Task 3: Implement the ESP32 advertiser

**Owner:** Coding worker — GPT 6 Luna, Medium reasoning  
**Dependencies:** Tasks 1 and 2  
**Files:** Create `firmware/ESP32BleTracker/ESP32BleTracker.ino` only.

- [x] Initialize serial logging and print startup and advertising status.
- [x] Initialize the BLE stack supported by the verified chip and selected Arduino core.
- [x] Configure the custom UUID from `docs/ble-tracker-protocol.md`; do not set a readable local device name.
- [x] Advertise the UUID continuously using non-connectable advertising; no GATT service, characteristic, or app connection flow is present.
- [x] Compile with ESP32 Arduino core 3.3.2 and upload to `/dev/cu.SLAB_USBtoUART` while the board is USB-powered; esptool verified the flash hashes.

**Acceptance:** The board starts from USB, reports advertising status over serial, and emits the agreed UUID. No buzzer, battery, GATT command characteristic, or app connection is implemented.

## Task 4: Implement the iPhone foreground scanner

**Owner:** Coding worker — GPT 6 Luna, Medium reasoning  
**Dependencies:** Task 2; can proceed in parallel with Task 3 after the UUID is frozen  
**Files:** Create the listed files under `ios/BLETracker/` and `ios/BLETracker.xcodeproj/` only.

- [x] Create a native SwiftUI iOS app in Xcode with the bundle name `BLETracker`.
- [x] Add `NSBluetoothAlwaysUsageDescription` with a plain explanation that the app scans for the nearby prototype BLE tracker.
- [x] Implement a `BluetoothScanner` using CoreBluetooth. Display Bluetooth powered-on, powered-off, unauthorized, and unsupported states distinctly.
- [x] Scan for the exact protocol UUID only while the app is foregrounded; stop scanning when the app leaves the foreground.
- [x] On each matching advertisement, store the latest numeric RSSI and current session's last-seen timestamp in memory. Do not persist state, request location, or connect to the peripheral. Ignore CoreBluetooth's unavailable RSSI sentinel for signal metrics while still recording the sighting.
- [x] Derive a “Strong / Fair / Weak” label from the arithmetic mean of the most recent five RSSI readings. Use initial bands of Strong at or above −60 dBm, Fair from −61 through −75 dBm, and Weak below −75 dBm; keep these bands easy to tune after observation.
- [x] Treat a match as currently detected while an advertisement has arrived within the last five seconds. After that, show “Not currently detected” and retain the last-seen timestamp.
- [x] Render the friendly app label “Prototype tracker,” current detection state, latest RSSI in dBm, smoothed signal label, and last-seen time. Do not render a distance estimate.
- [x] Build for the iPhoneOS SDK with Xcode. The build succeeded.
- [ ] Install and run on the user's physical iPhone. The Mac currently requires a login to unlock iPhone Mirroring, and no physical device is available through the device-control tool.

**Acceptance:** The app builds and runs on the iPhone, exposes the expected Bluetooth states, scans only in the foreground for the shared UUID, and renders all agreed scanner information without persistence, location, connection, or distance claims.

## Task 5: Integrate and demonstrate the first prototype

**Owner:** Coordinator; final review by GPT 6.1 Sol, Low reasoning  
**Dependencies:** Tasks 3 and 4  
**Files:** Update only the design note with observed hardware/behavior and any tuned RSSI bands or timeout.

- [ ] Start the advertiser over USB and confirm its serial status.
- [ ] Open the scanner on the physical iPhone and confirm discovery of “Prototype tracker.”
- [ ] Confirm that RSSI updates in dBm and the qualitative label changes smoothly enough for use.
- [ ] Move the tag farther away and through different orientations/obstacles; confirm RSSI generally weakens without treating it as distance.
- [ ] Let the tag leave radio range; confirm the five-second timeout marks it not currently detected while last-seen time remains visible.
- [ ] Tune the signal bands or timeout only from the observed results, then record the chosen values in the design note.
- [ ] Review the complete firmware/app result against the acceptance criteria and deferred scope.

**Acceptance:** One USB-powered ESP32 is consistently discoverable by the foreground iPhone app; RSSI, signal label, detected state, and session last-seen time behave as specified. There are no battery, location, background scanning, or GATT command claims.

## Later work, excluded from this plan

After this demo is stable, plan separate follow-up work for local tracker registration and persistence, GATT/buzzer hardware and bounded ring commands, iOS background behavior, optional location logging, and measured portable power. Do not include these in the first implementation.

## Execution note

This plan ends at planning. If implementation is requested later, use the `workflow-implementation` stage, run the firmware and iOS coding tasks as bounded subagent work in their non-overlapping directories, then integrate and review under one coordinator. No implementation, staging, initial commit, remote configuration, issue, pull request, or deployment was performed while writing this plan.
