/*
 * RobotSampah.ino (All-in-One Single-File Sketch)
 * Firmware Pengendali Robot Pengangkut Sampah berbasis ESP32 + BLE + BLE OTA
 *
 * Arsitektur Terkunci:
 * - 2 Motor Roda -> 1x L298N -> Dikontrol ESP32 melalui BLE
 * - 2 Motor Konveyor -> Paralel langsung ke baterai via Fuse + Saklar ON/OFF fisik
 *   (TIDAK dikontrol oleh ESP32 maupun aplikasi Flutter)
 * - Sensor -> Turbidity (ADC1), TDS Meter V1.0 (ADC1), DS18B20 (OneWire)
 *
 * Catatan Arduino IDE:
 * - File ini berdiri sendiri (all-in-one) sehingga dapat langsung di-copy-paste
 *   ke sketch baru di Arduino IDE atau dibuka langsung via File -> Open.
 * - Library wajib (Library Manager): OneWire, DallasTemperature.
 * - Board: ESP32 Dev Module / NodeMCU-32S (TIDAK kompatibel dengan ESP32-S2).
 * - Partition Scheme: Minimal SPIFFS (1.9MB APP with OTA/190KB SPIFFS).
 */

#include <Arduino.h>
#include <functional>
#include <cstring>
#include <cstdlib>
#include <Update.h>
#include <esp_ota_ops.h>
#include <esp_partition.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <OneWire.h>
#include <DallasTemperature.h>

// ============================================================================
// 1. KONFIGURASI FIRMWARE, PIN, PWM, & PROTOKOL BLE UUID
// ============================================================================

// IDENTITAS FIRMWARE & PERANGKAT
#define FIRMWARE_VERSION        "1.0.0"
#define HARDWARE_BOARD_NAME     "NodeMCU-32S (ESP32-WROOM-32)"
#define BLE_DEVICE_NAME         "ROBOT-SAMPAH-ESP32"

// PIN ASSIGNMENT (NodeMCU-32S 38-Pin / ESP32-WROOM-32)
// Dipilih di luar strapping pins (GPIO 0, 2, 5, 12, 15), UART0 (1, 3),
// flash SPI (6-11), dan ADC2 (bentrok saat radio aktif).

// Driver Motor L298N (2 Motor Roda: Kiri & Kanan)
// CATATAN: Motor konveyor TIDAK dihubungkan ke ESP32 (saklar fisik langsung baterai).
#define PIN_L298N_ENA           25  // PWM Motor Kiri (DAC1/GPIO25)
#define PIN_L298N_IN1           26  // Arah Motor Kiri A
#define PIN_L298N_IN2           27  // Arah Motor Kiri B
#define PIN_L298N_IN3           18  // Arah Motor Kanan A
#define PIN_L298N_IN4           19  // Arah Motor Kanan B
#define PIN_L298N_ENB           23  // PWM Motor Kanan

// Sensor Kualitas Air (ADC1 untuk analog, OneWire untuk DS18B20)
#define PIN_TURBIDITY_ADC       34  // ADC1_CH6 (Input-only, wajib voltage divider jika > 3.3V)
#define PIN_TDS_ADC             35  // ADC1_CH7 (Input-only, cek output modul <= 3.3V)
#define PIN_DS18B20_DATA        22  // OneWire DATA (wajib resistor pull-up 4.7 kOhm ke 3.3V)

// PARAMETER PWM MOTOR RODA
#define MOTOR_PWM_FREQ_HZ       20000
#define MOTOR_PWM_RES_BITS      8
#define MOTOR_PWM_CHANNEL_LEFT  0
#define MOTOR_PWM_CHANNEL_RIGHT 1

// Batas PWM aman untuk menghindari stall/dengung pada duty terlalu rendah.
// Sesuaikan setelah pengujian beban aktual di lantai/air.
#define MOTOR_PWM_MIN_ACTIVE    70    // ~27% duty saat kecepatan > 0%
#define MOTOR_PWM_MAX_SAFE      255   // 100% dari 8-bit
#define MOTOR_DEFAULT_SPEED_PCT 50    // Kecepatan awal aman (50%)

// PARAMETER KEAMANAN, SENSOR & OTA
#define HEARTBEAT_TIMEOUT_MS    4000UL   // Hentikan motor jika tidak ada heartbeat > 4 detik
#define SENSOR_INTERVAL_MS      2000UL   // Interval pembacaan & kirim telemetry sensor
#define STATUS_INTERVAL_MS      3000UL   // Interval opsional refresh status jika perlu
#define ADC_SAMPLE_COUNT        8        // Jumlah sampel moving average ADC
#define ADC_MAX_VALUE           4095
#define ADC_REF_VOLTAGE         3.3f

#define OTA_INACTIVITY_TIMEOUT_MS 30000UL // Batas tunggu transfer chunk OTA
#define OTA_MAX_CHUNK_BYTES     200       // Ukuran payload maksimal per paket OTA (aman untuk MTU >= 247)
#define OTA_REBOOT_DELAY_MS     600UL     // Jeda agar notifikasi BLE terkirim sebelum restart

// PROTOKOL BLE UUID (HARUS SAMA PERSIS DENGAN APLIKASI FLUTTER)
// A. Robot Control Service
#define UUID_SVC_CONTROL        "7e570001-4c4f-4b41-8a10-726f626f7400"
#define UUID_CHAR_CMD           "7e570002-4c4f-4b41-8a10-726f626f7400"
#define UUID_CHAR_STATUS        "7e570003-4c4f-4b41-8a10-726f626f7400"

// B. Sensor Telemetry Service
#define UUID_SVC_SENSOR         "7e570010-4c4f-4b41-8a10-726f626f7400"
#define UUID_CHAR_SENSORS       "7e570011-4c4f-4b41-8a10-726f626f7400"

// C. Device Information Service
#define UUID_SVC_DEVINFO        "7e570020-4c4f-4b41-8a10-726f626f7400"
#define UUID_CHAR_INFO          "7e570021-4c4f-4b41-8a10-726f626f7400"

// D. Firmware OTA Service
#define UUID_SVC_OTA            "7e570030-4c4f-4b41-8a10-726f626f7400"
#define UUID_CHAR_OTA_CTRL      "7e570031-4c4f-4b41-8a10-726f626f7400"
#define UUID_CHAR_OTA_DATA      "7e570032-4c4f-4b41-8a10-726f626f7400"
#define UUID_CHAR_OTA_STATUS    "7e570033-4c4f-4b41-8a10-726f626f7400"

// ============================================================================
// 2. MOTOR CONTROLLER (L298N 2 MOTOR RODA)
// ============================================================================

enum class MotorDirection {
  STOPPED,
  FORWARD,
  BACKWARD,
  LEFT,
  RIGHT
};

