#include <PubSubClient.h>
#include <WiFi.h>
#include <WebServer.h>
#include <Wire.h>
#include <ArduinoJson.h>
#include <DHT.h>
#include <ESP32Servo.h>
#include <Adafruit_GFX.h>
#include <Adafruit_SSD1306.h>
#include <Adafruit_MCP23X17.h>

// =====================================================
// 1. WIFI CONFIGURATION
// =====================================================

// =====================================================
// 1. WIFI CONFIGURATION
// =====================================================

const char* WIFI_NETWORKS[][2] = {
  {"Dang Quang", "12356789"},
  {"University_WiFi", "University_Password"},
  {"Phone_Hotspot", "Hotspot_Password"}
};

const int WIFI_COUNT =
  sizeof(WIFI_NETWORKS) / sizeof(WIFI_NETWORKS[0]);

const char* AP_SSID = "ESP32_SMARTHOME";
const char* AP_PASSWORD = "12345678";

const unsigned long WIFI_TIMEOUT = 15000;

WebServer server(80);
bool apMode = false;
// =====================================================
// MQTT CONFIGURATION
// =====================================================

const char* MQTT_BROKER = "192.168.100.2";
const int MQTT_PORT = 1883;
const char* MQTT_USERNAME = "";
const char* MQTT_PASSWORD = "";

const char* MQTT_CLIENT_ID = "esp32-01";

const char* MQTT_PREFIX = "home/esp32-01/";

const char* MQTT_TOPIC_LIGHT_SET =
  "home/esp32-01/light/set";

const char* MQTT_TOPIC_LIGHT_STATE =
  "home/esp32-01/light/state";

const char* MQTT_TOPIC_FAN_SET =
  "home/esp32-01/fan/set";

const char* MQTT_TOPIC_FAN_STATE =
  "home/esp32-01/fan/state";

const char* MQTT_TOPIC_DOOR_SET =
  "home/esp32-01/door/set";

const char* MQTT_TOPIC_DOOR_STATE =
  "home/esp32-01/door/state";

const char* MQTT_TOPIC_MODE_SET =
  "home/esp32-01/mode/set";

const char* MQTT_TOPIC_MODE_STATE =
  "home/esp32-01/mode/state";

const char* MQTT_TOPIC_BUZZER_SET =
  "home/esp32-01/buzzer/set";

const char* MQTT_TOPIC_SENSORS_STATE =
  "home/esp32-01/sensors/state";

const char* MQTT_TOPIC_ACK =
  "home/esp32-01/ack";

const char* MQTT_TOPIC_STATUS =
  "home/esp32-01/status";

WiFiClient mqttWifiClient;
PubSubClient mqttClient(mqttWifiClient);

unsigned long lastMQTTReconnect = 0;
unsigned long lastMQTTStatePublish = 0;
unsigned long lastMQTTSensorPublish = 0;

const unsigned long MQTT_RECONNECT_INTERVAL = 5000;
const unsigned long MQTT_STATE_INTERVAL = 2000;
const unsigned long MQTT_SENSOR_INTERVAL = 5000;

// Buzzer non-blocking control
bool mqttBuzzerActive = false;
unsigned long mqttBuzzerEndTime = 0;
// =====================================================
// 2. HARDWARE CONFIGURATION
// =====================================================

// Sensors
#define DHT_PIN       4
#define DHT_TYPE      DHT11
#define PIR_PIN       35
#define LIGHT_PIN     36
#define POT_PIN       34

// Servo
#define SERVO_PIN     18
#define DOOR_CLOSED_ANGLE 90
#define DOOR_OPEN_ANGLE    0

// Buzzer
#define BUZZER_PIN    27

// Relay
#define RELAY_LIGHT   25
#define RELAY_FAN     26

// Change these if relay logic is reversed
#define RELAY_ON      LOW
#define RELAY_OFF     HIGH

// TB6612FNG
#define MOTOR_PWM     19
#define MOTOR_IN1     16
#define MOTOR_IN2     17
#define MOTOR_STBY    23

// Change to true after checking motor direction
#define MOTOR_REVERSE_DIRECTION false

// Keep false while the curtain motor is physically disconnected.
// Set true only after the motor and curtain mechanism are installed and checked.
#define CURTAIN_MOTOR_ENABLED false

// Limit switches
#define LIMIT_OPEN_PIN  32
#define LIMIT_CLOSE_PIN 33

// MCP23017
#define MCP_ADDRESS 0x20

// OLED
#define OLED_ADDRESS 0x3C
#define SCREEN_WIDTH 128
#define SCREEN_HEIGHT 64

// =====================================================
// 3. AUTOMATIC MODE CONFIGURATION
// =====================================================

// Calibrate this threshold using actual sensor readings.
// Based on initial tests, lower values appeared darker.
#define LIGHT_DARK_THRESHOLD 2200

#define FAN_TEMP_ON  30.0
#define FAN_TEMP_OFF 28.0

#define MOTION_HOLD_TIME 60000UL

