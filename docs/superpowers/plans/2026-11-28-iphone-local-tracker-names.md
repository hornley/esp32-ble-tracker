# iPhone Local Tracker Names Implementation Plan

> **For agentic workers:** Use the `workflow-implementation` stage to execute this approved plan. All code changes are subagent-only under the project workflow.

**Goal:** Let the user give each discovered ESP32 tracker its own name, saved locally on this iPhone, and manage those names from a separate Settings screen opened by a horizontal three-dot button.

**Architecture:** Keep the existing foreground scan and shared service UUID. Track each `CBPeripheral.identifier` separately in the iOS app. Persist only the user's optional name per identifier in `UserDefaults`; keep RSSI samples and last-seen timestamps in memory for the current app session. The app and ESP32 do not connect, pair, or exchange names.

**Tech stack:** SwiftUI, CoreBluetooth, Foundation `UserDefaults`, Xcode project.

## Workflow status

- The user approved the spec on 2026-11-28: [iPhone local tracker names spec](../specs/2026-11-28-iphone-local-tracker-names.md).
- On 2026-11-29, the user changed the workflow and requested a public repository and pull request. The intended repository is `hornley/esp32-ble-tracker`. No issue or deployment is requested.
- Existing uncommitted edits to the BLE demo progress documents predate this feature. Preserve them and keep this change limited to its spec, plan, and listed iOS files.
- No firmware change, connection flow, location, background scanning, account, or cloud sync is in scope.
- **Implementation status:** Code, simulator checks, and single-tracker physical checks are complete. Two-device hardware validation remains pending until a second ESP32 is available.

## File ownership

| Path | Responsibility | Owner |
| --- | --- | --- |
| `ios/BLETracker/BluetoothScanner.swift` | Per-peripheral discovery, RSSI history, detection, and local name persistence | Coding worker A |
| `ios/BLETracker/ContentView.swift` | Main tracker list and three-dot navigation to Settings | Coding worker B |
| `ios/BLETracker/TrackerSettingsView.swift` | Settings list and name editing UI | Coding worker B |
| `ios/BLETracker.xcodeproj/project.pbxproj` | Register the new Settings view source file | Coding worker B |
| `ios/BLETracker/Assets.xcassets/` and `ios/BLETracker/Branding/` | App icon, in-app title logo, and editable SVG source | Coordinator |
| `ios/BLETracker/Info.plist` | Home Screen app label | Coordinator |
| `docs/superpowers/specs/2026-11-28-iphone-local-tracker-names.md` | Approved behavior and acceptance criteria | Coordinator |
| `docs/superpowers/plans/2026-11-28-iphone-local-tracker-names.md` | Task sequence and execution status | Coordinator |

The coding workers own disjoint Swift source paths. Only worker B changes the Xcode project file. The coordinator owns integration and review.

## Shared API contract

Worker A exposes tracker snapshots keyed by the CoreBluetooth peripheral UUID. Each snapshot contains the identifier, a display name, optional latest RSSI, a per-tracker smoothed signal label, session last-seen time, and current detection state. `BluetoothScanner` publishes the tracker snapshots and provides a name-update method accepting a peripheral UUID and optional custom name. Worker B builds the main list and Settings view against that contract; coordinate any needed signature change before integration rather than editing worker A's file.

Persist a dictionary from peripheral UUID strings to trimmed custom names. Removing or saving a whitespace-only name deletes that dictionary entry. Saved identifiers remain in the Settings and main-screen lists after relaunch; without a sighting in the current session, they have no RSSI or last-seen value and are not currently detected.

For an unnamed tracker, show `Prototype tracker` plus a short suffix from its local CoreBluetooth identifier so multiple unnamed trackers remain distinguishable. Do not read or store a BLE MAC address.

## Dependency order

```text
Approved spec and API contract
          ├──> Task 1: scanner state and local persistence ──┐
          └──> Task 2: main list and Settings UI ───────────┴──> Task 3: integration and validation
```

Tasks 1 and 2 can proceed in parallel after agreeing to the API contract above. Task 3 follows both.

## Task 1: Track multiple peripherals and persist their names

**Owner:** Coding worker — GPT 6 Luna, Medium reasoning
**Dependencies:** Approved spec and shared API contract
**Files:** `ios/BLETracker/BluetoothScanner.swift` only.

- [x] Replace the scanner's single latest-sighting state with per-peripheral snapshots keyed by `CBPeripheral.identifier`.
- [x] Keep the current service UUID filter, foreground-only scan lifecycle, and Bluetooth state handling.
- [x] Keep latest RSSI, the five-reading smoothing window, last-seen time, and five-second detection status separate for each peripheral.
- [x] Persist only custom names in `UserDefaults`; restore named peripheral entries on app launch without restoring sighting metrics.
- [x] Provide the shared published snapshot and rename API described above.

**Acceptance:** Multiple matching peripherals can be represented independently; each name persists across app launches; RSSI and last-seen remain session-only; no BLE connection or firmware behavior is introduced.

