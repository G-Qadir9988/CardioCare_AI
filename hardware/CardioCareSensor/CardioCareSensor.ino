#include <Wire.h>
#include "MAX30105.h"
#include "spo2_algorithm.h"
#include <WiFi.h>
#include <HTTPClient.h>
#include <WiFiClient.h>

// Demo setup: keep ESP32 and the computer running FastAPI on the same Wi-Fi.
// Fill these values locally; do not share Wi-Fi passwords or device keys.
const char* WIFI_SSID = "YOUR_WIFI_NAME";
const char* WIFI_PASSWORD = "YOUR_WIFI_PASSWORD";
const char* API_URL = "http://YOUR_PC_IPV4:8000/health-data/device";
const char* PAIRING_CONFIRM_URL = "http://YOUR_PC_IPV4:8000/health-data/device/pairing/confirm";
const char* DEVICE_KEY = "REPLACE_WITH_BACKEND_DEMO_KEY";
const char* DEVICE_ID = "CCAI_MAX30102_ESP32_01";
const byte BOOT_BUTTON_PIN = 0;  // ESP32 DevKit BOOT button (GPIO0)
const unsigned long UPLOAD_INTERVAL_MS = 30000;  // one Firestore write / 30 sec
unsigned long lastUploadMs = 0;
bool hasUploadedReading = false;
volatile bool bootButtonPressed = false;

#ifdef BUFFER_SIZE
#undef BUFFER_SIZE
#endif

MAX30105 sensor;

const byte SDA_PIN = 21;
const byte SCL_PIN = 22;
const int SAMPLE_BUFFER_SIZE = 100;
const byte MEDIAN_WINDOW = 5;

uint32_t irBuffer[SAMPLE_BUFFER_SIZE];
uint32_t redBuffer[SAMPLE_BUFFER_SIZE];

int32_t hrHistory[MEDIAN_WINDOW];
int32_t spo2History[MEDIAN_WINDOW];

byte historyCount = 0;
byte historyIndex = 0;

int32_t oxygen = 0;
int32_t heartRate = 0;
int8_t oxygenValid = 0;
int8_t heartRateValid = 0;

// 5 numbers ko sort karke beech wali value return karta hai
int32_t medianOfFive(const int32_t input[]) {
  int32_t sorted[MEDIAN_WINDOW];

  for (byte i = 0; i < MEDIAN_WINDOW; i++) {
    sorted[i] = input[i];
  }

  for (byte i = 0; i < MEDIAN_WINDOW - 1; i++) {
    for (byte j = i + 1; j < MEDIAN_WINDOW; j++) {
      if (sorted[j] < sorted[i]) {
        int32_t temp = sorted[i];
        sorted[i] = sorted[j];
        sorted[j] = temp;
      }
    }
  }

  return sorted[MEDIAN_WINDOW / 2];
}

void connectToWiFi() {
  Serial.print("Connecting to Wi-Fi");
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  const unsigned long startedAt = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - startedAt < 20000) {
    delay(500);
    Serial.print(".");
  }

  if (WiFi.status() == WL_CONNECTED) {
    Serial.println();
    Serial.print("Wi-Fi connected. ESP32 IP: ");
    Serial.println(WiFi.localIP());
  } else {
    Serial.println();
    Serial.println("Wi-Fi not connected yet; sensor will keep reading and retry uploads.");
  }
}

bool uploadReading(int32_t bpm, int32_t spo2) {
  if (WiFi.status() != WL_CONNECTED) {
    WiFi.reconnect();
    Serial.println("Upload skipped: Wi-Fi disconnected; will retry later.");
    return false;
  }

  WiFiClient client;
  HTTPClient http;
  if (!http.begin(client, API_URL)) {
    Serial.println("Could not start HTTP request. Check API_URL.");
    return false;
  }

  http.addHeader("Content-Type", "application/json");
  http.addHeader("X-Device-Key", DEVICE_KEY);
  String payload = "{\"device_id\":\"";
  payload += DEVICE_ID;
  payload += "\",\"heart_rate\":";
  payload += String(bpm);
  payload += ",\"spo2_percent\":";
  payload += String(spo2);
  payload += "}";

  const int statusCode = http.POST(payload);
  const String response = http.getString();
  http.end();

  if (statusCode == 200 || statusCode == 201) {
    Serial.println("Firestore upload: successful.");
    return true;
  }

  if (statusCode == 409) {
    Serial.println("Sensor is not paired. Connect it in the app, then press BOOT.");
    return false;
  }

  Serial.print("Firestore upload failed. HTTP status: ");
  Serial.println(statusCode);
  if (response.length() > 0) Serial.println(response);
  Serial.println("Check backend URL, backend .env and device key.");
  return false;
}

void IRAM_ATTR onBootButtonPressed() {
  // Keep the interrupt handler short; HTTP work runs later in loop().
  bootButtonPressed = true;
}