// Motor safety
#define MOTOR_MIN_PWM 90
#define MOTOR_MAX_PWM 220
#define MOTOR_TIMEOUT 15000UL

// =====================================================
// 4. OBJECTS
// =====================================================

DHT dht(DHT_PIN, DHT_TYPE);

Servo doorServo;

Adafruit_MCP23X17 mcp;
bool mcpReady = false;
bool displayReady = false;

Adafruit_SSD1306 display(
  SCREEN_WIDTH,
  SCREEN_HEIGHT,
  &Wire,
  -1
);

// =====================================================
// 5. SYSTEM STATE
// =====================================================

bool autoMode = false;

bool lightState = false;
bool fanState = false;
bool doorOpen = false;

bool curtainTargetOpen = false;

enum CurtainDirection {
  CURTAIN_STOPPED,
  CURTAIN_OPENING,
  CURTAIN_CLOSING
};

CurtainDirection curtainDirection = CURTAIN_STOPPED;

float temperature = NAN;
float humidity = NAN;

int lightRaw = 0;
int potRaw = 0;

bool motionDetected = false;

unsigned long lastMotionTime = 0;
unsigned long lastDHTRead = 0;
unsigned long lastOLEDUpdate = 0;
unsigned long lastAutoUpdate = 0;
unsigned long motorStartTime = 0;

bool motorFault = false;
// =====================================================
// MQTT JSON PUBLISH
// =====================================================

void mqttPublishJSON(
  const char* topic,
  DynamicJsonDocument &doc,
  bool retained = false
) {
  if (!mqttClient.connected()) {
    return;
  }

  String payload;

  serializeJson(doc, payload);

  mqttClient.publish(
    topic,
    payload.c_str(),
    retained
  );
}
// =====================================================
// MQTT ACK
// =====================================================

void mqttPublishACK(
  String requestId,
  String command,
  bool success,
  String message
) {
  DynamicJsonDocument doc(384);

  doc["request_id"] = requestId;
  doc["device"] = MQTT_CLIENT_ID;
  doc["command"] = command;
  doc["success"] = success;
  doc["message"] = message;

  mqttPublishJSON(
    MQTT_TOPIC_ACK,
    doc
  );
}
// =====================================================
// MQTT DEVICE STATES
// =====================================================

void mqttPublishDeviceStates() {

  if (!mqttClient.connected()) {
    return;
  }

  // LIGHT
  {
    DynamicJsonDocument doc(128);

    doc["state"] = lightState;

    mqttPublishJSON(
      MQTT_TOPIC_LIGHT_STATE,
      doc,
      true
    );
  }

  // FAN
  {
    DynamicJsonDocument doc(128);

    doc["state"] = fanState;

    mqttPublishJSON(
      MQTT_TOPIC_FAN_STATE,
      doc,
      true
    );
  }

  // DOOR
  {
    DynamicJsonDocument doc(192);

    doc["door_open"] = doorOpen;

    doc["commanded_action"] =
      doorOpen ? "open" : "close";

    mqttPublishJSON(
      MQTT_TOPIC_DOOR_STATE,
      doc,
      true
    );
  }

  // MODE
  {
    DynamicJsonDocument doc(128);

    doc["mode"] =
      autoMode ? "AUTO" : "MANUAL";

    mqttPublishJSON(
      MQTT_TOPIC_MODE_STATE,
      doc,
      true
    );
  }
}
// =====================================================
// MQTT SENSOR PUBLISH
// =====================================================

void mqttPublishSensors() {

  if (!mqttClient.connected()) {
    return;
  }

  DynamicJsonDocument doc(384);

  if (isnan(temperature)) {
    doc["temperature"] = nullptr;
  } else {
    doc["temperature"] = temperature;
  }

  if (isnan(humidity)) {
    doc["humidity"] = nullptr;
  } else {
    doc["humidity"] = humidity;
  }

  doc["light_raw"] = lightRaw;
  doc["motion"] = motionDetected;
  doc["pot_raw"] = potRaw;

  doc["limit_open"] = limitOpen();
  doc["limit_close"] = limitClose();

  mqttPublishJSON(
    MQTT_TOPIC_SENSORS_STATE,
    doc,
    true
  );
}
// =====================================================
// MQTT CONNECTION STATUS
// =====================================================

void mqttPublishStatus(bool online) {

  DynamicJsonDocument doc(128);

  doc["online"] = online;
  doc["device"] = MQTT_CLIENT_ID;

  mqttPublishJSON(
    MQTT_TOPIC_STATUS,
    doc,
    true
  );
}
// =====================================================
// MQTT CALLBACK
// =====================================================

