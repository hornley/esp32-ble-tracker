# BLE Tracker Prototype Design

**Status:** Approved for planning  
**Date:** 2026-11-28

**Approval record:** The user approved the architecture and this written design in chat on 2026-11-28. Work is proceeding local-only; no GitHub issue or pull request is configured.

## Goal

Prove that the user's USB-powered ESP32 board can advertise over BLE and that a native iPhone app can discover it in the foreground. The app will show current detection, RSSI as a rough signal cue, and the last time it saw the tag during the current app session.

This is a personal proximity prototype. It does not provide GPS tracking, exact distance, crowdsourced finding, or AirTag-like background behavior.

## Confirmed context and hardware limits

- The seller described the board as “ESP32 CP2102.” CP2102 is the USB-to-serial bridge, not the ESP32 model.
- The photos show a board silkscreened “ESP32 DevKit V1 Type-C,” with a classic ESP32 module that appears to be an ESP-WROOM-32. The module suffix and exact board revision are not readable.
- USB enumeration confirms a Silicon Labs CP2102 USB-to-UART bridge at `/dev/cu.SLAB_USBtoUART`.
- A read-only esptool 5.1.0 chip query over that port identified the silicon as **ESP32-D0WD-V3, revision 3.1**, with Wi-Fi and Bluetooth support. No firmware was written during identification.
- The board exposes labeled 3V3, VIN, and GND pins, and has a USB-C connector. The regulator capacity, battery/charging circuitry, and onboard LED GPIO are unverified.
- Development environment: Arduino IDE. A Mac with Xcode and a physical iPhone are available.
- The installed ESP32 Arduino core is 3.3.2 and includes the generic `ESP32 Dev Module` target. Use this target for the first USB-powered proof; no GPIO-specific hardware is needed.
- Initial power: USB only. No battery or external components are part of this phase.

The chip family is verified. The module suffix, board revision, and regulator specifications remain unconfirmed; do not infer battery capability or regulator current from the board photo. No wiring plan is needed for the first demo.

## Proposed architecture

```text
ESP32 DevKit (USB powered)
  └─ BLE advertisement with custom service UUID
       └─ iPhone CoreBluetooth foreground scan
            └─ SwiftUI screen: detection, RSSI, signal label, session last-seen
```

### ESP32 firmware

- Use the Arduino framework through Arduino IDE for the first proof of concept, after confirming the chip family and selecting a compatible board target.
- Advertise a custom 128-bit service UUID, chosen once and kept identical in firmware and the iOS app.
- Do not put a personal name or other personal data in the advertisement. Do not include a readable device name in the first version.
- The phone does not connect, pair, or send commands in this phase. The buzzer and its GATT command characteristic are later work.
- Keep USB serial logging available for startup and advertising status.

### iPhone app

- Use native SwiftUI and CoreBluetooth. Scan only while the scanner screen is active and the app is in the foreground.
- Filter for the prototype service UUID. Show a friendly app label such as “Prototype tracker”; do not rely on the BLE device name as the label.
- Show Bluetooth/scanning state, whether the tracker is currently detected, the latest RSSI in dBm, a smoothed qualitative signal label, and the last-seen time.
- Keep last-seen state in memory only. Closing the app ends that session; tracker registration, friendly naming, and persistence are later milestones.
- Do not request location permission or record location in this phase.
- Do not enable iOS background BLE modes or state restoration in this phase.

### RSSI and detection behavior

- Present RSSI as a radio measurement, not as meters or an exact distance.
- Show the latest numeric RSSI and derive a simple “Strong / Fair / Weak” label from a short rolling average of recent readings, reducing label flicker while keeping the number responsive.
- Treat label thresholds as initial calibration values to adjust using observations at different orientations, rooms, and distances.
- Update last-seen time whenever a matching advertisement arrives. If no advertisement has arrived for an initial five-second timeout, show “Not currently detected” while retaining the last-seen time. Tune the timeout during real-device testing.
- If Bluetooth is off or authorization is denied, show a clear state instead of reporting that the tracker is missing.

## Scope

### Included

- USB-powered BLE advertising from one ESP32.
- Foreground discovery on one physical iPhone.
- Current RSSI, a smoothed qualitative signal label, current detection state, and session-only last-seen time.
- Basic handling for Bluetooth unavailable or unauthorized states.

### Deferred

- GATT commands, buzzer wiring, and ring/stop controls.
- Tracker registration, user-assigned names, and persistence across app launches.
- Phone location at sighting time.
- iOS background scanning and state restoration.
- Battery selection, charging/protection, runtime estimates, and portable power.
- Crowdsourced tracking, backend, accounts, GPS, exact-distance claims, and production hardware.

## First demo acceptance criteria

1. The board runs from USB with no additional wiring.
2. The ESP32 advertises the selected prototype UUID.
3. The native iPhone app discovers the matching advertisement while open in the foreground.
4. The app shows the tracker label, current detection state, RSSI in dBm, signal label, and last-seen time.
5. Moving farther away generally weakens RSSI; leaving radio range eventually changes the state to not currently detected while preserving the session's last-seen time.
6. The UI does not translate RSSI to a precise distance or claim background tracking.

## Phased work after spec review

1. **Hardware preflight:** Confirm the ESP32 chip over USB, board target, data-cable/serial connection, and relevant board documentation. Keep USB power; do not add battery or buzzer wiring.
2. **Advertiser proof:** Build the minimal Arduino firmware and verify the UUID advertisement with the iPhone app or a BLE scanner during debugging.
3. **Foreground scanner:** Build the SwiftUI/CoreBluetooth screen and verify discovery and Bluetooth permission/state handling on the physical iPhone.
4. **Signal behavior:** Observe RSSI while changing distance, orientation, and obstacles; tune smoothing, label bands, and the disappearance timeout.
5. **Later feature planning:** Revisit local tracker registration, GATT/buzzer, location, background behavior, and portable power as separate decisions after the first demo works.

## Decisions still gated by hardware verification

- Exact ESP32 module suffix and silicon revision.
- Exact board revision and its regulator specifications.
- Onboard LED GPIO, if later needed.
- Arduino board target and BLE library/core settings.
- Minimum iOS deployment target, based on the iPhone's installed iOS version.

These details do not block agreement on the USB-powered discovery architecture, but they must be checked before board-specific configuration or wiring guidance.