class MotorController {
 public:
  void init();

  void moveForward(uint8_t speedPct);
  void moveBackward(uint8_t speedPct);
  void turnLeft(uint8_t speedPct);
  void turnRight(uint8_t speedPct);
  void stopMotors();
  void setSpeed(uint8_t speedPct);

  uint8_t getSpeed() const { return currentSpeedPct_; }
  MotorDirection getDirection() const { return currentDir_; }
  const char* getStateName() const;
  bool isMoving() const { return currentDir_ != MotorDirection::STOPPED; }

 private:
  uint8_t currentSpeedPct_ = 50;
  MotorDirection currentDir_ = MotorDirection::STOPPED;

  uint8_t speedPctToPwm(uint8_t speedPct) const;
  void applyMotorOutputs(int8_t leftDir, uint8_t leftPwm,
                         int8_t rightDir, uint8_t rightPwm);
  void writePwmLeft(uint8_t duty);
  void writePwmRight(uint8_t duty);
};

void MotorController::init() {
  // Set semua pin arah ke OUTPUT dan paksa LOW sebelum aktivasi PWM
  pinMode(PIN_L298N_IN1, OUTPUT);
  pinMode(PIN_L298N_IN2, OUTPUT);
  pinMode(PIN_L298N_IN3, OUTPUT);
  pinMode(PIN_L298N_IN4, OUTPUT);
  digitalWrite(PIN_L298N_IN1, LOW);
  digitalWrite(PIN_L298N_IN2, LOW);
  digitalWrite(PIN_L298N_IN3, LOW);
  digitalWrite(PIN_L298N_IN4, LOW);

#if defined(ESP_ARDUINO_VERSION_MAJOR) && (ESP_ARDUINO_VERSION_MAJOR >= 3)
  ledcAttach(PIN_L298N_ENA, MOTOR_PWM_FREQ_HZ, MOTOR_PWM_RES_BITS);
  ledcAttach(PIN_L298N_ENB, MOTOR_PWM_FREQ_HZ, MOTOR_PWM_RES_BITS);
#else
  ledcSetup(MOTOR_PWM_CHANNEL_LEFT, MOTOR_PWM_FREQ_HZ, MOTOR_PWM_RES_BITS);
  ledcAttachPin(PIN_L298N_ENA, MOTOR_PWM_CHANNEL_LEFT);
  ledcSetup(MOTOR_PWM_CHANNEL_RIGHT, MOTOR_PWM_FREQ_HZ, MOTOR_PWM_RES_BITS);
  ledcAttachPin(PIN_L298N_ENB, MOTOR_PWM_CHANNEL_RIGHT);
#endif

  currentSpeedPct_ = MOTOR_DEFAULT_SPEED_PCT;
  stopMotors();
}

uint8_t MotorController::speedPctToPwm(uint8_t speedPct) const {
  if (speedPct == 0) {
    return 0;
  }
  uint8_t clamped = speedPct > 100 ? 100 : speedPct;
  long mapped = map(clamped, 1, 100, MOTOR_PWM_MIN_ACTIVE, MOTOR_PWM_MAX_SAFE);
  if (mapped < 0) mapped = 0;
  if (mapped > MOTOR_PWM_MAX_SAFE) mapped = MOTOR_PWM_MAX_SAFE;
  return static_cast<uint8_t>(mapped);
}

void MotorController::writePwmLeft(uint8_t duty) {
#if defined(ESP_ARDUINO_VERSION_MAJOR) && (ESP_ARDUINO_VERSION_MAJOR >= 3)
  ledcWrite(PIN_L298N_ENA, duty);
#else
  ledcWrite(MOTOR_PWM_CHANNEL_LEFT, duty);
#endif
}

void MotorController::writePwmRight(uint8_t duty) {
#if defined(ESP_ARDUINO_VERSION_MAJOR) && (ESP_ARDUINO_VERSION_MAJOR >= 3)
  ledcWrite(PIN_L298N_ENB, duty);
#else
  ledcWrite(MOTOR_PWM_CHANNEL_RIGHT, duty);
#endif
}

void MotorController::applyMotorOutputs(int8_t leftDir, uint8_t leftPwm,
                                          int8_t rightDir, uint8_t rightPwm) {
  // Motor Kiri (OUT1/OUT2 -> IN1/IN2)
  if (leftDir > 0) {
    digitalWrite(PIN_L298N_IN1, HIGH);
    digitalWrite(PIN_L298N_IN2, LOW);
  } else if (leftDir < 0) {
    digitalWrite(PIN_L298N_IN1, LOW);
    digitalWrite(PIN_L298N_IN2, HIGH);
  } else {
    digitalWrite(PIN_L298N_IN1, LOW);
    digitalWrite(PIN_L298N_IN2, LOW);
  }

  // Motor Kanan (OUT3/OUT4 -> IN3/IN4)
  if (rightDir > 0) {
    digitalWrite(PIN_L298N_IN3, HIGH);
    digitalWrite(PIN_L298N_IN4, LOW);
  } else if (rightDir < 0) {
    digitalWrite(PIN_L298N_IN3, LOW);
    digitalWrite(PIN_L298N_IN4, HIGH);
  } else {
    digitalWrite(PIN_L298N_IN3, LOW);
    digitalWrite(PIN_L298N_IN4, LOW);
  }

  writePwmLeft(leftPwm);
  writePwmRight(rightPwm);
}

void MotorController::moveForward(uint8_t speedPct) {
  currentSpeedPct_ = speedPct > 100 ? 100 : speedPct;
  uint8_t pwm = speedPctToPwm(currentSpeedPct_);
  if (pwm == 0) {
    stopMotors();
    return;
  }
  currentDir_ = MotorDirection::FORWARD;
  applyMotorOutputs(1, pwm, 1, pwm);
}

void MotorController::moveBackward(uint8_t speedPct) {
  currentSpeedPct_ = speedPct > 100 ? 100 : speedPct;
  uint8_t pwm = speedPctToPwm(currentSpeedPct_);
  if (pwm == 0) {
    stopMotors();
    return;
  }
  currentDir_ = MotorDirection::BACKWARD;
  applyMotorOutputs(-1, pwm, -1, pwm);
}

void MotorController::turnLeft(uint8_t speedPct) {
  currentSpeedPct_ = speedPct > 100 ? 100 : speedPct;
  uint8_t pwm = speedPctToPwm(currentSpeedPct_);
  if (pwm == 0) {
    stopMotors();
    return;
  }
  // Strategi belok kiri: motor kiri berhenti, motor kanan maju.
  // Dapat disesuaikan jika arah fisik motor terbalik setelah uji polaritas.
  currentDir_ = MotorDirection::LEFT;
  applyMotorOutputs(0, 0, 1, pwm);
}