void mqttCallback(
  char* topic,
  byte* payload,
  unsigned int length
) {

  Serial.println();
  Serial.println("========================");
  Serial.println("[MQTT] MESSAGE RECEIVED");

  String topicName = String(topic);

  String message;

  for (unsigned int i = 0; i < length; i++) {
    message += (char)payload[i];
  }

  Serial.print("[MQTT] TOPIC: ");
  Serial.println(topicName);

  Serial.print("[MQTT] PAYLOAD: ");
  Serial.println(message);

  DynamicJsonDocument doc(384);

  DeserializationError error =
    deserializeJson(doc, message);

  if (error) {
    Serial.println("[MQTT] INVALID JSON");
    return;
  }

  String requestId = "";

  if (doc["request_id"].is<const char*>()) {
    requestId = doc["request_id"].as<String>();
  }

  bool success = false;
  String command = "";
  String resultMessage = "";


  // ===================================================
  // LIGHT
  // ===================================================

  if (topicName == MQTT_TOPIC_LIGHT_SET) {

    command = "light";

    if (doc["state"].is<bool>()) {

      bool requestedState = doc["state"];

      setLight(requestedState);

      success = true;
      resultMessage = "Light command processed";

    } else {

      resultMessage = "Invalid light state";

    }
  }


  // ===================================================
  // FAN
  // ===================================================

  else if (topicName == MQTT_TOPIC_FAN_SET) {

    command = "fan";

    if (doc["state"].is<bool>()) {

      bool requestedState = doc["state"];

      setFan(requestedState);

      success = true;
      resultMessage = "Fan command processed";

    } else {

      resultMessage = "Invalid fan state";

    }
  }


  // ===================================================
  // DOOR
  // ===================================================

  else if (topicName == MQTT_TOPIC_DOOR_SET) {

    command = "door";

    if (doc["action"].is<const char*>()) {

      String action =
        doc["action"].as<String>();

      action.toLowerCase();

      if (doorServo.attached()) {

        if (action == "open") {

          setDoor(true);

          success = true;
          resultMessage = "Door open command processed";

        } else if (action == "close") {

          setDoor(false);

          success = true;
          resultMessage = "Door close command processed";

        } else {

          resultMessage = "Invalid door action";

        }

      } else {

        resultMessage = "Servo not attached";

      }

    } else {

      resultMessage = "Missing door action";

    }
  }


  // ===================================================
  // MODE
  // ===================================================

  else if (topicName == MQTT_TOPIC_MODE_SET) {

    command = "mode";

    if (doc["mode"].is<const char*>()) {

      String mode =
        doc["mode"].as<String>();

      mode.toUpperCase();

      if (mode == "AUTO") {

        autoMode = true;

        success = true;
        resultMessage = "AUTO mode enabled";

      } else if (mode == "MANUAL") {

        autoMode = false;

        success = true;
        resultMessage = "MANUAL mode enabled";

      } else {

        resultMessage = "Invalid mode";

      }

    } else {

      resultMessage = "Missing mode";

    }
  }


  // ===================================================
  // BUZZER
  // ===================================================

  else if (topicName == MQTT_TOPIC_BUZZER_SET) {

    command = "buzzer";

    if (
      doc["action"].is<const char*>() &&
      doc["action"].as<String>() == "beep"
    ) {

      int duration =
        doc["duration"] | 500;

      int frequency =
        doc["frequency"] | 1000;

      duration = constrain(duration, 50, 2000);
      frequency = constrain(frequency, 100, 5000);

      ledcWriteTone(BUZZER_PIN, frequency);

      mqttBuzzerActive = true;

      mqttBuzzerEndTime =
        millis() + duration;

      success = true;
      resultMessage = "Buzzer activated";

    } else {

      resultMessage = "Invalid buzzer action";

    }
  }


  // ===================================================
  // ACK
  // ===================================================

  if (command.length() > 0) {

    mqttPublishACK(
      requestId,
      command,
      success,
      resultMessage
    );

    Serial.print("[MQTT] COMMAND: ");
    Serial.println(command);

    Serial.print("[MQTT] RESULT: ");
    Serial.println(success ? "SUCCESS" : "FAILED");
  }

  Serial.println("========================");
}
// =====================================================
// MQTT CONNECT
// =====================================================

void setupMQTT() {

  mqttClient.setServer(
    MQTT_BROKER,
    MQTT_PORT
  );

  mqttClient.setCallback(
    mqttCallback
  );

  mqttClient.setBufferSize(512);

  Serial.println("[MQTT] CONFIGURED");
}
// =====================================================
// MQTT RECONNECT
// =====================================================

