const mqtt = require("mqtt");

let client;
let io;
let sharedState;
let broadcast;

const PREFIX = "home/esp32-01/";

function getMqttStatus() {
  return client?.connected ? "online" : "offline";
}

function connectMQTT(socketServer, state, emitState) {
  io = socketServer;
  sharedState = state;
  broadcast = emitState;

  if (!process.env.MQTT_URL) {
    console.error("MQTT_URL is missing. Add it to backend/.env");
    return null;
  }

  client = mqtt.connect(process.env.MQTT_URL, {
    username: process.env.MQTT_USERNAME || undefined,
    password: process.env.MQTT_PASSWORD || undefined,
    clientId: `smarthome_backend_${Math.random().toString(16).slice(2, 8)}`,
    clean: true,
    reconnectPeriod: 5000,
    connectTimeout: 10000,
    protocolVersion: 5
  });

  client.on("connect", () => {
    console.log("Connected to MQTT broker");
    sharedState.connection.mqtt = "online";
    io.emit("mqtt-status", { status: "online" });
    client.subscribe(`${PREFIX}#`, { qos: 1 }, err => {
      if (err) console.error("MQTT subscription error:", err.message);
      else console.log(`Subscribed to ${PREFIX}#`);
    });
    broadcast();
  });

  client.on("message", (topic, message, packet) => {
    const payload = message.toString().trim();
    // Ignore this backend's own publish echo; it is not ESP32 confirmation.
    if (packet?.properties?.userProperties?.source === "backend-command") {
      io.emit("mqtt-command-published", { topic, payload });
      return;
    }

    const suffix = topic.startsWith(PREFIX) ? topic.slice(PREFIX.length) : "";
    const upper = payload.toUpperCase();
    const now = new Date().toISOString();
    sharedState.connection.lastSeen = now;

    let parsedJson = null;
    try { parsedJson = JSON.parse(payload); } catch {}

    const deviceMap = {
      "light/state": ["light", data => typeof data?.state === "boolean" ? data.state : null],
      "fan/state": ["fan", data => typeof data?.state === "boolean" ? (data.state ? 1 : 0) : null],
      "door/state": ["door", data => typeof data?.door_open === "boolean" ? (data.door_open ? "OPEN" : "CLOSE") : null],
      "mode/state": ["mode", data => ["AUTO", "MANUAL"].includes(String(data?.mode || "").toUpperCase()) ? String(data.mode).toUpperCase() : null]
    };

    if (deviceMap[suffix]) {
      const [device, parse] = deviceMap[suffix];
      const parsed = parse(parsedJson);
      if (parsed !== null) {
        if (device === "mode") sharedState.mode = parsed;
        else sharedState.devices[device] = parsed;
        io.emit("device-state", { device, topic, payload });
        io.emit("device:update", {
          devices: device === "mode" ? {} : { [device]: parsed },
          ...(device === "mode" ? { mode: parsed } : {}),
          updatedAt: now
        });
      }
    } else if (suffix === "sensors/state") {
      try {
        const readings = JSON.parse(payload);
        const temp = Number(readings.temperature ?? readings.temp);
        const humidity = Number(readings.humidity ?? readings.hum);
        const light = Number(readings.light ?? readings.light_level);
        if (Number.isFinite(temp) && temp >= -40 && temp <= 85) sharedState.sensors.temperature = temp;
        if (Number.isFinite(humidity) && humidity >= 0 && humidity <= 100) sharedState.sensors.humidity = humidity;
        if (Number.isFinite(light)) sharedState.sensors.light = light;
        sharedState.sensorUpdatedAt = now;
        io.emit("sensor-update", { topic, payload: readings });
        io.emit("sensor:update", { sensors: sharedState.sensors, updatedAt: now });
      } catch {
        io.emit("mqtt-message", { topic, payload, warning: "Invalid sensors JSON" });
      }
    } else if (suffix === "ack") {
      let acknowledgement = payload;
      try { acknowledgement = JSON.parse(payload); } catch {}
      sharedState.lastAck = { data: acknowledgement, receivedAt: now };
      io.emit("command-ack", sharedState.lastAck);
    } else if (suffix === "status") {
      const online = parsedJson && typeof parsedJson.online === "boolean"
        ? parsedJson.online
        : ["ONLINE", "CONNECTED", "1"].includes(upper);
      sharedState.connection.esp32 = online ? "online" : "offline";
      io.emit("device-status", { status: sharedState.connection.esp32, payload: parsedJson ?? payload });
    } else {
      io.emit("mqtt-message", { topic, payload });
    }

    sharedState.updatedAt = now;
    io.emit("state:sync", JSON.parse(JSON.stringify(sharedState)));
  });

  client.on("offline", () => {
    sharedState.connection.mqtt = "offline";
    io.emit("mqtt-status", { status: "offline" });
    broadcast();
  });
  client.on("close", () => {
    sharedState.connection.mqtt = "offline";
    io.emit("mqtt-status", { status: "offline" });
  });
  client.on("reconnect", () => {
    sharedState.connection.mqtt = "reconnecting";
    io.emit("mqtt-status", { status: "reconnecting" });
  });
  client.on("error", err => console.error("[MQTT ERROR]", err.message));
  return client;
}

function publishMessage(topic, message) {
  if (!client || !client.connected) throw new Error("MQTT is not connected");
  return new Promise((resolve, reject) => {
    client.publish(topic, typeof message === "string" ? message : JSON.stringify(message), {
      qos: 1,
      retain: false,
      properties: { userProperties: { source: "backend-command" } }
    }, err => {
      if (err) reject(err);
      else {
        console.log(`[MQTT SENT] ${topic}: ${message}`);
        resolve();
      }
    });
  });
}

module.exports = { connectMQTT, publishMessage, getMqttStatus };