void MotorController::turnRight(uint8_t speedPct) {
  currentSpeedPct_ = speedPct > 100 ? 100 : speedPct;
  uint8_t pwm = speedPctToPwm(currentSpeedPct_);
  if (pwm == 0) {
    stopMotors();
    return;
  }
  // Strategi belok kanan: motor kiri maju, motor kanan berhenti.
  currentDir_ = MotorDirection::RIGHT;
  applyMotorOutputs(1, pwm, 0, 0);
}

void MotorController::stopMotors() {
  currentDir_ = MotorDirection::STOPPED;
  applyMotorOutputs(0, 0, 0, 0);
}

void MotorController::setSpeed(uint8_t speedPct) {
  currentSpeedPct_ = speedPct > 100 ? 100 : speedPct;
  if (currentSpeedPct_ == 0 && currentDir_ != MotorDirection::STOPPED) {
    stopMotors();
    return;
  }
  // Jika robot sedang bergerak, perbarui PWM sesuai arah aktif
  switch (currentDir_) {
    case MotorDirection::FORWARD:
      moveForward(currentSpeedPct_);
      break;
    case MotorDirection::BACKWARD:
      moveBackward(currentSpeedPct_);
      break;
    case MotorDirection::LEFT:
      turnLeft(currentSpeedPct_);
      break;
    case MotorDirection::RIGHT:
      turnRight(currentSpeedPct_);
      break;
    case MotorDirection::STOPPED:
      break;
  }
}

const char* MotorController::getStateName() const {
  switch (currentDir_) {
    case MotorDirection::FORWARD:
      return "FORWARD";
    case MotorDirection::BACKWARD:
      return "BACKWARD";
    case MotorDirection::LEFT:
      return "LEFT";
    case MotorDirection::RIGHT:
      return "RIGHT";
    case MotorDirection::STOPPED:
    default:
      return "STOP";
  }
}

// ============================================================================
// 3. SENSOR MANAGER (TURBIDITY, TDS METER V1.0, DS18B20)
// ============================================================================

struct SensorReading {
  int turbidityRaw;        // Nilai ADC 0-4095 (belum dikalibrasi NTU)
  float turbidityVoltage;  // Tegangan terbaca pada pin ADC (0.0 - 3.3V)
  bool turbidityValid;

  float tdsPpm;            // Estimasi TDS (ppm) sebelum kalibrasi standar
  float tdsVoltage;
  bool tdsValid;

  float temperatureC;      // Temperatur DS18B20 (deg C)
  bool tempValid;

  uint32_t timestampMs;
};

class SensorManager {
 public:
  SensorManager();
  void init();

  // Dipanggil dari loop(); mengembalikan true jika interval tercapai dan pembacaan baru siap
  bool update(SensorReading& outReading);
  const SensorReading& getLastReading() const { return lastReading_; }

  bool readTurbidity(int& outRaw, float& outVoltage);
  bool readTDS(float temperatureC, float& outPpm, float& outVoltage);
  bool readTemperature(float& outTempC);

  static void toJson(const SensorReading& reading, char* buffer, size_t bufferSize);

 private:
  OneWire oneWire_;
  DallasTemperature ds18b20_;
  SensorReading lastReading_{};

  uint32_t lastSampleMs_ = 0;
  uint32_t tempRequestMs_ = 0;
  bool tempConversionPending_ = false;
  bool ds18b20Detected_ = false;

  int readAveragedAdc(uint8_t pin) const;
};

SensorManager::SensorManager()
    : oneWire_(PIN_DS18B20_DATA), ds18b20_(&oneWire_) {}

void SensorManager::init() {
  analogReadResolution(12);
  analogSetPinAttenuation(PIN_TURBIDITY_ADC, ADC_11db);
  analogSetPinAttenuation(PIN_TDS_ADC, ADC_11db);

  pinMode(PIN_TURBIDITY_ADC, INPUT);
  pinMode(PIN_TDS_ADC, INPUT);

  ds18b20_.begin();
  ds18b20_.setResolution(12);
  ds18b20_.setWaitForConversion(false);
  ds18b20Detected_ = (ds18b20_.getDeviceCount() > 0);
  if (ds18b20Detected_) {
    ds18b20_.requestTemperatures();
    tempRequestMs_ = millis();
    tempConversionPending_ = true;
  }

  lastReading_.turbidityRaw = -1;
  lastReading_.turbidityVoltage = 0.0f;
  lastReading_.turbidityValid = false;
  lastReading_.tdsPpm = -1.0f;
  lastReading_.tdsVoltage = 0.0f;
  lastReading_.tdsValid = false;
  lastReading_.temperatureC = -127.0f;
  lastReading_.tempValid = false;
  lastReading_.timestampMs = 0;
}

int SensorManager::readAveragedAdc(uint8_t pin) const {
  long sum = 0;
  for (int i = 0; i < ADC_SAMPLE_COUNT; ++i) {
    sum += analogRead(pin);
  }
  return static_cast<int>(sum / ADC_SAMPLE_COUNT);
}

bool SensorManager::readTurbidity(int& outRaw, float& outVoltage) {
  int raw = readAveragedAdc(PIN_TURBIDITY_ADC);
  float voltage = (static_cast<float>(raw) / static_cast<float>(ADC_MAX_VALUE)) * ADC_REF_VOLTAGE;

  // Catatan: Pembacaan ADC tidak dapat membedakan pin mengambang secara pasti tanpa rangkaian deteksi,
  // namun nilai jenuh ekstrem pada rail 0 atau 4095 umumnya menandakan gangguan kabel/short.
  // Nilai mentah tetap dilaporkan kecuali di luar batas fisik ADC.
  if (raw < 0 || raw > ADC_MAX_VALUE) {
    outRaw = -1;
    outVoltage = 0.0f;
    return false;
  }

  outRaw = raw;
  outVoltage = voltage;
  return true;
}

bool SensorManager::readTDS(float temperatureC, float& outPpm, float& outVoltage) {
  int raw = readAveragedAdc(PIN_TDS_ADC);
  if (raw < 0 || raw > ADC_MAX_VALUE) {
    outPpm = -1.0f;
    outVoltage = 0.0f;
    return false;
  }

  float voltage = (static_cast<float>(raw) / static_cast<float>(ADC_MAX_VALUE)) * ADC_REF_VOLTAGE;

  // Kompensasi temperatur standar modul TDS analog (gunakan 25.0 C jika DS18B20 tidak valid)
  float refTemp = (temperatureC > -20.0f && temperatureC < 80.0f) ? temperatureC : 25.0f;
  float compensationCoeff = 1.0f + 0.02f * (refTemp - 25.0f);
  float compVoltage = voltage / compensationCoeff;

  // Rumus estimasi polinomial standar TDS V1.0 (perlu kalibrasi larutan standar ppm)
  float tdsValue = (133.42f * compVoltage * compVoltage * compVoltage
                  - 255.86f * compVoltage * compVoltage
                  + 857.39f * compVoltage) * 0.5f;
  if (tdsValue < 0.0f) {
    tdsValue = 0.0f;
  }

  outPpm = tdsValue;
  outVoltage = voltage;
  return true;
}