void mqttReconnect() {

  // MQTT chỉ hoạt động trong Wi-Fi STA.
  if (apMode || WiFi.status() != WL_CONNECTED) {
    return;
  }

  if (mqttClient.connected()) {
    return;
  }

  if (
    millis() - lastMQTTReconnect
    < MQTT_RECONNECT_INTERVAL
  ) {
    return;
  }

  lastMQTTReconnect = millis();

  Serial.println("[MQTT] CONNECTING...");

  const char* willMessage =
    "{\"online\":false,\"device\":\"esp32-01\"}";

  bool connected = mqttClient.connect(
    MQTT_CLIENT_ID,
    MQTT_USERNAME,
    MQTT_PASSWORD,
    MQTT_TOPIC_STATUS,
    0,
    true,
    willMessage
  );

  if (connected) {

    Serial.println("[MQTT] CONNECTED");

    mqttClient.subscribe(MQTT_TOPIC_LIGHT_SET);
    mqttClient.subscribe(MQTT_TOPIC_FAN_SET);
    mqttClient.subscribe(MQTT_TOPIC_DOOR_SET);
    mqttClient.subscribe(MQTT_TOPIC_MODE_SET);
    mqttClient.subscribe(MQTT_TOPIC_BUZZER_SET);

    mqttPublishStatus(true);

    mqttPublishDeviceStates();

    mqttPublishSensors();

    Serial.println("[MQTT] SUBSCRIBED ALL COMMAND TOPICS");

  } else {

    Serial.print("[MQTT] CONNECTION FAILED: ");
    Serial.println(mqttClient.state());

  }
}
// =====================================================
// MQTT UPDATE
// =====================================================

void updateMQTT() {

  if (apMode || WiFi.status() != WL_CONNECTED) {
    return;
  }

  mqttReconnect();

  if (!mqttClient.connected()) {
    return;
  }

  mqttClient.loop();

  // Publish device states every 2 seconds
  if (
    millis() - lastMQTTStatePublish
    >= MQTT_STATE_INTERVAL
  ) {

    lastMQTTStatePublish = millis();

    mqttPublishDeviceStates();
  }

  // Publish sensors every 5 seconds
  if (
    millis() - lastMQTTSensorPublish
    >= MQTT_SENSOR_INTERVAL
  ) {

    lastMQTTSensorPublish = millis();

    mqttPublishSensors();
  }
}
// =====================================================
// MQTT BUZZER UPDATE
// =====================================================

void updateMQTTBuzzer() {

  if (
    mqttBuzzerActive &&
    (long)(millis() - mqttBuzzerEndTime) >= 0
  ) {

    ledcWriteTone(BUZZER_PIN, 0);

    mqttBuzzerActive = false;

  }
}

// =====================================================
// 6. BUTTON DEBOUNCE
// =====================================================

struct Button {
  bool stableState = HIGH;
  bool lastReading = HIGH;
  unsigned long lastChange = 0;
};

Button buttons[5];

const unsigned long DEBOUNCE_TIME = 40;

// =====================================================
// 7. BASIC DEVICE FUNCTIONS
// =====================================================

bool limitOpen() {
  return digitalRead(LIMIT_OPEN_PIN) == LOW;
}

bool limitClose() {
  return digitalRead(LIMIT_CLOSE_PIN) == LOW;
}

void setLight(bool state) {
  lightState = state;
  digitalWrite(
    RELAY_LIGHT,
    state ? RELAY_ON : RELAY_OFF
  );
}

void setFan(bool state) {
  fanState = state;
  digitalWrite(
    RELAY_FAN,
    state ? RELAY_ON : RELAY_OFF
  );
}

void setDoor(bool open) {

  Serial.println("[SERVO] SET DOOR CALLED");

  if (!doorServo.attached()) {
    Serial.println("[SERVO] ERROR - NOT ATTACHED");
    return;
  }

  doorOpen = open;

  int angle = open
    ? DOOR_OPEN_ANGLE
    : DOOR_CLOSED_ANGLE;

  doorServo.write(angle);

  Serial.print("[SERVO] COMMAND ANGLE: ");
  Serial.println(angle);

}

// =====================================================
// 8. BUZZER
// =====================================================

void buzzerBeep(int frequency, int duration) {
  ledcWriteTone(BUZZER_PIN, frequency);
  // This simple function is only for short test beeps.
  delay(duration);
  ledcWriteTone(BUZZER_PIN, 0);
}

// =====================================================
// 9. CURTAIN MOTOR CONTROL
// =====================================================

int getMotorPWM() {
  potRaw = analogRead(POT_PIN);

  return map(
    constrain(potRaw, 0, 4095),
    0, 4095,
    MOTOR_MIN_PWM,
    MOTOR_MAX_PWM
  );
}

void stopCurtain() {
  ledcWrite(MOTOR_PWM, 0);

  digitalWrite(MOTOR_IN1, LOW);
  digitalWrite(MOTOR_IN2, LOW);
  digitalWrite(MOTOR_STBY, LOW);

  curtainDirection = CURTAIN_STOPPED;
}

bool startCurtain(bool open) {

  // Hardware interlock: motor remains disabled while it is disconnected.
  if (!CURTAIN_MOTOR_ENABLED) {
    stopCurtain();
    return false;
  }

  if (motorFault) {
    return false;
  }

  if (limitOpen() && limitClose()) {
    stopCurtain();
    motorFault = true;
    return false;
  }

  if (open && limitOpen()) {
    stopCurtain();
    return false;
  }

  if (!open && limitClose()) {
    stopCurtain();
    return false;
  }

  bool directionA = open;

  if (MOTOR_REVERSE_DIRECTION) {
    directionA = !directionA;
  }

  digitalWrite(MOTOR_STBY, HIGH);

  digitalWrite(
    MOTOR_IN1,
    directionA ? HIGH : LOW
  );

  digitalWrite(
    MOTOR_IN2,
    directionA ? LOW : HIGH
  );

  ledcWrite(MOTOR_PWM, getMotorPWM());

  curtainDirection = open
    ? CURTAIN_OPENING
    : CURTAIN_CLOSING;

  curtainTargetOpen = open;

  motorStartTime = millis();

  return true;
}