## Task 2: Add the tracker list and Settings name editor

**Owner:** Coding worker — GPT 6 Luna, Medium reasoning
**Dependencies:** Approved spec and shared API contract; may run in parallel with Task 1
**Files:** `ios/BLETracker/ContentView.swift`, `ios/BLETracker/TrackerSettingsView.swift`, and `ios/BLETracker.xcodeproj/project.pbxproj` only.

- [x] Show one row per current or saved tracker, with its display name, detection state, current RSSI, signal label, and session last-seen value.
- [x] Add a horizontal ellipsis button that opens a separate Settings screen.
- [x] List known tracker identities in Settings and provide per-tracker Edit, Save, and Cancel behavior.
- [x] Trim surrounding whitespace; a blank saved name restores the default label.
- [x] Keep Bluetooth status visible and preserve the no-exact-distance explanation.
- [x] Register the new Settings view in the Xcode project.
- [x] Use the supplied square artwork as the Home Screen icon and compact title logo, keep the SVG source, and set the app label to `BLE Tracker`.

**Acceptance:** The user can tell trackers apart, open Settings from the three-dot button, rename one tracker without affecting another, cancel edits, and clear a custom name back to its default.

## Task 3: Integrate, review, and validate

**Owner:** Coordinator; spec-compliance and code-quality reviews by GPT 6.1 Sol, Low reasoning
**Dependencies:** Tasks 1 and 2
**Files:** Integrated iOS source and this plan's execution status.

- [x] Integrate the scanner API with both views and resolve any type or project-file issues.
- [x] Build for iOS Simulator and as a signed iPhoneOS app using the Personal Team configured in Xcode.
- [x] Install and run the updated app on the physical iPhone through Xcode/iPhone Mirroring. Confirm Bluetooth-on status, foreground scanning status, and navigation to the separate Settings screen.
- [x] With an ESP32 advertising nearby, verify discovery, per-tracker Settings entry, rename, Save, and updated main-screen row with live RSSI/last-seen.
- [x] Complete physical Cancel, clear-to-default, relaunch persistence, and foreground/resume checks. Entering `Should Not Save` and canceling left the default label unchanged. Clearing the saved name restored `Prototype tracker · 812458` in Settings. After force-quitting and relaunching, `Office Tracker` was restored; RSSI and last-seen were empty until the nearby ESP32 was rediscovered. Backgrounding the app for eight seconds and returning resumed discovery. The UI cannot show scan state while the app is backgrounded; source lifecycle handling stops scans whenever the scene is inactive.
- [ ] Verify two distinct ESP32 peripherals on hardware. Simulator behavior was checked with two synthetic saved identifiers; hardware validation remains pending.
- [x] Complete spec-compliance and code-quality reviews, then a final review of the integrated change.
- [x] Record build and device results here and in the spec.

**Acceptance:** The approved spec is implemented without firmware changes; per-iPhone names survive app relaunch and remain distinct by peripheral identifier. Overall implementation completion requires successful review and applicable validation. Multi-device hardware proof may remain pending until a second ESP32 is available.

## Execution status

- Task 1 and Task 2 are implemented and passed spec-compliance and code-quality review. The complete change passed final review.
- The iOS Simulator build and signed iPhoneOS build succeeded. The project now selects Xcode automatic signing with the user's Personal Team so the connected phone can install the app.
- The physical iPhone discovered one ESP32. Settings opened, the name `Office Tracker` was saved, and the main card updated to show it alongside live RSSI and last-seen values. A later force-quit and fresh launch restored `Office Tracker`; the app showed no RSSI or last-seen value until the nearby ESP32 was rediscovered.
- Physical Cancel left the default label unchanged when an unsaved `Should Not Save` draft was discarded. Clearing the saved name restored `Prototype tracker · 812458`; this default label was confirmed again after saving.
- The app was backgrounded for eight seconds, then brought back to the foreground, where scanning resumed and the ESP32 was rediscovered. Background scan activity itself is not visible in the app UI; source lifecycle handling stops scans while the scene is inactive.
- Final integrated review on 2026-11-29 included the Xcode Personal Team signing change and passed with no blocking findings. `git diff --check` and `plutil -lint` passed for the project and Info.plist.
- The supplied square artwork is included in the asset catalog as `AppIcon` and `TrackerLogo`; its editable SVG is preserved in `ios/BLETracker/Branding/`. The Home Screen label is `BLE Tracker`. The simulator build succeeded, and `assetutil` confirmed both assets are compiled. Visual device inspection is pending because the simulator is owned by another worktree.
- Simulator UI inspection confirmed per-tracker editing, Cancel, Save, whitespace trimming, blank-to-default, saved-name persistence after relaunch, and two distinct synthetic tracker identities. The simulator does not support CoreBluetooth, so these checks do not prove BLE discovery or multi-device hardware behavior.
- Two-tracker hardware validation remains pending because only one ESP32 is available. No automated test suite was run.
