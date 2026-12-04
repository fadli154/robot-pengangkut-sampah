# Panduan Pengujian Bertahap — Robot Sampah

Lakukan pengujian **secara berurutan dari tahap 1 ke tahap 6**. Jangan langsung memasang baterai penuh dengan beban mekanik sebelum setiap subsistem lulus uji.

---

## Tahap 1 — Pemeriksaan Fisik & Tegangan (Tanpa ESP32 Terpasang)

- [ ] Pastikan chip di modul NodeMCU-32S bertuliskan **ESP32-WROOM-32** (bukan ESP32-S2).
- [ ] Ukur tegangan penuh baterai dengan multimeter dan catat nilai sebenarnya.
- [ ] Uji **Buck Converter** tanpa beban: putar trimpot (jika tipe adjustable) hingga output tepat **5,00 V** sebelum disambungkan ke ESP32.
- [ ] Periksa kontinuitas **Common Ground** antara baterai (-), L298N GND, Buck GND, dan ESP32 GND.
- [ ] Lepas jumper `ENA` dan `ENB` pada modul L298N.

---

## Tahap 2 — Uji Rangkaian Konveyor (Terpisah dari ESP32)

- [ ] Pasang fuse konveyor di dekat kutub positif baterai.
- [ ] Dengan posisi saklar OFF, pastikan tegangan di terminal motor konveyor **0 V**.
- [ ] Nyalakan saklar ON sebentar (tanpa beban sampah): kedua motor konveyor harus berputar bersamaan.
- [ ] Pastikan kabel, saklar, dan motor tidak panas berlebih serta arah putaran konveyor sesuai kebutuhan pengangkutan sampah (jika terbalik, tukar kabel `+` dan `-` motor yang terbalik).

---

## Tahap 3 — Uji Firmware ESP32 & BLE (Via USB, Motor Roda Terangkat / Lepas Beban)

- [ ] Upload `RobotSampah.ino` via USB, buka Serial Monitor (`115200`).
- [ ] Pastikan muncul `[BLE] Siap & advertising sebagai: ROBOT-SAMPAH-ESP32`.
- [ ] Buka aplikasi **ROBOT SAMPAH CONTROLLER** di Android.
- [ ] Uji skenario koneksi:
  1. Scan & Connect ke `ROBOT-SAMPAH-ESP32`.
  2. Cek status berubah menjadi **Terhubung** dan versi firmware tampil (`1.0.0`).
  3. Putuskan koneksi (Disconnect) → cek ESP32 kembali advertising.
  4. Hubungkan ulang (Reconnect) → cek motor tetap dalam kondisi **STOP**.

---

## Tahap 4 — Uji Polaritas dan Arah Motor Roda (Roda Menggantung di Udara!)

> **Wajib:** Angkat sasis robot sehingga roda tidak menyentuh lantai selama uji pertama.

1. Atur slider kecepatan ke **30%–50%**.
2. Tekan dan tahan tombol **MAJU**:
   - Kedua roda harus berputar maju.
   - *Jika roda kiri mundur:* tukar kabel `OUT1` dan `OUT2` pada L298N.
   - *Jika roda kanan mundur:* tukar kabel `OUT3` dan `OUT4` pada L298N.
3. Lepas tombol **MAJU** → kedua roda harus berhenti seketika (`STOP`).
4. Tekan dan tahan **MUNDUR** → kedua roda berputar mundur.
5. Tekan dan tahan **KIRI** → roda kiri berhenti, roda kanan berputar maju (robot berbelok ke kiri).
6. Tekan dan tahan **KANAN** → roda kanan berhenti, roda kiri berputar maju (robot berbelok ke kanan).
7. Tekan tombol **STOP** → kedua motor segera berhenti.
8. Uji **Heartbeat Timeout Safety**: tekan dan tahan arah, lalu matikan Bluetooth HP secara mendadak → dalam ≤ 4 detik kedua motor roda di ESP32 **wajib berhenti otomatis**.

---

## Tahap 5 — Uji Tiga Sensor Air

1. **Sebelum menyambung ke GPIO 34 & 35:** ukur tegangan output analog Turbidity dan TDS saat disuplai. Pastikan **≤ 3,3 V** (gunakan voltage divider jika > 3,3 V).
2. Sambungkan **DS18B20** ke GPIO 22 dengan pull-up **4,7 kΩ ke 3,3 V**.
3. Pastikan kartu sensor di aplikasi menampilkan:
   - **Turbidity:** nilai ADC & Voltase berubah saat air dibuat keruh (label belum dikalibrasi NTU).
   - **TDS:** nilai ppm berubah saat dicelupkan ke air garam ringan vs air bersih.
   - **Temperatur:** nilai °C akurat terhadap suhu ruang/air hangat.
4. Uji lepas kabel `DATA` DS18B20 → aplikasi **wajib menampilkan `"Sensor tidak tersedia"`**, bukan `0` atau `-127`.

---

## Tahap 6 — Uji Pembaruan Firmware BLE OTA

1. Naikkan `FIRMWARE_VERSION` di `config.h` menjadi `"1.0.1"`, jalankan **Sketch → Export Compiled Binary**.
2. Kirim `RobotSampah.ino.bin` ke HP Android.
3. Hubungkan BLE ke robot, buka menu **Firmware OTA**, pilih file `.bin`.
4. Uji **Mulai Pembaruan OTA** sampai selesai (`Pembaruan berhasil`) dan ESP32 restart.
5. Hubungkan ulang BLE dan verifikasi versi berubah menjadi **`1.0.1`**.
6. *(Opsional)* Uji skenario gagal yang aman: pilih file non-`.bin` atau tekan **Batalkan** di tengah transfer → pastikan firmware lama (`1.0.1`) tetap berjalan normal.
