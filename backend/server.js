require("dotenv").config();

const express = require("express");
const cors = require("cors");
const http = require("http");
const path = require("path");
const fs = require("fs");
const bcrypt = require("bcrypt");
const jwt = require("jsonwebtoken");
const Database = require("better-sqlite3");
const { Server } = require("socket.io");
const { connectMQTT, publishMessage, getMqttStatus } = require("./mqtt");

const app = express();
const server = http.createServer(app);
const io = new Server(server, {
  cors: { origin: process.env.CORS_ORIGIN || "*", methods: ["GET", "POST"] }
});
app.use(cors({ origin: process.env.CORS_ORIGIN || "*" }));
app.use(express.json({ limit: "32kb" }));

const dataDir = path.join(__dirname, "data");
fs.mkdirSync(dataDir, { recursive: true });
const db = new Database(path.join(dataDir, "smarthome.db"));
db.pragma("journal_mode = WAL");
db.exec(`
  CREATE TABLE IF NOT EXISTS users (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    username TEXT NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT 'user',
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
  )
`);

const state = {
  mode: "MANUAL",
  devices: { light: false, fan: 0, door: "CLOSE", buzzer: false },
  sensors: { temperature: null, humidity: null, light: null },
  connection: { mqtt: "disconnected", esp32: "unknown", lastSeen: null },
  updatedAt: null,
  sensorUpdatedAt: null,
  lastCommand: null
};
const jwtSecret = process.env.JWT_SECRET || "development-only-change-this-secret";
const authRequired = process.env.AUTH_REQUIRED === "true";
if (authRequired && (!process.env.JWT_SECRET || process.env.JWT_SECRET.length < 32)) {
  throw new Error("Set a JWT_SECRET of at least 32 characters when AUTH_REQUIRED=true");
}

function snapshot() {
  return JSON.parse(JSON.stringify(state));
}
function statusPayload() {
  const current = snapshot();
  return {
    ...current,
    light: current.devices.light,
    fan: current.devices.fan,
    door_open: current.devices.door === "OPEN",
    temperature: current.sensors.temperature,
    humidity: current.sensors.humidity,
    esp32_online: current.connection.esp32 === "online",
    sensorStale: !current.sensorUpdatedAt ||
      Date.now() - Date.parse(current.sensorUpdatedAt) > 30000
  };
}
function emitSnapshot(event = "state:sync") {
  state.updatedAt = new Date().toISOString();
  io.emit(event, snapshot());
}
function sendError(res, status, message) {
  return res.status(status).json({ success: false, error: message });
}
function authenticate(req, res, next) {
  const header = req.headers.authorization || "";
  const token = header.startsWith("Bearer ") ? header.slice(7) : "";
  if (!token) return sendError(res, 401, "Authentication required");
  try {
    req.user = jwt.verify(token, jwtSecret);
    next();
  } catch {
    return sendError(res, 401, "Invalid or expired token");
  }
}
function maybeAuthenticate(req, res, next) {
  if (!authRequired) return next();
  return authenticate(req, res, next);
}
function requireAdmin(req, res, next) {
  if (req.user?.role !== "admin") return sendError(res, 403, "Admin permission required");
  next();
}
function parseDeviceValue(device, value) {
  switch (device) {
    case "light":
      if (typeof value === "boolean") return value ? "ON" : "OFF";
      if (["ON", "OFF"].includes(String(value).toUpperCase())) return String(value).toUpperCase();
      break;
    case "fan":
      if (typeof value === "boolean") return value ? "ON" : "OFF";
      if (["ON", "OFF"].includes(String(value).toUpperCase())) return String(value).toUpperCase();
      if (["0", "1"].includes(String(value))) return String(value) === "1" ? "ON" : "OFF";
      break;
    case "door":
      if (["OPEN", "CLOSE"].includes(String(value).toUpperCase())) return String(value).toUpperCase();
      break;
    case "curtain":
      if (["OPEN", "CLOSE", "STOP"].includes(String(value).toUpperCase())) return String(value).toUpperCase();
      break;
    case "buzzer":
      if (typeof value === "boolean") return value ? "ON" : "OFF";
      if (["ON", "OFF"].includes(String(value).toUpperCase())) return String(value).toUpperCase();
      break;
  }
  return null;
}
const topicFor = {
  light: "home/esp32-01/light/set",
  fan: "home/esp32-01/fan/set",
  door: "home/esp32-01/door/set",
  buzzer: "home/esp32-01/buzzer/set"
};
async function controlDevice(device, value) {
  const normalized = parseDeviceValue(device, value);
  if (normalized === null) throw new Error(`Invalid value for ${device}`);

  // Match the JSON contract implemented by firmware_final.ino.
  let payload;
  if (device === "light" || device === "fan") {
    payload = { state: normalized === "ON" };
  } else if (device === "door") {
    payload = { action: normalized.toLowerCase() };
  } else if (device === "buzzer") {
    if (normalized !== "ON") {
      throw new Error("Buzzer only supports a short beep; OFF is not a firmware command");
    }
    payload = { action: "beep", duration: 500, frequency: 1000 };
  }

  await publishMessage(topicFor[device], payload);
  state.lastCommand = { device, payload, sentAt: new Date().toISOString() };
  return { device, payload, topic: topicFor[device] };
}

connectMQTT(io, state, emitSnapshot);
io.on("connection", socket => {
  socket.emit("state:sync", snapshot());
  socket.on("disconnect", () => {});
});

