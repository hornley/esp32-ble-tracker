# BLE Tracker Prototype Protocol

The ESP32 advertises the public service UUID `CBB44291-EC02-435F-BF96-56A809BD2C17` without a readable name. The app scans in the foreground and uses CoreBluetooth's per-device identifier for locally saved names. RSSI is a radio measurement, not an exact distance.

## Find mode

The connectable service exposes writable characteristic `CBB44293-EC02-435F-BF96-56A809BD2C17`. A write with response contains exactly one byte: `1` starts Find and `0` stops it. Other lengths and values are ignored. This characteristic differs from the old phone-driven protocol, so mismatched firmware and app versions cannot silently claim to support Find.

While connected, the ESP32 reads the peer's RSSI approximately once per second and maps -100 to -40 dBm to beep periods of 2.0 to 0.2 seconds, clamping outside that range. The active buzzer on GPIO21 sounds for 100 ms per period. The app reports that Find started after the BLE write is acknowledged; this does not verify the buzzer physically sounded.

The app keeps the connection when backgrounded or locked. Background execution and the connection are controlled by iOS and are not guaranteed; scanning remains foreground-only. The tracker stops on an explicit stop, disconnect, failed or timed-out RSSI read, or after five minutes. It disconnects on RSSI failure or expiry, and resumes advertising on disconnect. A lost link may continue sounding until the BLE disconnect is detected. Start a new session to continue after five minutes. Force-quitting or termination may end the connection; the app does not restore a session after relaunch.

## Security limitation

This prototype does not authenticate or encrypt commands. Anyone nearby who knows the public UUID can connect and control the buzzer, and potentially prevent the owner's connection. Do not rely on it for security or privacy; pairing and authorization are needed before deployment in an untrusted environment.
