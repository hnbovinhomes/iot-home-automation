# Smart Home IoT

Project layout:
- `backend/`: Express API, HiveMQ/MQTT client, Socket.IO, SQLite user store and JWT authentication.
- `frontend/`: browser dashboard.
- `mobile_flutter/`: Flutter mobile client.

## 1. Backend setup

```bash
cd backend
npm install
```

Copy `.env.example` to `.env` and enter the HiveMQ connection details. Do not commit `.env`.

```bash
npm run dev
```

Health check: `http://localhost:3000/api/health`

The backend subscribes to `home/esp32-01/#`. It forwards device and sensor state to browser/mobile clients through Socket.IO and maintains the latest in-memory snapshot.

## 2. HTTP API

| Method | Endpoint | Purpose |
|---|---|---|
| GET | `/api/health` | Backend and MQTT health |
| GET | `/api/status` | Current mode, devices, sensors and connection |
| GET | `/api/state` | Compatibility alias for status |
| GET | `/api/sensors` | Latest sensor values and timestamp |
| GET | `/api/connection` | MQTT and ESP32 connection state |
| POST | `/api/devices/light` | `{ "value": true }` |
| POST | `/api/devices/fan` | `{ "value": true }` or fan level 0-3 |
| POST | `/api/devices/door` | `{ "value": "OPEN" }` / `CLOSE` |
| POST | `/api/devices/curtain` | `{ "value": "OPEN" }`, `CLOSE`, or `STOP` |
| POST | `/api/mode` | `{ "mode": "AUTO" }` or `MANUAL` |
| POST | `/api/buzzer` | `{ "value": true }` |
| POST | `/api/auth/register` | Create user |
| POST | `/api/auth/login` | Login and receive JWT |
| GET | `/api/auth/me` | Current authenticated user |
| PATCH | `/api/admin/users/:id/role` | Admin-only role change (`{ "role": "admin" }` or `user`) |

Set `AUTH_REQUIRED=true` to require a bearer JWT for device/mode/buzzer control. For a classroom/local demo, the default is `false`; authentication endpoints are still available. Change `JWT_SECRET` before enabling authentication. The first registered user receives the regular `user` role. Promote the intended administrator manually in `backend/data/smarthome.db`; only an admin token can then call the role-change endpoint.

## 3. MQTT topic contract

The MQTT prefix is `home/esp32-01/`. The direction and topic names below follow the supplied topic specification exactly.

| Topic | Direction | Purpose |
|---|---|---|
| `home/esp32-01/light/set` | Backend → ESP32 | Light command (`ON` / `OFF`) |
| `home/esp32-01/light/state` | ESP32 → Backend | Actual light state (`ON` / `OFF`) |
| `home/esp32-01/fan/set` | Backend → ESP32 | Fan command (`ON` / `OFF`) |
| `home/esp32-01/fan/state` | ESP32 → Backend | Actual fan state (`ON` / `OFF`) |
| `home/esp32-01/door/set` | Backend → ESP32 | Door command (`OPEN` / `CLOSE`) |
| `home/esp32-01/door/state` | ESP32 → Backend | Actual door state (`OPEN` / `CLOSE`) |
| `home/esp32-01/mode/set` | Backend → ESP32 | Mode command (`AUTO` / `MANUAL`) |
| `home/esp32-01/mode/state` | ESP32 → Backend | Current mode (`AUTO` / `MANUAL`) |
| `home/esp32-01/buzzer/set` | Backend → ESP32 | Buzzer command (`ON` / `OFF`) |
| `home/esp32-01/sensors/state` | ESP32 → Backend | Sensor JSON, e.g. `{"temperature":28.5,"humidity":65}` |
| `home/esp32-01/ack` | ESP32 → Backend | Command acknowledgement |
| `home/esp32-01/status` | ESP32 → Backend | ESP32 connection status (`ONLINE` / `OFFLINE`) |

**Important:** `/set` and `/state` are deliberately different. The backend publishes commands only to `/set`; the ESP32 publishes the real hardware state to `/state` after applying a command. Do not subscribe to `/state` for commands, and do not publish commands to `/state`.

The backend subscribes to `home/esp32-01/#`. MQTT QoS 1 confirms broker receipt, not physical actuator completion. The app should treat the ESP32 `/state` or `/ack` message as confirmation.

The screenshot does not define a curtain topic. Therefore the supplied web and Flutter control interfaces omit curtain control rather than inventing an MQTT topic. If the hardware supports a curtain, add its topic pair to the agreed contract before wiring it into the clients.

## 4. Socket.IO events

- `state:sync`: complete snapshot on connect and after updates.
- `device-state` / `device:update`: device state.
- `sensor-update` / `sensor:update`: sensor readings.
- `mqtt-status`: broker connection status.
- `device-status`: ESP32 online/offline status.

## 5. Flutter setup

