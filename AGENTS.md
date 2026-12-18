# Project guidance

This project contains an ESP32 Arduino BLE tracker in `firmware/ESP32BleTracker` and an iPhone app in `ios/BLETracker`. The BLE command protocol is documented in `docs/ble-tracker-protocol.md`.

Build firmware with Arduino CLI using the ESP32 Arduino core and target `esp32:esp32:esp32`. Run firmware logic checks with `c++ -std=c++11 firmware/tests/find_command_test.cpp -o /tmp/find_command_test && /tmp/find_command_test`. Build the iPhone app using the `BLETracker` scheme in `ios/BLETracker.xcodeproj` and Xcode. Hardware verification requires an ESP32 and an iPhone; Bluetooth signal strength is approximate.

Do not write code comments or docstrings in source code, tests, scripts, configuration, or generated code. This includes inline, block, documentation, TODO, and FIXME comments. Reject newly added code comments or docstrings with the required automatic language-aware check; review alone is insufficient.

Install the comment gate dependency with `python3 -m pip install Pygments==2.19.2`, then run `python3 -m unittest discover -s scripts -p 'test_*.py'` and `python3 scripts/comment_gate.py origin/main`. Replace `origin/main` with the recorded PR base commit when validating a PR. The gate includes untracked, non-ignored files.
