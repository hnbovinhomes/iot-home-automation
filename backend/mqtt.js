
const mqtt = require("mqtt");

let client;
let io;

function connectMQTT(socketServer) {
    io = socketServer;

    client = mqtt.connect(process.env.MQTT_URL, {
        username: process.env.MQTT_USERNAME || undefined,
        password: process.env.MQTT_PASSWORD || undefined,
        clientId: "smarthome_backend",
        clean: true,
        reconnectPeriod: 5000
    });

    client.on("connect", () => {
        console.log("Connected to HiveMQ!");

        io.emit("mqtt-status", {
            status: "online"
        });

        client.subscribe("home/#", (err) => {
            if (err) {
                console.error("Subscription error:", err.message);
            } else {
                console.log("Subscribed to home/#");
            }
        });
    });

    client.on("message", (topic, message) => {
        const payload = message.toString();

        console.log(`[RECEIVED] ${topic}: ${payload}`);

        const data = {
            topic,
            payload
        };

        // Forward every MQTT message
        io.emit("mqtt-message", data);

        // Device states
        const deviceTopics = {
            "home/light/state": "light_main",
            "home/light/brightness/state": "light_brightness",
            "home/desk_light/state": "light_desk",
            "home/fan/state": "fan",
            "home/curtain/state": "curtain",
            "home/door/state": "door"
        };

        if (deviceTopics[topic]) {
            io.emit("device-state", {
                device: deviceTopics[topic],
                topic,
                payload
            });
        }

        // Sensor readings
        if (topic.startsWith("home/sensor/")) {
            io.emit("sensor-update", data);
        }

        // Alerts
        if (topic.startsWith("home/alert/")) {
            io.emit("alert-update", data);
        }

        // ESP32 online/offline status
        if (topic === "home/status") {
            io.emit("device-status", {
                status: payload.toLowerCase()
            });
        }
    });

    client.on("offline", () => {
        console.log("MQTT client offline");

        io.emit("mqtt-status", {
            status: "offline"
        });
    });

    client.on("close", () => {
        io.emit("mqtt-status", {
            status: "offline"
        });
    });

    client.on("reconnect", () => {
        console.log("Reconnecting to HiveMQ...");

        io.emit("mqtt-status", {
            status: "reconnecting"
        });
    });

    client.on("error", (err) => {
        console.error("MQTT error:", err.message);
    });

    return client;
}

function publishMessage(topic, message) {
    if (!client || !client.connected) {
        throw new Error("MQTT is not connected");
    }

    return new Promise((resolve, reject) => {
        client.publish(topic, String(message), { qos: 0 }, (err) => {
            if (err) {
                reject(err);
            } else {
                console.log(`[SENT] ${topic}: ${message}`);
                resolve();
            }
        });
    });
}

module.exports = {
    connectMQTT,
    publishMessage
};