app.get("/api/health", (req, res) => res.json({
  status: "online", service: "Smart Home Backend", mqtt: getMqttStatus()
}));
app.get("/api/status", (req, res) => res.json(statusPayload()));
app.get("/api/state", (req, res) => res.json(statusPayload()));
app.get("/api/sensors", (req, res) => {
  const ageMs = state.sensorUpdatedAt ? Date.now() - Date.parse(state.sensorUpdatedAt) : null;
  res.json({
    ...state.sensors,
    updatedAt: state.sensorUpdatedAt,
    stale: ageMs === null || ageMs > 30000,
    ageMs
  });
});
app.get("/api/connection", (req, res) => {
  const lastSeenAgeMs = state.connection.lastSeen
    ? Date.now() - Date.parse(state.connection.lastSeen)
    : null;
  res.json({
    ...state.connection,
    esp32: state.connection.esp32 === "offline" || lastSeenAgeMs > 30000
      ? "offline"
      : lastSeenAgeMs === null ? "unknown" : "online",
    lastSeenAgeMs
  });
});

app.post("/api/devices/:device", maybeAuthenticate, async (req, res) => {
  const device = req.params.device;
  if (!topicFor[device] || device === "buzzer") return sendError(res, 404, "Unknown device");
  try {
    const result = await controlDevice(device, req.body?.value);
    res.json({ success: true, ...result });
  } catch (error) {
    sendError(res, error.message.includes("Invalid value") ? 400 : 503, error.message);
  }
});
app.post("/api/mode", maybeAuthenticate, async (req, res) => {
  const mode = String(req.body?.mode || "").toUpperCase();
  if (!["AUTO", "MANUAL"].includes(mode)) return sendError(res, 400, "mode must be AUTO or MANUAL");
  try {
    await publishMessage("home/esp32-01/mode/set", { mode });
    res.json({ success: true, mode, topic: "home/esp32-01/mode/set" });
  } catch (error) { sendError(res, 503, error.message); }
});
app.post("/api/buzzer", maybeAuthenticate, async (req, res) => {
  try {
    const result = await controlDevice("buzzer", req.body?.value);
    res.json({ success: true, ...result });
  } catch (error) {
    sendError(res, error.message.includes("Invalid value") ? 400 : 503, error.message);
  }
});
// Compatibility endpoint for the existing web client; only known home topics are accepted.
app.post("/api/mqtt/publish", maybeAuthenticate, async (req, res) => {
  const allowed = Object.entries(topicFor);
  const match = allowed.find(([, topic]) => topic === req.body?.topic);
  if (!match) return sendError(res, 400, "Unsupported MQTT topic");
  try {
    const result = await controlDevice(match[0], req.body?.message);
    res.json({ success: true, ...result });
  } catch (error) { sendError(res, 503, error.message); }
});

app.post("/api/auth/register", async (req, res) => {
  const username = String(req.body?.username || "").trim();
  const password = String(req.body?.password || "");
  if (!/^[a-zA-Z0-9_.-]{3,32}$/.test(username) || password.length < 8)
    return sendError(res, 400, "Username must be 3-32 characters; password must be at least 8 characters");
  try {
    const hash = await bcrypt.hash(password, 12);
    const result = db.prepare("INSERT INTO users (username, password_hash) VALUES (?, ?)").run(username, hash);
    res.status(201).json({ success: true, user: { id: result.lastInsertRowid, username, role: "user" } });
  } catch (error) {
    if (String(error.code).includes("CONSTRAINT")) return sendError(res, 409, "Username already exists");
    sendError(res, 500, "Could not register user");
  }
});
app.post("/api/auth/login", async (req, res) => {
  const username = String(req.body?.username || "").trim();
  const password = String(req.body?.password || "");
  const user = db.prepare("SELECT id, username, password_hash, role FROM users WHERE username = ?").get(username);
  if (!user || !(await bcrypt.compare(password, user.password_hash)))
    return sendError(res, 401, "Invalid username or password");
  const token = jwt.sign({ id: user.id, username: user.username, role: user.role }, jwtSecret, { expiresIn: "12h" });
  res.json({ success: true, token, user: { id: user.id, username: user.username, role: user.role } });
});
app.get("/api/auth/me", authenticate, (req, res) => {
  res.json({ success: true, user: { id: req.user.id, username: req.user.username, role: req.user.role } });
});
app.patch("/api/admin/users/:id/role", authenticate, requireAdmin, (req, res) => {
  const role = String(req.body?.role || "");
  if (!["admin", "user"].includes(role)) return sendError(res, 400, "role must be admin or user");
  const result = db.prepare("UPDATE users SET role = ? WHERE id = ?").run(role, Number(req.params.id));
  if (!result.changes) return sendError(res, 404, "User not found");
  res.json({ success: true, userId: Number(req.params.id), role });
});

app.use((err, req, res, next) => {
  console.error("[HTTP ERROR]", err.message);
  sendError(res, 500, "Internal server error");
});
// Mark the ESP32 offline when no MQTT heartbeat/data has arrived recently.
setInterval(() => {
  const lastSeen = state.connection.lastSeen;
  if (lastSeen && Date.now() - Date.parse(lastSeen) > 30000 &&
      state.connection.esp32 !== "offline") {
    state.connection.esp32 = "offline";
    io.emit("device-status", { status: "offline" });
    emitSnapshot();
  }
}, 10000).unref();

const PORT = Number(process.env.PORT || 3000);
server.listen(PORT, () => console.log(`Smart Home backend running on port ${PORT}`));

process.on("SIGINT", () => { db.close(); server.close(() => process.exit(0)); });