void updateCurtain() {

  if (curtainDirection == CURTAIN_STOPPED) {
    return;
  }

  if (limitOpen() && limitClose()) {
    stopCurtain();
    motorFault = true;
    return;
  }

  if (
    curtainDirection == CURTAIN_OPENING &&
    limitOpen()
  ) {
    stopCurtain();
    curtainTargetOpen = true;
    return;
  }

  if (
    curtainDirection == CURTAIN_CLOSING &&
    limitClose()
  ) {
    stopCurtain();
    curtainTargetOpen = false;
    return;
  }

  if (millis() - motorStartTime > MOTOR_TIMEOUT) {
    stopCurtain();
    motorFault = true;
    return;
  }

  // Continuously read potentiometer for speed control
  ledcWrite(MOTOR_PWM, getMotorPWM());
}

// =====================================================
// 10. SENSOR READING
// =====================================================

void readSensors() {

  if (millis() - lastDHTRead >= 2500) {
    lastDHTRead = millis();

    float t = dht.readTemperature();
    float h = dht.readHumidity();

    if (!isnan(t)) temperature = t;
    if (!isnan(h)) humidity = h;
  }

  lightRaw = analogRead(LIGHT_PIN);

  motionDetected = digitalRead(PIR_PIN) == HIGH;

  if (motionDetected) {
    lastMotionTime = millis();
  }

  potRaw = analogRead(POT_PIN);
}

// =====================================================
// 11. AUTOMATIC MODE
// =====================================================

void updateAutomaticMode() {

  if (!autoMode) {
    return;
  }

  if (millis() - lastAutoUpdate < 1000) {
    return;
  }

  lastAutoUpdate = millis();

  // Automatic lighting
  bool darkEnvironment =
    lightRaw < LIGHT_DARK_THRESHOLD;

  bool recentMotion =
    millis() - lastMotionTime < MOTION_HOLD_TIME;

  if (darkEnvironment && recentMotion) {
    setLight(true);
  } else if (!recentMotion) {
    setLight(false);
  }

  // Automatic fan with temperature hysteresis
  if (!isnan(temperature)) {

    if (temperature >= FAN_TEMP_ON) {
      setFan(true);
    }

    if (temperature <= FAN_TEMP_OFF) {
      setFan(false);
    }
  }

  // Curtain and door are NOT automatic.
}

// =====================================================
// 12. MCP23017 BUTTONS
// =====================================================

bool buttonPressed(int index) {

  bool reading = mcp.digitalRead(index);

  if (reading != buttons[index].lastReading) {
    buttons[index].lastChange = millis();
    buttons[index].lastReading = reading;
  }

  if (
    millis() - buttons[index].lastChange
    >= DEBOUNCE_TIME
  ) {

    if (reading != buttons[index].stableState) {

      buttons[index].stableState = reading;

      if (reading == LOW) {
        return true;
      }
    }
  }

  return false;
}

void updateButtons() {

  // Never access MCP23017 registers unless initialization succeeded.
  if (!mcpReady) {
    return;
  }

  // GPA0: Light
  if (buttonPressed(0)) {
    setLight(!lightState);
  }

  // GPA1: Fan
  if (buttonPressed(1)) {
    setFan(!fanState);
  }

  // GPA2: Curtain. Motor commands are locked while motor is disconnected.
  if (buttonPressed(2)) {
    if (CURTAIN_MOTOR_ENABLED) {
      if (curtainDirection != CURTAIN_STOPPED) {
        stopCurtain();
      } else {
        startCurtain(!curtainTargetOpen);
      }
    } else {
      stopCurtain();
      Serial.println("CURTAIN MOTOR DISABLED - BUTTON COMMAND IGNORED");
    }
  }

  // GPA3: Door
  if (buttonPressed(3)) {
    setDoor(!doorOpen);
  }

  // GPA4: AUTO / MANUAL
  if (buttonPressed(4)) {
    autoMode = !autoMode;
  }
}

// =====================================================
// 13. OLED DISPLAY
// =====================================================

void updateOLED() {

  if (!displayReady) {
    return;
  }

  if (millis() - lastOLEDUpdate < 1000) {
    return;
  }

  lastOLEDUpdate = millis();

  display.clearDisplay();
  display.setTextSize(1);
  display.setTextColor(SSD1306_WHITE);

  display.setCursor(0, 0);
  display.println("SMART HOME ESP32");

  display.print("Mode: ");
  display.println(autoMode ? "AUTO" : "MANUAL");

  display.print("Temp: ");
  if (isnan(temperature)) {
    display.println("--");
  } else {
    display.print(temperature);
    display.println(" C");
  }

  display.print("Humidity: ");
  if (isnan(humidity)) {
    display.println("--");
  } else {
    display.print(humidity);
    display.println("%");
  }

  display.print("Light: ");
  display.println(lightRaw);

  display.print("Light: ");
  display.println(lightState ? "ON" : "OFF");

  display.print("Fan: ");
  display.println(fanState ? "ON" : "OFF");

  display.display();
}