```bash
cd mobile_flutter
flutter pub get
flutter run --dart-define=API_BASE_URL=http://YOUR_COMPUTER_LAN_IP:3000 --dart-define=SOCKET_URL=http://YOUR_COMPUTER_LAN_IP:3000
```

Use the computer's LAN IP, not `localhost`, when testing on a physical phone. Ensure the phone and computer are on the same network and allow port 3000 through the computer firewall. For the browser dashboard opened on another device, append `?backend=http://YOUR_COMPUTER_LAN_IP:3000` to the page URL.

## 6. Hardware limitations to confirm

- Desk lamp and brightness control are omitted because the current hardware/firmware does not provide those functions.
- Curtain control is OPEN/CLOSE (and STOP is accepted by the API); it is not a percentage slider.
- Gas alerts are not displayed because a gas sensor is not present in the current hardware scope.
- The all-off action turns the light and fan off and commands the door to close.
- Temperature and humidity are shown only after real MQTT sensor messages arrive; no fabricated sensor values are used.

## 7. Connection troubleshooting

1. Check `/api/health` and confirm `mqtt: online`.
2. Check `/api/connection` for MQTT and ESP32 status.
3. Confirm ESP32 subscribes to the exact control topics and publishes `home/esp32-01/status` as `ONLINE`.
4. Publish a JSON sensor message to `home/esp32-01/sensors/state`, for example `{"temperature":28.5,"humidity":65}`.
5. Remember that broker publish success is not the same as physical actuator acknowledgement.


## Firmware payload contract (firmware_final.ino)
Backend publishes JSON payloads, not plain text:
- `light/set`: `{"state":true}` or `{"state":false}`
- `fan/set`: `{"state":true}` or `{"state":false}`
- `door/set`: `{"action":"open"}` or `{"action":"close"}`
- `mode/set`: `{"mode":"AUTO"}` or `{"mode":"MANUAL"}`
- `buzzer/set`: `{"action":"beep","duration":500,"frequency":1000}`

ESP32 reports JSON state on `/light/state`, `/fan/state`, `/door/state`,
`/mode/state`, `/sensors/state`, `/ack`, and `/status`.


## 9. Repeatable local startup guide (Windows)

This section describes how to start the existing local setup again on the laptop and Android phone. Run commands in separate PowerShell windows where indicated. The project root is the folder containing `backend/` and `mobile_flutter/`.

### 9.1 Start the laptop and network

1. Connect the laptop to Wi-Fi.
2. Connect the Android phone to the same Wi-Fi network.
3. Start Docker Desktop and wait until Docker is ready.
4. Open PowerShell and check the laptop's Wi-Fi IPv4 address:

```powershell
ipconfig
```

Find **Wireless LAN adapter Wi-Fi → IPv4 Address**. The previously used address was `192.168.100.2`; it may be different on another network.

> The phone and ESP32 must be able to reach the laptop over the local network. A phone using mobile data cannot normally reach a private laptop address such as `192.168.100.2`.

### 9.2 Start the existing HiveMQ container

```powershell
docker start hivemq
docker ps
```

Confirm that the existing container named `hivemq` is running and that host port `1883` is mapped to the broker's MQTT listener.

Do not create a second broker container on port `1883`; the existing `hivemq` container already uses that port.

### 9.3 Check the backend environment

Open `backend/.env`. For the current local Docker setup, the MQTT settings are:

```env
MQTT_URL=mqtt://localhost:1883
MQTT_USERNAME=
MQTT_PASSWORD=
```

`localhost` is correct because the Node.js backend and Docker-published HiveMQ port are on the same laptop. Keep `.env` private and do not commit it to Git.

### 9.4 Start the Node.js backend

Open a new PowerShell window:

```powershell
cd C:\School\IoT\SmartHome-Android-Project\iot-home-automation\backend
npm run dev
```

Keep this window open. Expected startup messages include:

```text
Smart Home backend running on port 3000
Connected to MQTT broker
Subscribed to home/esp32-01/#
```

Check the backend from another PowerShell window:

```powershell
Invoke-RestMethod http://localhost:3000/api/health
```

Confirm that the backend is online and MQTT reports `online`.

### 9.5 Update the laptop IP in the Flutter configuration

If the laptop's IPv4 address has changed, update the API and Socket.IO address used by the phone.

File: `mobile_flutter/lib/core/config/app_config.dart`

The two default backend URLs should use the laptop's current LAN IP and port `3000`, for example:

```dart
defaultValue: 'http://192.168.100.2:3000',
```

Replace `192.168.100.2` with the current IPv4 address. Values supplied with `--dart-define` can override the defaults.

### 9.6 Start the Flutter app on the Android phone

Open another PowerShell window:

```powershell
cd C:\School\IoT\SmartHome-Android-Project\iot-home-automation\mobile_flutter
flutter pub get
flutter devices
```

Find the Android device ID shown by `flutter devices`, then run (replace the example ID if it differs):