void processPairingButtonPress() {
  if (!bootButtonPressed) return;

  noInterrupts();
  bootButtonPressed = false;
  interrupts();

  Serial.println("BOOT pressed. Confirming the app pairing request...");
  if (WiFi.status() != WL_CONNECTED) {
    Serial.println("Pairing not sent: Wi-Fi is disconnected. Reconnect and press BOOT again.");
    return;
  }

  WiFiClient client;
  HTTPClient http;
  if (!http.begin(client, PAIRING_CONFIRM_URL)) {
    Serial.println("Could not start pairing request. Check the backend URL.");
    return;
  }

  http.addHeader("Content-Type", "application/json");
  http.addHeader("X-Device-Key", DEVICE_KEY);
  String payload = "{\"device_id\":\"";
  payload += DEVICE_ID;
  payload += "\"}";
  const int statusCode = http.POST(payload);
  const String response = http.getString();
  http.end();

  if (statusCode == 200 || statusCode == 201) {
    Serial.println("Sensor paired to the waiting app account.");
  } else if (statusCode == 409) {
    Serial.println("No active app pairing request. Tap Connect Sensor in the app first.");
  } else if (statusCode == 410) {
    Serial.println("Pairing request expired. Start again in the app, then press BOOT.");
  } else {
    Serial.print("Pairing failed. HTTP status: ");
    Serial.println(statusCode);
    if (response.length() > 0) Serial.println(response);
  }
}

void setup() {
  Serial.begin(115200);
  connectToWiFi();
  Wire.begin(SDA_PIN, SCL_PIN);

  if (!sensor.begin(Wire, I2C_SPEED_FAST)) {
    Serial.println("MAX30102 nahi mila. Wiring check karo.");
    while (true) {
      delay(100);
    }
  }

  // LED brightness, averaging, Red+IR mode, sample rate, pulse width, ADC range
  sensor.setup(60, 4, 2, 100, 411, 4096);

  // On a typical ESP32 DevKit, BOOT is GPIO0. Press it only after the board
  // has finished booting; holding it during reset can enter flashing mode.
  pinMode(BOOT_BUTTON_PIN, INPUT_PULLUP);
  attachInterrupt(digitalPinToInterrupt(BOOT_BUTTON_PIN), onBootButtonPressed, FALLING);

  Serial.println("Wi-Fi ready. Pair in the app, then press BOOT once to connect this account.");
  Serial.println("Finger sensor par still rakho.");
  Serial.println("5 valid readings collect ho rahi hain...");
}

void loop() {
  processPairingButtonPress();
  uint64_t irTotal = 0;

  // 100 Red aur IR samples collect karo
  for (int i = 0; i < SAMPLE_BUFFER_SIZE; i++) {
    while (sensor.available() == false) {
      sensor.check();
    }

    redBuffer[i] = sensor.getRed();
    irBuffer[i] = sensor.getIR();
    irTotal += irBuffer[i];

    sensor.nextSample();
  }

  uint32_t averageIR = irTotal / SAMPLE_BUFFER_SIZE;

  // Process a BOOT press that happened while sensor samples were collected.
  processPairingButtonPress();

  if (averageIR < 50000) {
    Serial.println("Finger detect nahi hui. Finger ko still aur sahi jagah rakho.");
    delay(300);
    return;
  }

  // Har calculation se pehle validity flags reset karo
  oxygenValid = 0;
  heartRateValid = 0;

  maxim_heart_rate_and_oxygen_saturation(
    irBuffer,
    SAMPLE_BUFFER_SIZE,
    redBuffer,
    &oxygen,
    &oxygenValid,
    &heartRate,
    &heartRateValid
  );

  // Sirf dono valid readings ko median history mein rakho
  if (oxygenValid && heartRateValid) {
    hrHistory[historyIndex] = heartRate;
    spo2History[historyIndex] = oxygen;

    historyIndex = (historyIndex + 1) % MEDIAN_WINDOW;

    if (historyCount < MEDIAN_WINDOW) {
      historyCount++;
    }

    if (historyCount < MEDIAN_WINDOW) {
      Serial.print("Valid readings collect ho rahi hain: ");
      Serial.print(historyCount);
      Serial.print("/");
      Serial.println(MEDIAN_WINDOW);
    } else {
      int32_t stableHR = medianOfFive(hrHistory);
      int32_t stableSpO2 = medianOfFive(spo2History);

      Serial.print("Stable Heart Rate (median): ");
      Serial.print(stableHR);
      Serial.println(" BPM");

      Serial.print("Stable SpO2 (median): ");
      Serial.print(stableSpO2);
      Serial.println("%");

      // Upload the stable five-reading medians once immediately, then every
      // 30 seconds to avoid writing a new Firestore document every loop.
      if (!hasUploadedReading || millis() - lastUploadMs >= UPLOAD_INTERVAL_MS) {
        uploadReading(stableHR, stableSpO2);
        lastUploadMs = millis();
        hasUploadedReading = true;
      }

      Serial.println("--------------------");
    }
  } else {
    Serial.println("Reading valid nahi. Finger ko still rakho.");
  }

  delay(300);
}