// =====================================================
// 14. JSON RESPONSE HELPERS
// =====================================================

void sendJSON(
  int code,
  DynamicJsonDocument &doc
) {
  String response;

  serializeJson(doc, response);

  server.send(
    code,
    "application/json",
    response
  );
}

bool readJSON(DynamicJsonDocument &doc) {

  if (!server.hasArg("plain")) {
    return false;
  }

  DeserializationError error =
    deserializeJson(doc, server.arg("plain"));

  return !error;
}

void sendError(String message) {

  DynamicJsonDocument doc(256);

  doc["success"] = false;
  doc["error"] = message;

  sendJSON(400, doc);
}

// =====================================================
// 15. API: HEALTH
// =====================================================

void apiHealth() {

  DynamicJsonDocument doc(256);

  doc["success"] = true;
  doc["device"] = "ESP32_SMARTHOME";
  doc["wifi_mode"] = apMode ? "AP" : "STA";

  sendJSON(200, doc);
}

// =====================================================
// 16. API: SENSORS
// =====================================================

void apiSensors() {

  DynamicJsonDocument doc(512);

  doc["temperature"] = temperature;
  doc["humidity"] = humidity;
  doc["light_raw"] = lightRaw;
  doc["pot_raw"] = potRaw;
  doc["motion"] = motionDetected;

  doc["limit_open"] = limitOpen();
  doc["limit_close"] = limitClose();

  sendJSON(200, doc);
}

// =====================================================
// 17. API: STATUS
// =====================================================

void apiStatus() {

  DynamicJsonDocument doc(768);

  doc["success"] = true;

  doc["mode"] = autoMode ? "AUTO" : "MANUAL";

  doc["light"] = lightState;
  doc["fan"] = fanState;

  doc["door_open"] = doorOpen;

  doc["curtain_direction"] =
    curtainDirection == CURTAIN_OPENING ? "OPEN" :
    curtainDirection == CURTAIN_CLOSING ? "CLOSE" :
    "STOP";

  doc["curtain_fault"] = motorFault;
  doc["curtain_motor_enabled"] = CURTAIN_MOTOR_ENABLED;
  doc["mcp_ready"] = mcpReady;

  doc["temperature"] = temperature;
  doc["humidity"] = humidity;
  doc["light_raw"] = lightRaw;
  doc["motion"] = motionDetected;

  doc["limit_open"] = limitOpen();
  doc["limit_close"] = limitClose();

  sendJSON(200, doc);
}

// =====================================================
// 18. API: LIGHT
// =====================================================

void apiLight() {

  DynamicJsonDocument doc(256);

  if (!readJSON(doc)) {
    sendError("Invalid JSON");
    return;
  }

  if (!doc["state"].is<bool>()) {
    sendError("state must be boolean");
    return;
  }

  setLight(doc["state"]);

  DynamicJsonDocument response(256);

  response["success"] = true;
  response["device"] = "light";
  response["state"] = lightState;

  sendJSON(200, response);
}

// =====================================================
// 19. API: FAN
// =====================================================

void apiFan() {

  DynamicJsonDocument doc(256);

  if (!readJSON(doc)) {
    sendError("Invalid JSON");
    return;
  }

  if (!doc["state"].is<bool>()) {
    sendError("state must be boolean");
    return;
  }

  setFan(doc["state"]);

  DynamicJsonDocument response(256);

  response["success"] = true;
  response["device"] = "fan";
  response["state"] = fanState;

  sendJSON(200, response);
}

// =====================================================
// 20. API: DOOR
// =====================================================

void apiDoor() {

  Serial.println("[API DOOR] REQUEST RECEIVED");

  DynamicJsonDocument doc(256);

  if (!readJSON(doc)) {
    Serial.println("[API DOOR] INVALID JSON");
    sendError("Invalid JSON");
    return;
  }

  if (!doc["state"].is<bool>()) {
    Serial.println("[API DOOR] INVALID STATE");
    sendError("state must be boolean");
    return;
  }

  bool requestedState = doc["state"];

  Serial.print("[API DOOR] REQUESTED STATE: ");
  Serial.println(requestedState ? "OPEN" : "CLOSED");

  Serial.print("[API DOOR] SERVO ATTACHED: ");
  Serial.println(doorServo.attached() ? "YES" : "NO");

  setDoor(requestedState);

  Serial.print("[API DOOR] DOOR STATE: ");
  Serial.println(doorOpen ? "OPEN" : "CLOSED");

  DynamicJsonDocument response(256);

  response["success"] = true;
  response["device"] = "door";
  response["open"] = doorOpen;

  sendJSON(200, response);
}