```powershell
flutter run -d 10CF1S0DLN0018R
```

Alternatively, supply the current laptop IP explicitly:

```powershell
flutter run -d 10CF1S0DLN0018R --dart-define=API_BASE_URL=http://192.168.100.2:3000 --dart-define=SOCKET_URL=http://192.168.100.2:3000
```

Replace the IP and device ID as needed. Keep the laptop and phone on the same Wi-Fi network.

To check phone-to-backend connectivity, open this URL in Chrome on the phone, replacing the IP if needed:

`http://192.168.100.2:3000/api/health`

### 9.7 Optional: monitor MQTT messages

Open another PowerShell window and run:

```powershell
docker run --rm -it eclipse-mosquitto:2 mosquitto_sub -h host.docker.internal -p 1883 -t "home/esp32-01/#" -v
```

Leave the subscriber running. Operate the app and confirm that command messages appear, for example:

```text
home/esp32-01/light/set {"state":true}
home/esp32-01/fan/set {"state":true}
home/esp32-01/door/set {"action":"open"}
home/esp32-01/mode/set {"mode":"AUTO"}
```

### 9.8 Optional: simulate sensor readings

Only use this test when the physical ESP32 is not publishing real readings. In PowerShell:

```powershell
$payload = '{"temperature":28.5,"humidity":65}'
$payload | docker run --rm -i eclipse-mosquitto:2 mosquitto_pub -h host.docker.internal -p 1883 -t "home/esp32-01/sensors/state" -s
```

The subscriber should show valid JSON with double quotes around the keys:

```text
home/esp32-01/sensors/state {"temperature":28.5,"humidity":65}
```

The Flutter dashboard and sensor history should then display `28.5°C` and `65%`. Invalid JSON such as `{temperature:28.5,humidity:65}` will not be parsed by the backend.

### 9.9 Optional: simulate ESP32 connection status

Only use these test messages when the real ESP32 is not publishing its own status.

Simulate online:

```powershell
docker run --rm eclipse-mosquitto:2 mosquitto_pub -h host.docker.internal -p 1883 -t "home/esp32-01/status" -m "online"
```

The dashboard should show **ESP32 Device — Online** in green.

Simulate offline:

```powershell
docker run --rm eclipse-mosquitto:2 mosquitto_pub -h host.docker.internal -p 1883 -t "home/esp32-01/status" -m "offline"
```

The dashboard should show **ESP32 Device — Offline** in red.

These messages test the MQTT-to-backend-to-Flutter status path. They do not prove that a physical ESP32 is connected.

### 9.10 Prepare the ESP32 when the hardware is available

Firmware file: `hardware/firmware_final/firmware_final.ino`

Before uploading:

1. Connect the ESP32 to the laptop with USB.
2. Open the firmware in Arduino IDE.
3. Select the correct ESP32 board (the tested setup used **ESP32 Dev Module**).
4. Select the ESP32's COM port.
5. Confirm that the saved Wi-Fi SSID/password entries are correct.
6. Update `MQTT_BROKER` to the laptop's current Wi-Fi IPv4 address. The tested local setup used:

```cpp
const char* MQTT_BROKER = "192.168.100.2";
const int MQTT_PORT = 1883;
const char* MQTT_USERNAME = "";
const char* MQTT_PASSWORD = "";
```

7. Keep the broker port at `1883` for this local setup.
8. Verify and upload the sketch.
9. Open Serial Monitor at the baud rate configured in the firmware.
10. Confirm that the ESP32 connects to Wi-Fi and MQTT and publishes its status.
11. Check that the app changes to Online.
12. Test real sensor readings and then test each physical actuator.

The firmware can try saved Wi-Fi networks, but the MQTT broker address is still a separate setting. If the laptop moves to a different network and receives a different IP address, update `MQTT_BROKER` and upload the firmware again, unless broker discovery or a stable LAN address has been configured.

When testing real hardware, stop publishing simulated sensor/status messages. Test messages can overwrite the real device's readings or status.

### 9.11 Daily startup checklist

- [ ] Laptop connected to Wi-Fi.
- [ ] Phone connected to the same Wi-Fi.
- [ ] Docker Desktop running.
- [ ] Laptop IPv4 address checked.
- [ ] HiveMQ container `hivemq` started.
- [ ] Backend `.env` MQTT URL checked.
- [ ] Backend started with `npm run dev`.
- [ ] `/api/health` reports backend and MQTT online.
- [ ] Flutter app launched on the phone using the current laptop IP.
- [ ] ESP32 powered on and connected (when hardware is available).
- [ ] Dashboard shows the expected ESP32 status.

### 9.12 Shut down

1. Stop the Flutter run session with `q` in its terminal (or close the app).
2. Stop the backend with `Ctrl+C`.
3. If you want to stop the MQTT broker too:

```powershell
docker stop hivemq
```

Do not remove the HiveMQ container. The next startup uses `docker start hivemq`.
