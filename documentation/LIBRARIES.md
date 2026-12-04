# Audit Library & Dependensi Proyek

Seluruh library berikut dipilih setelah memverifikasi kompatibilitas SDK, status pemeliharaan, kesesuaian protokol, dan lisensi.

---

## 1. Dependensi Aplikasi Flutter (`pubspec.yaml`)

| Paket | Versi Terpasang | Fungsi | Dokumentasi Resmi | Lisensi |
|---|---|---|---|---|
| **flutter_reactive_ble** | `^5.6.0` | Scan, koneksi BLE, negosiasi MTU, read, write, dan notifikasi GATT | https://pub.dev/packages/flutter_reactive_ble | MIT / BSD-style (Philips Hue) |
| **file_picker** | `^13.4.1` | Memilih file `.bin` firmware dari penyimpanan Android | https://pub.dev/packages/file_picker | MIT |
| **flutter_riverpod** | `^3.5.0` | State management reaktif dan manajemen lifecycle subscription | https://pub.dev/packages/flutter_riverpod | MIT |
| **permission_handler** | `^13.0.2` | Meminta dan memeriksa izin runtime Bluetooth Android 12+ & legacy | https://pub.dev/packages/permission_handler | MIT |
| **flutter_lints** | `^6.0.0` | Pemeriksaan kualitas dan aturan lint resmi Dart/Flutter | https://pub.dev/packages/flutter_lints | BSD-3-Clause |

---

## 2. Dependensi Firmware ESP32 (Arduino Framework)

| Library | Sumber / Versi | Fungsi | Dokumentasi Resmi | Lisensi |
|---|---|---|---|---|
| **BLEDevice / BLEServer / BLE2902** | Bawaan `arduino-esp32` (Core 2.x & 3.x) | Stack GATT BLE Server ESP32 | https://docs.espressif.com/projects/arduino-esp32/ | Apache-2.0 / LGPL-2.1 |
| **Update & esp_ota_ops** | Bawaan `arduino-esp32` / ESP-IDF | Penulisan flash dual-OTA (`app0`/`app1`) & validasi partisi | https://docs.espressif.com/projects/esp-idf/en/latest/esp32/api-reference/system/ota.html | Apache-2.0 |
| **OneWire** | Arduino Library Manager (v2.3.8+) | Komunikasi protokol 1-wire untuk DS18B20 | https://github.com/PaulStoffregen/OneWire | MIT |
| **DallasTemperature** | Arduino Library Manager (v3.11.0+) | Pembacaan suhu terstruktur sensor DS18B20 | https://github.com/milesburton/Arduino-Temperature-Control-Library | MIT |

---

## 3. Catatan Audit Library BLE OTA (`arduino-esp32-ble-ota`)

Pada tahap audit, library pihak ketiga `fbiego/ESP32_BLE_OTA_Arduino` dievaluasi dan **tidak dipilih** karena alasan teknis berikut:
1. Dirancang untuk Arduino-ESP32 Core 2.x dan sering mengalami error kompilasi pada **Arduino-ESP32 Core 3.x** (ESP-IDF 5.x) akibat perubahan API BLE internal.
2. Tidak menyediakan implementasi klien Flutter resmi berbasis `flutter_reactive_ble`.

**Solusi yang Diimplementasikan:**
Membangun `OtaManager` ([ota_manager.cpp](../firmware/RobotSampah/ota_manager.cpp)) langsung di atas API resmi Espressif (`Update.h` dan `esp_ota_ops.h`) yang berpasangan 1-ke-1 dengan `OtaController` ([ota_controller.dart](../flutter_app/lib/features/firmware/logic/ota_controller.dart)) di Flutter menggunakan UUID, framing chunk biner 4-byte sequence number, ACK per paket, dan verifikasi CRC32 yang sama persis.