// =====================================================
// 21. API: CURTAIN
// =====================================================

void apiCurtain() {

  DynamicJsonDocument doc(256);

  if (!readJSON(doc)) {
    sendError("Invalid JSON");
    return;
  }

  const char* action = doc["action"];

  if (action == nullptr) {
    sendError("Missing action");
    return;
  }

  String command = action;
  command.toUpperCase();

  // STOP is always accepted, including when the motor is disconnected.
  if (command == "STOP") {
    stopCurtain();
    DynamicJsonDocument response(256);
    response["success"] = true;
    response["action"] = "STOP";
    response["curtain_direction"] = "STOP";
    response["motor_enabled"] = CURTAIN_MOTOR_ENABLED;
    sendJSON(200, response);
    return;
  }

  // Do not energize a motor that is physically disconnected.
  if (!CURTAIN_MOTOR_ENABLED) {
    DynamicJsonDocument response(256);
    response["success"] = false;
    response["error"] = "Curtain motor is disabled in firmware";
    response["motor_enabled"] = false;
    sendJSON(423, response);
    return;
  }

  bool success = false;
  if (command == "OPEN") {
    success = startCurtain(true);
  } else if (command == "CLOSE") {
    success = startCurtain(false);
  } else {
    sendError("Action must be OPEN, CLOSE or STOP");
    return;
  }

  DynamicJsonDocument response(256);
  response["success"] = success;
  response["motor_fault"] = motorFault;
  response["motor_enabled"] = CURTAIN_MOTOR_ENABLED;
  sendJSON(success ? 200 : 409, response);
}

// =====================================================
// 22. API: MODE
// =====================================================

void apiMode() {

  DynamicJsonDocument doc(256);

  if (!readJSON(doc)) {
    sendError("Invalid JSON");
    return;
  }

  const char* mode = doc["mode"];

  if (mode == nullptr) {
    sendError("Missing mode");
    return;
  }
  String value = mode;
  value.toUpperCase();
  if (value == "AUTO") {
    autoMode = true;
  }
  else if (value == "MANUAL") {
    autoMode = false;
  }
  else {
    sendError("Mode must be AUTO or MANUAL");
    return;
  }
  DynamicJsonDocument response(256);
  response["success"] = true;
  response["mode"] = autoMode ? "AUTO" : "MANUAL";
  sendJSON(200, response);
}
void apiBuzzer() {
  DynamicJsonDocument doc(256);
  if (!readJSON(doc)) {
    sendError("Invalid JSON");
    return;
  }
  bool beep = doc["beep"] | false;
  if (beep) {
    ledcWriteTone(BUZZER_PIN, 1500);
  } else {
    ledcWriteTone(BUZZER_PIN, 0);
  }
  DynamicJsonDocument response(128);
  response["success"] = true;
  response["beep"] = beep;
  sendJSON(200, response);
}
void setupAPI() {
  server.on("/health", HTTP_GET, apiHealth);
  server.on("/status", HTTP_GET, apiStatus);
  server.on("/sensors", HTTP_GET, apiSensors);
  server.on("/light", HTTP_POST, apiLight);
  server.on("/fan", HTTP_POST, apiFan);
  server.on("/door", HTTP_POST, apiDoor);
  server.on("/curtain", HTTP_POST, apiCurtain);
  server.on("/mode", HTTP_POST, apiMode);
  server.on("/buzzer", HTTP_POST, apiBuzzer);
  server.onNotFound([]() {
    server.send(404, "application/json",
      "{\"success\":false,\"error\":\"Not found\"}");
  });
  server.begin();
  Serial.println("HTTP SERVER READY");
  Serial.println("API ROUTES: /health /status /sensors /light /fan /door /curtain /mode /buzzer");
}

void setupWiFi() {

  WiFi.mode(WIFI_STA);
  WiFi.setAutoReconnect(true);

  apMode = false;

  for (int i = 0; i < WIFI_COUNT; i++) {

    Serial.println();
    Serial.print("[WiFi] Trying network: ");
    Serial.println(WIFI_NETWORKS[i][0]);

    WiFi.begin(
      WIFI_NETWORKS[i][0],
      WIFI_NETWORKS[i][1]
    );

    unsigned long start = millis();

    while (
      WiFi.status() != WL_CONNECTED &&
      millis() - start < WIFI_TIMEOUT
    ) {
      delay(250);
      Serial.print(".");
    }

    if (WiFi.status() == WL_CONNECTED) {

      Serial.println();
      Serial.println("[WiFi] CONNECTED");

      Serial.print("[WiFi] Network: ");
      Serial.println(WiFi.SSID());

      Serial.print("[WiFi] ESP32 IP: ");
      Serial.println(WiFi.localIP());

      return;

    }

    Serial.println();
    Serial.println("[WiFi] Connection failed");

    WiFi.disconnect();
    delay(500);
  }

  // No saved network connected: start fallback hotspot

  Serial.println();
  Serial.println("[WiFi] ALL NETWORKS FAILED");
  Serial.println("[WiFi] Starting fallback hotspot");

  WiFi.mode(WIFI_AP);

  bool result = WiFi.softAP(
    AP_SSID,
    AP_PASSWORD
  );

  apMode = true;

  if (result) {

    Serial.println("[WiFi] AP READY");

    Serial.print("[WiFi] AP IP: ");
    Serial.println(WiFi.softAPIP());

  } else {

    Serial.println("[WiFi] AP START FAILED");

  }
}

