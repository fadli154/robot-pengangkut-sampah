# Firmware ESP32 — Robot Sampah (`RobotSampah.ino`)

Firmware ini dirancang untuk **NodeMCU-32S (ESP32-WROOM-32, 38-pin, USB Type-C)** menggunakan Arduino Framework.

> **PERINGATAN CHIP:** Firmware ini menggunakan Bluetooth Low Energy (BLE) dan **tidak kompatibel** dengan board ESP32-S2 (karena ESP32-S2 tidak memiliki hardware Bluetooth/BLE).

## Library Arduino yang Diperlukan

Instal library berikut melalui **Arduino IDE → Library Manager**:
1. **OneWire** (oleh Jim Studt / Paul Stoffregen)
2. **DallasTemperature** (oleh Miles Burton)

Library BLE (`BLEDevice`, `BLEServer`, `BLE2902`) dan OTA (`Update`, `esp_ota_ops`) sudah tersedia bawaan di board package **esp32 by Espressif Systems** (mendukung Core 2.0.x dan Core 3.x).

## Konfigurasi Arduino IDE sebelum Upload USB Pertama

1. Buka `RobotSampah.ino` di Arduino IDE via **File → Open**, atau *copy-paste* seluruh isi `RobotSampah.ino` ke *sketch* baru di Arduino IDE (file ini sudah bersifat *all-in-one* / tunggal tanpa file `.h`/`.cpp` terpisah).
2. Pilih Board: **Tools → Board → esp32 → ESP32 Dev Module** (atau **NodeMCU-32S**).
3. Pilih Partition Scheme yang menyediakan 2 slot OTA:
   - **Tools → Partition Scheme → Minimal SPIFFS (1.9MB APP with OTA/190KB SPIFFS)**
   - *(Atau salin `partitions.csv` di folder ini ke folder sketch jika menggunakan board custom/PlatformIO).*
4. Pilih Port COM tempat ESP32 terpasang.
5. Klik **Upload**.
6. Buka **Serial Monitor** pada baud rate **115200** untuk memastikan muncul pesan:
   `[BLE] Siap & advertising sebagai: ROBOT-SAMPAH-ESP32`.

## Cara Export Binary untuk BLE OTA Berikutnya

1. Ubah kode (misalnya naikkan `FIRMWARE_VERSION` di bagian atas `RobotSampah.ino` menjadi `"1.0.1"`).
2. Klik **Sketch → Export Compiled Binary**.
3. Ambil file `RobotSampah.ino.bin` dari folder `build/` di samping sketch, kirim ke smartphone Android, lalu unggah melalui menu **Firmware OTA** di aplikasi Flutter.