bool SensorManager::readTemperature(float& outTempC) {
  if (ds18b20_.getDeviceCount() == 0) {
    ds18b20Detected_ = false;
    outTempC = DEVICE_DISCONNECTED_C;
    return false;
  }
  ds18b20Detected_ = true;

  float tempC = ds18b20_.getTempCByIndex(0);
  // 85.0 C adalah nilai power-on reset DS18B20 jika konversi belum selesai; -127.0 adalah terputus
  if (tempC == DEVICE_DISCONNECTED_C || tempC < -55.0f || tempC > 125.0f || tempC == 85.0f) {
    outTempC = DEVICE_DISCONNECTED_C;
    return false;
  }

  outTempC = tempC;
  return true;
}

bool SensorManager::update(SensorReading& outReading) {
  uint32_t now = millis();

  // Mulai konversi non-blocking DS18B20 sekitar 800 ms sebelum jadwal kirim
  if (!tempConversionPending_ && (now - lastSampleMs_ >= (SENSOR_INTERVAL_MS - 900UL))) {
    if (ds18b20_.getDeviceCount() > 0) {
      ds18b20_.requestTemperatures();
      tempRequestMs_ = now;
      tempConversionPending_ = true;
    }
  }

  if (now - lastSampleMs_ < SENSOR_INTERVAL_MS) {
    return false;
  }
  lastSampleMs_ = now;

  // Pastikan konversi suhu memiliki waktu minimal 750 ms (resolusi 12-bit)
  float tempC = DEVICE_DISCONNECTED_C;
  bool tempOk = false;
  if (tempConversionPending_ && (now - tempRequestMs_ >= 750UL)) {
    tempOk = readTemperature(tempC);
    tempConversionPending_ = false;
  } else {
    tempOk = readTemperature(tempC);
  }

  int turbRaw = -1;
  float turbVolt = 0.0f;
  bool turbOk = readTurbidity(turbRaw, turbVolt);

  float tdsPpm = -1.0f;
  float tdsVolt = 0.0f;
  bool tdsOk = readTDS(tempOk ? tempC : 25.0f, tdsPpm, tdsVolt);

  lastReading_.turbidityRaw = turbRaw;
  lastReading_.turbidityVoltage = turbVolt;
  lastReading_.turbidityValid = turbOk;

  lastReading_.tdsPpm = tdsPpm;
  lastReading_.tdsVoltage = tdsVolt;
  lastReading_.tdsValid = tdsOk;

  lastReading_.temperatureC = tempC;
  lastReading_.tempValid = tempOk;
  lastReading_.timestampMs = now;

  outReading = lastReading_;
  return true;
}

void SensorManager::toJson(const SensorReading& r, char* buffer, size_t bufferSize) {
  snprintf(
      buffer, bufferSize,
      "{\"turb_adc\":%d,\"turb_v\":%.2f,\"turb_ok\":%s,"
      "\"tds_ppm\":%.1f,\"tds_ok\":%s,"
      "\"temp_c\":%.2f,\"temp_ok\":%s,\"ts\":%lu}",
      r.turbidityValid ? r.turbidityRaw : -1,
      r.turbidityValid ? r.turbidityVoltage : 0.0f,
      r.turbidityValid ? "true" : "false",
      r.tdsValid ? r.tdsPpm : 0.0f,
      r.tdsValid ? "true" : "false",
      r.tempValid ? r.temperatureC : 0.0f,
      r.tempValid ? "true" : "false",
      static_cast<unsigned long>(r.timestampMs));
}

// ============================================================================
// 4. OTA MANAGER (BLE FIRMWARE UPDATE)
// ============================================================================

class OtaManager {
 public:
  using StatusNotifyFn = std::function<void(const char* jsonMsg)>;

  void init(MotorController* motorController, StatusNotifyFn notifyFn);
  void loop();

  bool isOtaActive() const { return otaActive_; }
  uint32_t getMaxOtaPartitionSize() const;

  void handleControl(const uint8_t* data, size_t len);
  void handleData(const uint8_t* data, size_t len);
  void onDisconnect();

 private:
  MotorController* motor_ = nullptr;
  StatusNotifyFn notifyFn_;

  bool otaActive_ = false;
  bool rebootPending_ = false;
  uint32_t rebootAtMs_ = 0;

  uint32_t expectedSize_ = 0;
  uint32_t expectedCrc32_ = 0;
  uint32_t receivedBytes_ = 0;
  uint32_t expectedSeq_ = 0;
  uint32_t crcState_ = 0xFFFFFFFFUL;
  uint32_t lastActivityMs_ = 0;

  void abortInternal(const char* errCode);
  void sendStatus(const char* jsonMsg);
  static uint32_t updateCrc32(uint32_t crc, const uint8_t* data, size_t len);
  static bool extractJsonString(const char* json, const char* key, char* out, size_t outSize);
  static bool extractJsonUint32(const char* json, const char* key, uint32_t& outVal);
};

void OtaManager::init(MotorController* motorController, StatusNotifyFn notifyFn) {
  motor_ = motorController;
  notifyFn_ = notifyFn;
  otaActive_ = false;
  rebootPending_ = false;
}

uint32_t OtaManager::getMaxOtaPartitionSize() const {
  const esp_partition_t* nextPart = esp_ota_get_next_update_partition(nullptr);
  if (nextPart == nullptr) {
    return 0;
  }
  return static_cast<uint32_t>(nextPart->size);
}

void OtaManager::sendStatus(const char* jsonMsg) {
  if (notifyFn_) {
    notifyFn_(jsonMsg);
  }
}

uint32_t OtaManager::updateCrc32(uint32_t crc, const uint8_t* data, size_t len) {
  for (size_t i = 0; i < len; ++i) {
    crc ^= data[i];
    for (int bit = 0; bit < 8; ++bit) {
      if (crc & 1) {
        crc = (crc >> 1) ^ 0xEDB88320UL;
      } else {
        crc >>= 1;
      }
    }
  }
  return crc;
}

