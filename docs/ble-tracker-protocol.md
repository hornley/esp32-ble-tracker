# BLE Tracker Prototype Protocol

## Discovery identifier

- **Custom 128-bit service UUID:** `CBB44291-EC02-435F-BF96-56A809BD2C17`
- The ESP32 advertises this UUID; the iPhone scans for this UUID.
- The app displays a friendly label, `Prototype tracker`, instead of relying on an advertised name.
- The advertisement contains no readable local name, user-assigned label, personal data, or stable per-user identifier.

This UUID identifies the prototype service. It is public discovery metadata, not a secret, authentication token, or unique physical-device identity.

## First-version behavior

- The app discovers advertisements in the foreground and reads RSSI from CoreBluetooth scan results.
- The app does not connect, pair, read characteristics, or write commands.
- The ESP32 does not advertise a buzzer command or expose a command characteristic in the first version.
- If the ESP32 BLE stack requires a matching primary GATT service to advertise the UUID, the firmware may expose that empty service. No GATT data exchange is part of the first demo.

## Future extension

When buzzer control is approved, keep this service UUID and add a separate writable characteristic for a bounded ring/stop command. Define command format, authorization, timeout, and privacy behavior before adding it.
