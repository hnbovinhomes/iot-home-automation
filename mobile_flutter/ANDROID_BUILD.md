cd# Build the Smart Home Android app

This is a Flutter Android app project. The Android native Gradle scaffold is generated
on your computer by Flutter so it matches the Flutter SDK installed there.

## Requirements
- Flutter SDK installed and added to PATH
- Android Studio installed, with Android SDK + platform tools
- `flutter doctor` should show Android toolchain ready
- Node.js backend running on the same Wi-Fi network as the phone
- ESP32 and backend connected to the configured MQTT broker

## Build an installable APK (Windows)
1. Open PowerShell in this `mobile_flutter` folder.
2. Run `flutter doctor` and fix any Android toolchain errors.
3. Run:

   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass
   .\build_android.ps1
   ```

4. Enter the LAN IPv4 address of the PC running the Node.js backend.
   Find it with `ipconfig` (use the Wi-Fi adapter's IPv4 Address).
5. When the build finishes, install `SmartHome-IoT-debug.apk` on your Android phone.

The script creates `android/` using `flutter create`, enables INTERNET and local HTTP
traffic for the Android app, downloads packages, builds the APK and copies it beside
the script.

## Network requirements
- The phone and backend PC must be connected to the same Wi-Fi/LAN.
- Start the backend on port 3000 and allow inbound TCP port 3000 in Windows Firewall.
- Do not enter `localhost` or `127.0.0.1` for a physical phone. Those addresses point
  to the phone itself. Use the PC's LAN IPv4 address instead.
- For Android Emulator, the host PC is normally reachable at `10.0.2.2`; the build
  script is intended for a physical phone and asks for the PC LAN IP.

## Current app capabilities
- Light ON/OFF
- Fan ON/OFF
- Door OPEN/CLOSE
- Buzzer ON/OFF
- AUTO/MANUAL mode
- Temperature and humidity readings
- Backend and ESP32 connection status

The supplied ESP32 firmware currently defines `CURTAIN_MOTOR_ENABLED false`.
The curtain motor is intentionally disabled in that firmware, so a working curtain
control is not exposed in this Android UI.

## Backend and MQTT
The Android app talks to the Node.js backend, not directly to HiveMQ.
The backend publishes `/set` commands and updates the app only from ESP32 `/state`
messages. Keep the MQTT broker address, port, username and password consistent in
`backend/.env` and the ESP32 firmware.

## Release APK
For a signed release APK, configure an Android signing key and Gradle signing
configuration first. Do not distribute a debug APK as a production release.
