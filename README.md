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