bool OtaManager::extractJsonString(const char* json, const char* key, char* out, size_t outSize) {
  char pattern[32];
  snprintf(pattern, sizeof(pattern), "\"%s\"", key);
  const char* found = strstr(json, pattern);
  if (!found) return false;
  found = strchr(found + strlen(pattern), ':');
  if (!found) return false;
  found = strchr(found, '"');
  if (!found) return false;
  found++;
  const char* end = strchr(found, '"');
  if (!end) return false;
  size_t len = static_cast<size_t>(end - found);
  if (len == 0 || len >= outSize) return false;
  memcpy(out, found, len);
  out[len] = '\0';
  return true;
}

bool OtaManager::extractJsonUint32(const char* json, const char* key, uint32_t& outVal) {
  char pattern[32];
  snprintf(pattern, sizeof(pattern), "\"%s\"", key);
  const char* found = strstr(json, pattern);
  if (!found) return false;
  found = strchr(found + strlen(pattern), ':');
  if (!found) return false;
  found++;
  while (*found == ' ' || *found == '\t') found++;
  if (*found < '0' || *found > '9') return false;
  char* endPtr = nullptr;
  unsigned long val = strtoul(found, &endPtr, 10);
  if (endPtr == found) return false;
  outVal = static_cast<uint32_t>(val);
  return true;
}

void OtaManager::abortInternal(const char* errCode) {
  if (otaActive_) {
    Update.abort();
  }
  otaActive_ = false;
  expectedSize_ = 0;
  expectedCrc32_ = 0;
  receivedBytes_ = 0;
  expectedSeq_ = 0;
  crcState_ = 0xFFFFFFFFUL;

  if (errCode != nullptr) {
    char buf[96];
    snprintf(buf, sizeof(buf), "{\"st\":\"ERR\",\"code\":\"%s\"}", errCode);
    sendStatus(buf);
  }
}

void OtaManager::onDisconnect() {
  if (otaActive_) {
    Serial.println("[OTA] BLE terputus saat OTA berlangsung -> membatalkan OTA.");
    Update.abort();
    otaActive_ = false;
    expectedSize_ = 0;
    receivedBytes_ = 0;
    expectedSeq_ = 0;
  }
}

void OtaManager::loop() {
  uint32_t now = millis();

  if (rebootPending_ && (now >= rebootAtMs_)) {
    Serial.println("[OTA] Restart ESP32 ke partisi firmware baru...");
    delay(50);
    ESP.restart();
  }

  if (otaActive_ && (now - lastActivityMs_ > OTA_INACTIVITY_TIMEOUT_MS)) {
    Serial.println("[OTA] Timeout transfer chunk -> abort.");
    abortInternal("TIMEOUT");
  }
}

void OtaManager::handleControl(const uint8_t* data, size_t len) {
  if (data == nullptr || len == 0 || len >= 200) {
    sendStatus("{\"st\":\"ERR\",\"code\":\"INVALID_CTRL\"}");
    return;
  }

  char json[200];
  memcpy(json, data, len);
  json[len] = '\0';

  char op[16] = {0};
  if (!extractJsonString(json, "op", op, sizeof(op))) {
    sendStatus("{\"st\":\"ERR\",\"code\":\"MISSING_OP\"}");
    return;
  }

  if (strcmp(op, "START") == 0) {
    // Keselamatan wajib: hentikan motor roda sebelum OTA dimulai
    if (motor_ != nullptr) {
      motor_->stopMotors();
    }

    if (otaActive_) {
      Update.abort();
      otaActive_ = false;
    }

    uint32_t fwSize = 0;
    uint32_t fwCrc = 0;
    if (!extractJsonUint32(json, "size", fwSize) ||
        !extractJsonUint32(json, "crc32", fwCrc)) {
      sendStatus("{\"st\":\"ERR\",\"code\":\"BAD_START_ARGS\"}");
      return;
    }

    uint32_t maxPart = getMaxOtaPartitionSize();
    if (fwSize == 0 || maxPart == 0 || fwSize > maxPart) {
      Serial.printf("[OTA] Ukuran firmware (%lu) melebihi partisi (%lu)\n",
                    static_cast<unsigned long>(fwSize),
                    static_cast<unsigned long>(maxPart));
      sendStatus("{\"st\":\"ERR\",\"code\":\"SIZE_TOO_LARGE\"}");
      return;
    }

    if (!Update.begin(fwSize, U_FLASH)) {
      Serial.printf("[OTA] Update.begin gagal: %s\n", Update.errorString());
      sendStatus("{\"st\":\"ERR\",\"code\":\"BEGIN_FAILED\"}");
      return;
    }

    otaActive_ = true;
    expectedSize_ = fwSize;
    expectedCrc32_ = fwCrc;
    receivedBytes_ = 0;
    expectedSeq_ = 0;
    crcState_ = 0xFFFFFFFFUL;
    lastActivityMs_ = millis();

    Serial.printf("[OTA] Siap menerima %lu bytes (CRC32=0x%08lX)\n",
                  static_cast<unsigned long>(expectedSize_),
                  static_cast<unsigned long>(expectedCrc32_));

    char readyMsg[64];
    snprintf(readyMsg, sizeof(readyMsg), "{\"st\":\"READY\",\"chunk\":%d}", OTA_MAX_CHUNK_BYTES);
    sendStatus(readyMsg);
    return;
  }

  if (strcmp(op, "ABORT") == 0) {
    Serial.println("[OTA] Dibatalkan oleh aplikasi.");
    abortInternal("ABORTED");
    return;
  }

  if (strcmp(op, "FINISH") == 0) {
    if (!otaActive_) {
      sendStatus("{\"st\":\"ERR\",\"code\":\"NOT_ACTIVE\"}");
      return;
    }

    if (receivedBytes_ != expectedSize_) {
      Serial.printf("[OTA] Ukuran tidak cocok: rx=%lu exp=%lu\n",
                    static_cast<unsigned long>(receivedBytes_),
                    static_cast<unsigned long>(expectedSize_));
      abortInternal("SIZE_MISMATCH");
      return;
    }

    uint32_t finalCrc = crcState_ ^ 0xFFFFFFFFUL;
    if (finalCrc != expectedCrc32_) {
      Serial.printf("[OTA] CRC32 gagal: calc=0x%08lX exp=0x%08lX\n",
                    static_cast<unsigned long>(finalCrc),
                    static_cast<unsigned long>(expectedCrc32_));
      abortInternal("CRC_MISMATCH");
      return;
    }

    if (!Update.end(true)) {
      Serial.printf("[OTA] Update.end gagal: %s\n", Update.errorString());
      abortInternal("UPDATE_END_FAILED");
      return;
    }

    otaActive_ = false;
    Serial.println("[OTA] Verifikasi sukses! Menjadwalkan restart...");
    sendStatus("{\"st\":\"VERIFIED\"}");
    sendStatus("{\"st\":\"REBOOTING\"}");
    rebootPending_ = true;
    rebootAtMs_ = millis() + OTA_REBOOT_DELAY_MS;
    return;
  }

  sendStatus("{\"st\":\"ERR\",\"code\":\"UNKNOWN_OP\"}");
}

