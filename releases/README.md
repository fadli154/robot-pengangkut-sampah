# Releases Firmware Robot Sampah

Folder ini disediakan untuk menyimpan file binary hasil kompilasi firmware ESP32 (`.bin`) yang siap diunggah melalui fitur **Firmware OTA** di aplikasi Flutter **Robot Sampah Controller**.

## Cara Menghasilkan File `.bin` dari Arduino IDE

1. Buka `firmware/RobotSampah/RobotSampah.ino` di Arduino IDE.
2. Pilih board: **ESP32 Dev Module** (atau **NodeMCU-32S**).
3. Pastikan **Partition Scheme** mendukung OTA dual-slot (gunakan `partitions.csv` atau pilih *Minimal SPIFFS (1.9MB APP with OTA/190KB SPIFFS)*).
4. Klik menu **Sketch → Export Compiled Binary** (atau tekan `Ctrl + Alt + S`).
5. Salin file `RobotSampah.ino.bin` (bukan `.bootloader.bin` maupun `.partitions.bin`) ke folder ini dengan penamaan versi yang jelas, misalnya:
   - `RobotSampah_v1.0.1.bin`

> **Catatan:** Folder ini sengaja tidak menyertakan file `.bin` palsu/placeholder. Hanya simpan file `.bin` asli hasil kompilasi Arduino IDE / ESP32 toolchain.
