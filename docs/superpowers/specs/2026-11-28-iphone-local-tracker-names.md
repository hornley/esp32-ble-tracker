# iPhone Local Tracker Names

**Status:** Implemented; single-tracker physical validation complete; two-tracker hardware validation pending
**Date:** 2026-11-28

**Approval record:** The user approved this specification and requested an implementation plan in chat on 2026-11-28. The user selected names stored on the iPhone, a separate Settings screen, a horizontal three-dot menu button, and separate names for multiple ESP32 trackers.

## Goal

Let the user assign a recognizable name to each ESP32 tracker and keep those names on this iPhone across app launches. The app remains a foreground BLE scanner; the tracker firmware does not need to store names or accept connections.

## Proposed behavior

- Keep scanning for the existing prototype service UUID while the app is active in the foreground.
- Maintain a local entry for each matching peripheral, keyed by CoreBluetooth's `CBPeripheral.identifier`, rather than a BLE address.
- Show a tracker list on the main screen. Each row shows its saved name, current detection state, latest RSSI, and last-seen time for the current app session.
- For trackers without a custom name, show `Prototype tracker` with a short identifier suffix so multiple unnamed trackers are distinguishable.
- Put a horizontal ellipsis (three-dot) button on the main screen. It opens a separate Settings screen listing known trackers and their names.
- Use the supplied square name-tag artwork as the iPhone Home Screen icon and as a compact logo beside the `BLE Tracker` title. Keep the editable SVG source in the repository; iOS may apply its standard rounded mask to the Home Screen icon.
- Show `BLE Tracker` as the installed app's Home Screen label.
- Let the user edit a name and explicitly save or cancel. Trim surrounding whitespace; saving an empty value restores the default label. Duplicate custom names are allowed because each row remains tied to its peripheral identifier.
- Save only tracker identifiers and custom names in local app storage on this iPhone. Keep sighting time and RSSI history session-only, as in the current design.
- On a later launch, show saved tracker entries as not currently detected until matching advertisements arrive.

## Scope and limits

- Support multiple trackers that advertise the existing shared service UUID.
- Names are local to this iPhone; they do not follow the ESP32 to another phone.
- Do not connect, pair, change ESP32 firmware, advertise personal names, or write user names to BLE.
- Do not add accounts, cloud sync, location, background scanning, GATT commands, or buzzer controls.
- CoreBluetooth's peripheral identifier is the phone-local key. If iOS no longer associates a tracker with that identifier, its saved name may not match the tracker; no BLE MAC address is stored or displayed.

## Acceptance criteria

1. The three-dot button opens the separate Settings screen.
2. A user can rename each discovered tracker; Save updates the main-screen row and Cancel leaves the saved name unchanged.
3. A blank or whitespace-only name resets that tracker to its default display label.
4. Two matching ESP32 peripherals can appear as separate rows and retain separate names on this iPhone.
5. Saved names remain after closing and reopening the app, while RSSI history and last-seen time remain session-only.
6. The app continues to scan only in the foreground, and the firmware and BLE advertisement contract remain unchanged.

## Validation

**Implementation record — 2026-11-28**

- The scanner, tracker list, three-dot Settings navigation, local name editor, and Xcode project registration are implemented. Spec-compliance, code-quality, and final reviews passed.
- The iOS Simulator build and signed iPhoneOS build succeeded after selecting the user's Personal Team for automatic signing in Xcode.
- Simulator UI inspection verified Save, Cancel, whitespace trimming, blank-to-default, name persistence after relaunch, and separate names for two synthetic tracker identifiers. RSSI and last-seen values were absent after relaunch as expected. Simulator CoreBluetooth is unsupported, so these entries do not verify physical BLE behavior.
- The updated app was installed and launched on the physical iPhone through iPhone Mirroring. One ESP32 was discovered; saving `Office Tracker` updated the physical Settings row and main tracker card, which showed live RSSI and last-seen updates.

**Physical follow-up — 2026-11-29**
- A force-quit and fresh launch restored `Office Tracker`. The tracker initially had no RSSI or last-seen value; these appeared after its BLE advertisement was rediscovered.
- Physical Cancel discarded an unsaved `Should Not Save` draft and left the default name unchanged. Clearing the custom name restored `Prototype tracker · 812458`, confirmed in Settings.
- The app was backgrounded for eight seconds and then foregrounded; scanning resumed and rediscovered the ESP32. Background scan activity itself was not visible, while source lifecycle handling confirms scans stop when the scene is inactive.
- The final integrated review on 2026-11-29 included the Xcode Personal Team signing change and passed with no blocking findings. `git diff --check` and `plutil -lint` passed for the project and Info.plist.
- Only one ESP32 was available, so separate names for two physical trackers remain unverified. Simulator checks with two synthetic identifiers passed.

**App branding — 2026-11-29**

- Added the provided square artwork to the iOS asset catalog for both the Home Screen icon and in-app title logo, and preserved its editable SVG in `ios/BLETracker/Branding/`.
- Set the installed app label to `BLE Tracker`. The simulator build succeeded and the compiled asset catalog contains both `AppIcon` and `TrackerLogo`. The simulator UI could not be opened because its device is owned by another worktree, so visual rendering on a device remains unverified.

## Validation steps

- Build and run the app on the physical iPhone through iPhone Mirroring.
- Verify editing, saving, canceling, reset-to-default, and persistence across a force-quit and fresh app launch.
- Verify separate names with two matching peripherals when a second ESP32 is available. Until then, multi-peripheral separation remains unverified on hardware.