void OtaManager::handleData(const uint8_t* data, size_t len) {
  if (!otaActive_) {
    sendStatus("{\"st\":\"ERR\",\"code\":\"NOT_ACTIVE\"}");
    return;
  }

  if (data == nullptr || len <= 4) {
    sendStatus("{\"st\":\"ERR\",\"code\":\"BAD_PACKET\"}");
    return;
  }

  uint32_t seq = static_cast<uint32_t>(data[0]) |
                 (static_cast<uint32_t>(data[1]) << 8) |
                 (static_cast<uint32_t>(data[2]) << 16) |
                 (static_cast<uint32_t>(data[3]) << 24);

  if (seq != expectedSeq_) {
    char errMsg[80];
    snprintf(errMsg, sizeof(errMsg),
             "{\"st\":\"ERR\",\"code\":\"SEQ_MISMATCH\",\"expected\":%lu}",
             static_cast<unsigned long>(expectedSeq_));
    sendStatus(errMsg);
    return;
  }

  size_t payloadLen = len - 4;
  if (receivedBytes_ + payloadLen > expectedSize_) {
    abortInternal("SIZE_OVERFLOW");
    return;
  }

  size_t written = Update.write(const_cast<uint8_t*>(data + 4), payloadLen);
  if (written != payloadLen) {
    Serial.printf("[OTA] Flash write gagal pada seq=%lu\n", static_cast<unsigned long>(seq));
    abortInternal("FLASH_WRITE_FAILED");
    return;
  }

  crcState_ = updateCrc32(crcState_, data + 4, payloadLen);
  receivedBytes_ += static_cast<uint32_t>(payloadLen);
  expectedSeq_++;
  lastActivityMs_ = millis();

  char ackMsg[80];
  snprintf(ackMsg, sizeof(ackMsg), "{\"st\":\"ACK\",\"seq\":%lu,\"rx\":%lu}",
           static_cast<unsigned long>(seq),
           static_cast<unsigned long>(receivedBytes_));
  sendStatus(ackMsg);
}

// ============================================================================
// 5. BLE MANAGER (GATT SERVER, COMMAND ROUTER, HEARTBEAT WATCHDOG)
// ============================================================================

class BleManager {
 public:
  void init(MotorController* motor, SensorManager* sensor, OtaManager* ota);
  void loop();

  bool isConnected() const { return deviceConnected_; }
  void notifySensors(const SensorReading& reading);
  void notifyRobotStatus();
  void notifyOtaStatus(const char* jsonMsg);

  // Dipanggil dari callback BLE (disinkronkan dengan mutex menuju loop())
  void onClientConnected();
  void onClientDisconnected();
  void enqueueCommand(const uint8_t* data, size_t len);
  void enqueueOtaControl(const uint8_t* data, size_t len);
  void enqueueOtaData(const uint8_t* data, size_t len);

 private:
  MotorController* motor_ = nullptr;
  SensorManager* sensor_ = nullptr;
  OtaManager* ota_ = nullptr;

  BLEServer* server_ = nullptr;
  BLECharacteristic* charCmd_ = nullptr;
  BLECharacteristic* charStatus_ = nullptr;
  BLECharacteristic* charSensors_ = nullptr;
  BLECharacteristic* charInfo_ = nullptr;
  BLECharacteristic* charOtaCtrl_ = nullptr;
  BLECharacteristic* charOtaData_ = nullptr;
  BLECharacteristic* charOtaStatus_ = nullptr;

  volatile bool deviceConnected_ = false;
  volatile bool pendingDisconnectSafety_ = false;
  uint32_t lastHeartbeatMs_ = 0;
  bool heartbeatTimedOut_ = false;

  // Staging buffer aman dari callback BLE ke task loop()
  portMUX_TYPE mux_ = portMUX_INITIALIZER_UNLOCKED;

  bool hasPendingCmd_ = false;
  uint8_t cmdBuf_[160]{};
  size_t cmdLen_ = 0;

  bool hasPendingOtaCtrl_ = false;
  uint8_t otaCtrlBuf_[200]{};
  size_t otaCtrlLen_ = 0;

  bool hasPendingOtaData_ = false;
  uint8_t otaDataBuf_[516]{};
  size_t otaDataLen_ = 0;

  void processCommand(const uint8_t* data, size_t len);
  static bool parseCmdJsonString(const char* json, const char* key, char* out, size_t outSize);
  static bool parseCmdJsonInt(const char* json, const char* key, int& outVal);
};

namespace {

class RobotServerCallbacks : public BLEServerCallbacks {
 public:
  explicit RobotServerCallbacks(BleManager* mgr) : mgr_(mgr) {}
  void onConnect(BLEServer* pServer) override {
    (void)pServer;
    mgr_->onClientConnected();
  }
  void onDisconnect(BLEServer* pServer) override {
    (void)pServer;
    mgr_->onClientDisconnected();
  }

 private:
  BleManager* mgr_;
};

class CmdCallbacks : public BLECharacteristicCallbacks {
 public:
  explicit CmdCallbacks(BleManager* mgr) : mgr_(mgr) {}
  void onWrite(BLECharacteristic* pChar) override {
    mgr_->enqueueCommand(pChar->getData(), pChar->getLength());
  }

 private:
  BleManager* mgr_;
};

class OtaCtrlCallbacks : public BLECharacteristicCallbacks {
 public:
  explicit OtaCtrlCallbacks(BleManager* mgr) : mgr_(mgr) {}
  void onWrite(BLECharacteristic* pChar) override {
    mgr_->enqueueOtaControl(pChar->getData(), pChar->getLength());
  }

 private:
  BleManager* mgr_;
};

class OtaDataCallbacks : public BLECharacteristicCallbacks {
 public:
  explicit OtaDataCallbacks(BleManager* mgr) : mgr_(mgr) {}
  void onWrite(BLECharacteristic* pChar) override {
    mgr_->enqueueOtaData(pChar->getData(), pChar->getLength());
  }

 private:
  BleManager* mgr_;
};

}  // namespace

