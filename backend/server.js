
require("dotenv").config();

const express = require("express");
const cors = require("cors");
const http = require("http");
const { Server } = require("socket.io");

const {
    connectMQTT,
    publishMessage
} = require("./mqtt");

const app = express();
const server = http.createServer(app);

const io = new Server(server, {
    cors: {
        origin: "*",
        methods: ["GET", "POST"]
    }
});

app.use(cors());
app.use(express.json());

// Connect MQTT and forward messages through Socket.IO
connectMQTT(io);

// Socket.IO connection status
io.on("connection", (socket) => {
    console.log(`[SOCKET] Frontend connected: ${socket.id}`);

    socket.on("disconnect", () => {
        console.log(`[SOCKET] Frontend disconnected: ${socket.id}`);
    });
});

// Check whether backend is running
app.get("/api/health", (req, res) => {
    res.json({
        status: "online",
        service: "Smart Home Backend"
    });
});

// Publish MQTT messages through the backend
app.post("/api/mqtt/publish", async (req, res) => {
    try {
        const { topic, message } = req.body;

        if (
            typeof topic !== "string" ||
            !topic.startsWith("home/") ||
            typeof message !== "string" ||
            !message.length
        ) {
            return res.status(400).json({
                success: false,
                error: "Invalid topic or message"
            });
        }

        await publishMessage(topic, message);

        res.json({
            success: true,
            topic,
            message
        });

    } catch (error) {
        res.status(500).json({
            success: false,
            error: error.message
        });
    }
});

// Start server
const PORT = process.env.PORT || 3000;

server.listen(PORT, () => {
    console.log(`Smart Home backend running on port ${PORT}`);
});