void setupHardware() {

  // =====================================================
  // 1. RELAY: LIGHT AND FAN
  // =====================================================

  pinMode(RELAY_LIGHT, OUTPUT);
  pinMode(RELAY_FAN, OUTPUT);

  digitalWrite(RELAY_LIGHT, RELAY_OFF);
  digitalWrite(RELAY_FAN, RELAY_OFF);

  lightState = false;
  fanState = false;


  // =====================================================
  // 2. LIMIT SWITCHES AND PIR SENSOR
  // =====================================================

  pinMode(LIMIT_OPEN_PIN, INPUT_PULLUP);
  pinMode(LIMIT_CLOSE_PIN, INPUT_PULLUP);

  pinMode(PIR_PIN, INPUT);


  // =====================================================
  // 3. SERVO SG90 - DOOR
  // Initialize Servo BEFORE other LEDC peripherals
  // =====================================================

  doorServo.setPeriodHertz(50);

  int servoChannel = doorServo.attach(
    SERVO_PIN,
    500,
    2400
  );

  Serial.print("SERVO ATTACH CHANNEL: ");
  Serial.println(servoChannel);

  Serial.print("SERVO ATTACHED: ");
  Serial.println(
    doorServo.attached() ? "YES" : "NO"
  );

  if (doorServo.attached()) {

    setDoor(false);

    Serial.println("SERVO INITIALIZED - DOOR CLOSED");

  } else {

    Serial.println("SERVO INITIALIZATION FAILED");

  }


  // =====================================================
  // 4. TB6612 MOTOR DRIVER
  // Curtain motor remains disabled
  // =====================================================

  pinMode(MOTOR_IN1, OUTPUT);
  pinMode(MOTOR_IN2, OUTPUT);
  pinMode(MOTOR_STBY, OUTPUT);

  digitalWrite(MOTOR_IN1, LOW);
  digitalWrite(MOTOR_IN2, LOW);
  digitalWrite(MOTOR_STBY, LOW);

  ledcAttach(MOTOR_PWM, 20000, 8);
  ledcWrite(MOTOR_PWM, 0);

  curtainDirection = CURTAIN_STOPPED;


  // =====================================================
  // 5. BUZZER
  // =====================================================

  ledcAttach(BUZZER_PIN, 2000, 8);
  ledcWriteTone(BUZZER_PIN, 0);


  // =====================================================
  // 6. I2C BUS
  // =====================================================

  Wire.begin(21, 22);
  Wire.setClock(100000);


  // =====================================================
  // 7. MCP23017
  // =====================================================

  mcpReady = mcp.begin_I2C(MCP_ADDRESS);

  if (!mcpReady) {

    Serial.println("MCP23017 ERROR - BUTTONS DISABLED");

  } else {

    Serial.println("MCP23017 READY at 0x20");

    for (int i = 0; i < 5; i++) {

      mcp.pinMode(i, INPUT_PULLUP);

      buttons[i].stableState = HIGH;
      buttons[i].lastReading = HIGH;
      buttons[i].lastChange = millis();

    }

  }


  // =====================================================
  // 8. OLED DISPLAY
  // =====================================================

  displayReady = display.begin(
    SSD1306_SWITCHCAPVCC,
    OLED_ADDRESS
  );

  if (!displayReady) {

    Serial.println("OLED ERROR - DISPLAY DISABLED");

  } else {

    Serial.println("OLED READY at 0x3C");

    display.clearDisplay();
    display.display();

  }


  // =====================================================
  // 9. DHT11 AND ANALOG INPUT
  // =====================================================

  dht.begin();

  analogReadResolution(12);


  // =====================================================
  // 10. CURTAIN MOTOR STATUS
  // =====================================================

  Serial.print("CURTAIN MOTOR ENABLED: ");

  Serial.println(
    CURTAIN_MOTOR_ENABLED
      ? "YES"
      : "NO - MOTOR COMMANDS LOCKED"
  );

}

void setup() {

  Serial.begin(115200);

  setupHardware();

  setupWiFi();

  setupAPI();

  setupMQTT();

  Serial.println("========================");
  Serial.println("SMART HOME FIRMWARE READY");
  Serial.println("========================");
}
void loop() {

  // HTTP API
  server.handleClient();

  // Sensors
  readSensors();

  // Physical buttons
  updateButtons();

  // Curtain safety
  updateCurtain();

  // Automatic mode
  updateAutomaticMode();

  // OLED
  updateOLED();

  // MQTT
  updateMQTT();

  // Non-blocking buzzer
  updateMQTTBuzzer();
}