void BleManager::init(MotorController* motor, SensorManager* sensor, OtaManager* ota) {
  motor_ = motor;
  sensor_ = sensor;
  ota_ = ota;

  BLEDevice::init(BLE_DEVICE_NAME);
  BLEDevice::setMTU(512);

  server_ = BLEDevice::createServer();
  server_->setCallbacks(new RobotServerCallbacks(this));

  // A. Robot Control Service
  BLEService* svcControl = server_->createService(UUID_SVC_CONTROL);
  charCmd_ = svcControl->createCharacteristic(
      UUID_CHAR_CMD,
      BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  charCmd_->setCallbacks(new CmdCallbacks(this));

  charStatus_ = svcControl->createCharacteristic(
      UUID_CHAR_STATUS,
      BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY);
  charStatus_->addDescriptor(new BLE2902());
  svcControl->start();

  // B. Sensor Telemetry Service
  BLEService* svcSensor = server_->createService(UUID_SVC_SENSOR);
  charSensors_ = svcSensor->createCharacteristic(
      UUID_CHAR_SENSORS,
      BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY);
  charSensors_->addDescriptor(new BLE2902());
  svcSensor->start();

  // C. Device Information Service
  BLEService* svcInfo = server_->createService(UUID_SVC_DEVINFO);
  charInfo_ = svcInfo->createCharacteristic(
      UUID_CHAR_INFO,
      BLECharacteristic::PROPERTY_READ);
  char infoJson[160];
  snprintf(infoJson, sizeof(infoJson),
           "{\"fw\":\"%s\",\"hw\":\"ESP32-WROOM-32\",\"board\":\"%s\",\"ota_max\":%lu}",
           FIRMWARE_VERSION, HARDWARE_BOARD_NAME,
           static_cast<unsigned long>(ota_->getMaxOtaPartitionSize()));
  charInfo_->setValue(reinterpret_cast<uint8_t*>(infoJson), strlen(infoJson));
  svcInfo->start();

  // D. Firmware OTA Service
  BLEService* svcOta = server_->createService(UUID_SVC_OTA);
  charOtaCtrl_ = svcOta->createCharacteristic(
      UUID_CHAR_OTA_CTRL,
      BLECharacteristic::PROPERTY_WRITE);
  charOtaCtrl_->setCallbacks(new OtaCtrlCallbacks(this));

  charOtaData_ = svcOta->createCharacteristic(
      UUID_CHAR_OTA_DATA,
      BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  charOtaData_->setCallbacks(new OtaDataCallbacks(this));

  charOtaStatus_ = svcOta->createCharacteristic(
      UUID_CHAR_OTA_STATUS,
      BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY);
  charOtaStatus_->addDescriptor(new BLE2902());
  svcOta->start();

  notifyRobotStatus();

  BLEAdvertising* advertising = BLEDevice::getAdvertising();
  advertising->addServiceUUID(UUID_SVC_CONTROL);
  advertising->addServiceUUID(UUID_SVC_SENSOR);
  advertising->addServiceUUID(UUID_SVC_OTA);
  advertising->setScanResponse(true);
  advertising->setMinPreferred(0x06);
  BLEDevice::startAdvertising();

  Serial.printf("[BLE] Siap & advertising sebagai: %s\n", BLE_DEVICE_NAME);
}

void BleManager::onClientConnected() {
  deviceConnected_ = true;
  pendingDisconnectSafety_ = false;
  lastHeartbeatMs_ = millis();
  heartbeatTimedOut_ = false;
  // Pastikan motor tetap STOP saat reconnect sampai perintah baru datang
  if (motor_ != nullptr) {
    motor_->stopMotors();
  }
  Serial.println("[BLE] Perangkat terhubung.");
}

void BleManager::onClientDisconnected() {
  deviceConnected_ = false;
  pendingDisconnectSafety_ = true;
  if (motor_ != nullptr) {
    motor_->stopMotors();
  }
  Serial.println("[BLE] Perangkat terputus -> motor dihentikan.");
}

void BleManager::enqueueCommand(const uint8_t* data, size_t len) {
  if (data == nullptr || len == 0 || len >= sizeof(cmdBuf_)) return;
  portENTER_CRITICAL(&mux_);
  memcpy(cmdBuf_, data, len);
  cmdLen_ = len;
  hasPendingCmd_ = true;
  portEXIT_CRITICAL(&mux_);
}

void BleManager::enqueueOtaControl(const uint8_t* data, size_t len) {
  if (data == nullptr || len == 0 || len >= sizeof(otaCtrlBuf_)) return;
  portENTER_CRITICAL(&mux_);
  memcpy(otaCtrlBuf_, data, len);
  otaCtrlLen_ = len;
  hasPendingOtaCtrl_ = true;
  portEXIT_CRITICAL(&mux_);
}

void BleManager::enqueueOtaData(const uint8_t* data, size_t len) {
  if (data == nullptr || len == 0 || len > sizeof(otaDataBuf_)) return;
  portENTER_CRITICAL(&mux_);
  memcpy(otaDataBuf_, data, len);
  otaDataLen_ = len;
  hasPendingOtaData_ = true;
  portEXIT_CRITICAL(&mux_);
}

bool BleManager::parseCmdJsonString(const char* json, const char* key, char* out, size_t outSize) {
  char pattern[24];
  snprintf(pattern, sizeof(pattern), "\"%s\"", key);
  const char* found = strstr(json, pattern);
  if (!found) return false;
  found = strchr(found + strlen(pattern), ':');
  if (!found) return false;
  found = strchr(found, '"');
  if (!found) return false;
  found++;
  const char* end = strchr(found, '"');
  if (!end) return false;
  size_t len = static_cast<size_t>(end - found);
  if (len == 0 || len >= outSize) return false;
  memcpy(out, found, len);
  out[len] = '\0';
  return true;
}

bool BleManager::parseCmdJsonInt(const char* json, const char* key, int& outVal) {
  char pattern[24];
  snprintf(pattern, sizeof(pattern), "\"%s\"", key);
  const char* found = strstr(json, pattern);
  if (!found) return false;
  found = strchr(found + strlen(pattern), ':');
  if (!found) return false;
  found++;
  while (*found == ' ' || *found == '\t') found++;
  if ((*found < '0' || *found > '9') && *found != '-') return false;
  char* endPtr = nullptr;
  long val = strtol(found, &endPtr, 10);
  if (endPtr == found) return false;
  outVal = static_cast<int>(val);
  return true;
}

void BleManager::processCommand(const uint8_t* data, size_t len) {
  if (!deviceConnected_ || len == 0 || len > 128) {
    return;
  }

  char json[160];
  memcpy(json, data, len);
  json[len] = '\0';

  char cmd[20] = {0};
  if (!parseCmdJsonString(json, "cmd", cmd, sizeof(cmd))) {
    Serial.printf("[CMD] Payload tidak valid: %s\n", json);
    return;
  }

  lastHeartbeatMs_ = millis();
  heartbeatTimedOut_ = false;

  if (strcmp(cmd, "PING") == 0) {
    return;
  }

  // Interlock keselamatan: tolak pergerakan motor selama proses OTA aktif
  if (ota_ != nullptr && ota_->isOtaActive()) {
    if (motor_ != nullptr) {
      motor_->stopMotors();
    }
    Serial.println("[CMD] Ditolak karena OTA sedang berlangsung.");
    notifyRobotStatus();
    return;
  }

  if (strcmp(cmd, "STOP") == 0) {
    motor_->stopMotors();
    notifyRobotStatus();
    return;
  }

  int speedVal = motor_->getSpeed();
  if (parseCmdJsonInt(json, "speed", speedVal) || parseCmdJsonInt(json, "value", speedVal)) {
    if (speedVal < 0 || speedVal > 100) {
      Serial.printf("[CMD] Kecepatan di luar rentang (0-100): %d\n", speedVal);
      return;
    }
  }
  uint8_t safeSpeed = static_cast<uint8_t>(speedVal);

  if (strcmp(cmd, "FORWARD") == 0) {
    motor_->moveForward(safeSpeed);
  } else if (strcmp(cmd, "BACKWARD") == 0) {
    motor_->moveBackward(safeSpeed);
  } else if (strcmp(cmd, "LEFT") == 0) {
    motor_->turnLeft(safeSpeed);
  } else if (strcmp(cmd, "RIGHT") == 0) {
    motor_->turnRight(safeSpeed);
  } else if (strcmp(cmd, "SET_SPEED") == 0) {
    motor_->setSpeed(safeSpeed);
  } else {
    Serial.printf("[CMD] Perintah tidak dikenal (ditolak aman): %s\n", cmd);
    return;
  }

  notifyRobotStatus();
}

void BleManager::loop() {
  if (pendingDisconnectSafety_) {
    pendingDisconnectSafety_ = false;
    if (motor_ != nullptr) {
      motor_->stopMotors();
    }
    if (ota_ != nullptr) {
      ota_->onDisconnect();
    }
    BLEDevice::startAdvertising();
    Serial.println("[BLE] Advertising dimulai ulang.");
  }

  // Salin pending items keluar dari critical section
  uint8_t localCmd[160];
  size_t localCmdLen = 0;
  uint8_t localCtrl[200];
  size_t localCtrlLen = 0;
  uint8_t localData[516];
  size_t localDataLen = 0;

  portENTER_CRITICAL(&mux_);
  if (hasPendingCmd_) {
    localCmdLen = cmdLen_;
    memcpy(localCmd, cmdBuf_, localCmdLen);
    hasPendingCmd_ = false;
  }
  if (hasPendingOtaCtrl_) {
    localCtrlLen = otaCtrlLen_;
    memcpy(localCtrl, otaCtrlBuf_, localCtrlLen);
    hasPendingOtaCtrl_ = false;
  }
  if (hasPendingOtaData_) {
    localDataLen = otaDataLen_;
    memcpy(localData, otaDataBuf_, localDataLen);
    hasPendingOtaData_ = false;
  }
  portEXIT_CRITICAL(&mux_);

  if (localCmdLen > 0) {
    processCommand(localCmd, localCmdLen);
  }
  if (localCtrlLen > 0 && ota_ != nullptr) {
    ota_->handleControl(localCtrl, localCtrlLen);
  }
  if (localDataLen > 0 && ota_ != nullptr) {
    ota_->handleData(localData, localDataLen);
  }

  // Heartbeat Watchdog: hentikan motor jika client diam lebih dari HEARTBEAT_TIMEOUT_MS
  if (deviceConnected_ && (ota_ == nullptr || !ota_->isOtaActive())) {
    if ((millis() - lastHeartbeatMs_) > HEARTBEAT_TIMEOUT_MS) {
      if (motor_ != nullptr && motor_->isMoving()) {
        motor_->stopMotors();
        notifyRobotStatus();
        Serial.println("[SAFETY] Heartbeat timeout -> motor dihentikan.");
      }
      heartbeatTimedOut_ = true;
    }
  }
}

void BleManager::notifySensors(const SensorReading& reading) {
  if (charSensors_ == nullptr) return;
  char payload[192];
  SensorManager::toJson(reading, payload, sizeof(payload));
  charSensors_->setValue(reinterpret_cast<uint8_t*>(payload), strlen(payload));
  if (deviceConnected_) {
    charSensors_->notify();
  }
}

void BleManager::notifyRobotStatus() {
  if (charStatus_ == nullptr || motor_ == nullptr) return;
  char payload[128];
  bool otaBusy = (ota_ != nullptr && ota_->isOtaActive());
  snprintf(payload, sizeof(payload),
           "{\"state\":\"%s\",\"speed\":%u,\"ota\":%s,\"hb_timeout\":%s}",
           motor_->getStateName(),
           static_cast<unsigned>(motor_->getSpeed()),
           otaBusy ? "true" : "false",
           heartbeatTimedOut_ ? "true" : "false");
  charStatus_->setValue(reinterpret_cast<uint8_t*>(payload), strlen(payload));
  if (deviceConnected_) {
    charStatus_->notify();
  }
}

void BleManager::notifyOtaStatus(const char* jsonMsg) {
  if (charOtaStatus_ == nullptr || jsonMsg == nullptr) return;
  charOtaStatus_->setValue(
      const_cast<uint8_t*>(reinterpret_cast<const uint8_t*>(jsonMsg)),
      strlen(jsonMsg));
  if (deviceConnected_) {
    charOtaStatus_->notify();
  }
}

// ============================================================================
// 6. ENTRY POINT ARDUINO (GLOBAL INSTANCES, SETUP, LOOP)
// ============================================================================

MotorController motorController;
SensorManager sensorManager;
OtaManager otaManager;
BleManager bleManager;

void setup() {
  Serial.begin(115200);
  delay(200);
  Serial.println();
  Serial.println("============================================");
  Serial.printf("Robot Sampah Firmware v%s\n", FIRMWARE_VERSION);
  Serial.printf("Target Board: %s\n", HARDWARE_BOARD_NAME);
  Serial.println("============================================");

  // 1. Keselamatan: Inisialisasi motor dulu agar seluruh output dipaksa STOP
  motorController.init();

  // 2. Inisialisasi sensor kualitas air
  sensorManager.init();

  // 3. Inisialisasi BLE & OTA Manager
  otaManager.init(&motorController, [](const char* msg) {
    bleManager.notifyOtaStatus(msg);
  });
  bleManager.init(&motorController, &sensorManager, &otaManager);
}

void loop() {
  // Proses antrean perintah BLE, OTA, dan watchdog heartbeat
  bleManager.loop();

  // Proses timeout & reboot terjadwal OTA
  otaManager.loop();

  // Baca sensor secara non-blocking sesuai interval (di-pause saat OTA aktif)
  if (!otaManager.isOtaActive()) {
    SensorReading reading;
    if (sensorManager.update(reading)) {
      bleManager.notifySensors(reading);
    }
  }

  delay(2);
}
