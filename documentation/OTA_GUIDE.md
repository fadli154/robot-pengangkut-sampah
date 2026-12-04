# Panduan Pembaruan Firmware ESP32 (USB Pertama & BLE OTA)

Fitur **BLE OTA** memungkinkan pembaruan firmware `RobotSampah.ino` secara nirkabel dari aplikasi Android setelah setup awal melalui kabel USB dilakukan **satu kali**.

> **Penting:** Bootloader dan tabel partisi OTA (`partitions.csv`) **hanya dapat disiapkan lewat upload USB pertama kali**. Setelah tabel partisi OTA terpasang di ESP32, seluruh pembaruan kode berikutnya dapat dilakukan lewat BLE OTA tanpa kabel USB.

---

## Bagian A — Upload Pertama Melalui Kabel USB

1. **Siapkan Arduino IDE:**
   - Instal board package **esp32 by Espressif Systems** melalui *Boards Manager*.
   - Instal library **OneWire** dan **DallasTemperature** melalui *Library Manager*.
2. **Buka Proyek Firmware:**
   - Buka `firmware/RobotSampah/RobotSampah.ino` di Arduino IDE.
3. **Konfigurasi Board & Partisi OTA:**
   - `Tools → Board → esp32 → ESP32 Dev Module` (atau `NodeMCU-32S`).
   - `Tools → Partition Scheme → Minimal SPIFFS (1.9MB APP with OTA/190KB SPIFFS)` *(membuat 2 slot aplikasi OTA ~1,9 MB dan partisi `otadata`)*.
   - `Tools → Upload Speed → 921600` (turunkan ke `115200` jika gagal upload).
4. **Putus Suplai Eksternal Sementara (Keselamatan):**
   - Cabut baterai / nonaktifkan buck converter saat menyambung USB Type-C ke PC agar tidak ada konflik dua sumber daya 5V.
5. **Upload & Verifikasi:**
   - Pilih Port COM yang sesuai lalu klik **Upload**.
   - Buka **Serial Monitor** (`115200` baud) dan pastikan muncul:
     `[BLE] Siap & advertising sebagai: ROBOT-SAMPAH-ESP32`.

---

## Bagian B — Menghasilkan File Binary (`.bin`) untuk Update Berikutnya

1. Ubah kode firmware sesuai kebutuhan (misalnya ubah `#define FIRMWARE_VERSION "1.0.1"` di `config.h`).
2. Di Arduino IDE, klik **Sketch → Export Compiled Binary** (`Ctrl + Alt + S`).
3. Buka folder `build/` di samping `RobotSampah.ino`.
4. Ambil file **`RobotSampah.ino.bin`** (ukuran umumnya ~800 KB – 1,3 MB).
   - *Jangan* memilih file `.bootloader.bin` atau `.partitions.bin`.
5. Kirim file `.bin` tersebut ke HP Android (melalui kabel data, Google Drive, atau penyimpanan lokal HP).

---

## Bagian C — Menjalankan Pembaruan melalui Aplikasi Flutter (BLE OTA)

1. Pastikan baterai robot memiliki daya yang cukup dan motor roda berada di permukaan aman (tidak sedang melaju).
2. Buka aplikasi **ROBOT SAMPAH CONTROLLER** di Android.
3. Ketuk **Scan & Hubungkan**, lalu pilih **`ROBOT-SAMPAH-ESP32`**.
4. Setelah status **Terhubung**, buka menu **Pembaruan Firmware OTA** (ikon update di kanan atas atau tombol di bagian bawah).
5. Periksa **Versi Firmware Saat Ini** (misalnya `1.0.0`).
6. Ketuk **Pilih File Firmware (.bin)** dan pilih file `.bin` baru. Aplikasi otomatis memvalidasi:
   - Ekstensi `.bin` dan tidak kosong.
   - Magic byte header ESP32 (`0xE9`).
   - Ukuran tidak melebihi kapasitas partisi OTA ESP32.
7. Ketuk **Mulai Pembaruan OTA**.
   - **JANGAN matikan robot atau tutup aplikasi** selama progress bar berjalan.
   - Motor roda otomatis dikunci oleh aplikasi maupun firmware ESP32 selama proses berlangsung.
8. Tunggu hingga status berurutan mencapai **Memverifikasi firmware → Restart ESP32 → Pembaruan berhasil**.
9. ESP32 akan restart otomatis (~1–2 detik). Kembali ke halaman utama, tekan **Scan & Hubungkan**, lalu masuk lagi ke **Firmware OTA** untuk memastikan **Versi Firmware Saat Ini** sudah berubah ke versi baru (mis. `1.0.1`).

---

## Bagian D — Recovery Jika Pembaruan Gagal

Karena sistem menggunakan **dual OTA partition (`app0` dan `app1`)**, ESP32 **tidak akan melakukan boot** ke firmware yang rusak atau gagal diverifikasi CRC32:
- Jika transfer terputus di tengah jalan (BLE putus, baterai lemah, atau pengguna membatalkan), ESP32 memanggil `Update.abort()` dan **tetap menjalankan firmware lama** yang masih utuh di partisi aktif. Anda cukup mengulang proses BLE OTA.
- Jika dalam skenario ekstrem firmware baru lolos CRC namun memiliki bug logika (misalnya BLE gagal init sehingga tidak bisa dikoneksi lagi), hubungkan kembali ESP32 ke PC melalui **kabel USB** dan lakukan upload ulang lewat Arduino IDE.

---

## Bagian E — Catatan Keamanan OTA Saat Ini

Implementasi OTA pada versi awal ini telah mencakup:
- Validasi ukuran terhadap partisi target.
- Validasi magic byte (`0xE9`) dan integritas **CRC32** sebelum aktivasi boot partisi baru.
- Penomoran urutan chunk (`seq`) dan interlock penghentian motor.

**Keterbatasan yang perlu diketahui:**
- Belum menerapkan **ESP32 Secure Boot V2**, **Flash Encryption**, maupun **Digital Signature (ECDSA/RSA)** pada binary `.bin`, serta karakteristik BLE belum menggunakan *pairing/bonding* ber-PIN. Artinya, perangkat lain di jarak jangkauan BLE secara teoritis dapat terhubung jika mengetahui UUID protokol. Untuk penggunaan di lingkungan publik/produksi di masa depan, disarankan mengaktifkan BLE security bonding dan verifikasi tanda tangan digital firmware.
