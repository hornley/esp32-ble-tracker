# BLE Tracker Prototype Protocol

The ESP32 advertises the public service UUID `CBB44291-EC02-435F-BF96-56A809BD2C17` without a readable name. The app scans in the foreground and uses CoreBluetooth's per-device identifier for locally saved names. RSSI is a radio measurement, not an exact distance.

## Find mode

The connectable service exposes writable characteristic `CBB44292-EC02-435F-BF96-56A809BD2C17`. A write with response contains exactly one byte: `0` stops; `2` through `20` set the beep period in tenths of a second. Other lengths and values are ignored. The active buzzer on GPIO21 sounds for 100 ms per period. The app reads connected RSSI approximately once per second and maps -100 to -40 dBm to 2.0 to 0.2 seconds, clamping outside that range. It reports a command sent only after the BLE write is acknowledged; this does not verify the buzzer physically sounded.

The app cancels the connection on Stop or when it leaves the foreground. The firmware stops on disconnect and after five seconds without a valid command, then resumes advertising on disconnect. A lost link or suspension may therefore leave the buzzer sounding until the timeout.

## Security limitation

This prototype does not authenticate or encrypt commands. Anyone nearby who knows the public UUID can connect and control the buzzer, and potentially prevent the owner's connection. Do not rely on it for security or privacy; pairing and authorization are needed before deployment in an untrusted environment.
