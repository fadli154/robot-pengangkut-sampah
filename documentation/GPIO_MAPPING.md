# Pemetaan Pin GPIO — NodeMCU-32S (ESP32-WROOM-32)

Seluruh pin di bawah ini dipilih dengan mempertimbangkan karakteristik internal ESP32-WROOM-32 agar **bebas konflik** saat boot, flashing USB, pembacaan ADC saat BLE aktif, dan operasi PWM motor.

---

## Tabel Pin Assignment Lengkap

| Nama Komponen | Pin Komponen | GPIO ESP32 | Fungsi | Level Tegangan | Catatan Keselamatan |
|---|---|---|---|---|---|
| **L298N (Motor Roda Kiri)** | `ENA` | **GPIO 25** | PWM Kecepatan Motor Kiri | 3,3V Logika (Output) | Aman untuk PWM (LEDC 20 kHz). Bukan strapping pin. |
| **L298N (Motor Roda Kiri)** | `IN1` | **GPIO 26** | Arah Motor Kiri A | 3,3V Logika (Output) | Dipaksa `LOW` saat boot & saat BLE putus. |
| **L298N (Motor Roda Kiri)** | `IN2` | **GPIO 27** | Arah Motor Kiri B | 3,3V Logika (Output) | Dipaksa `LOW` saat boot & saat BLE putus. |
| **L298N (Motor Roda Kanan)** | `IN3` | **GPIO 18** | Arah Motor Kanan A | 3,3V Logika (Output) | Aman, tidak mengganggu boot atau SPI flash. |
| **L298N (Motor Roda Kanan)** | `IN4` | **GPIO 19** | Arah Motor Kanan B | 3,3V Logika (Output) | Aman, tidak mengganggu boot atau SPI flash. |
| **L298N (Motor Roda Kanan)** | `ENB` | **GPIO 23** | PWM Kecepatan Motor Kanan | 3,3V Logika (Output) | Aman untuk PWM (LEDC 20 kHz). |
| **Turbidity Sensor** | `AO` (Analog Out) | **GPIO 34** | Pembacaan ADC1 (`ADC1_CH6`) | **Maks. 3,3V** (Input-Only) | **WAJIB voltage divider** jika modul disuplai 5V dan output > 3,3V. |
| **TDS Meter V1.0** | `A` / `AO` | **GPIO 35** | Pembacaan ADC1 (`ADC1_CH7`) | **Maks. 3,3V** (Input-Only) | Cek output maks. modul dengan multimeter; pakai divider jika > 3,3V. |
| **DS18B20** | `DATA` (Kuning/Putih) | **GPIO 22** | Bus OneWire Digital | 3,3V (Open-Drain) | **WAJIB resistor pull-up 4,7 kΩ** dari GPIO 22 ke `3V3`. |
| **2× Motor Konveyor** | `+` / `-` | **TIDAK ADA** | Kontrol Saklar Fisik | Tegangan Baterai | **TIDAK dihubungkan ke ESP32.** |
| **Common Ground** | `GND` | **GND** | Referensi Ground Bersama | 0V | Hubungkan GND Buck 5V, L298N, dan seluruh sensor ke GND ESP32. |

---

## Alasan Teknis Pemilihan Pin (Mengapa Pin Tertentu Dihindari)

1. **Menghindari Pin Strapping Boot (`GPIO 0, 2, 5, 12, 15`):**
   - `GPIO 12` menentukan tegangan flash (jika tertarik HIGH saat boot, ESP32 gagal boot).
   - `GPIO 0` & `GPIO 2` memengaruhi mode download bootloader.
   - `GPIO 15` mengontrol log bootloader.
   - Karena driver L298N bisa memberi bias pada pin saat boot, seluruh pin strapping tidak digunakan.
2. **Menghindari Pin SPI Flash Internal (`GPIO 6–11`):**
   - Terhubung langsung ke chip flash internal ESP32-WROOM-32; penggunaan pin ini menyebabkan crash/bootloop.
3. **Menghindari UART0 Serial/USB (`GPIO 1 / TX0`, `GPIO 3 / RX0`):**
   - Tetap dikosongkan agar upload USB dan Serial Monitor (`115200 bps`) berjalan bersih tanpa gangguan.
4. **Menggunakan `ADC1` (`GPIO 34, 35`) bukan `ADC2` (`GPIO 0, 2, 4, 12–15, 25–27`):**
   - `GPIO 34` dan `GPIO 35` adalah pin **input-only** pada unit `ADC1` yang selalu bebas dipakai saat radio BLE/Wi-Fi aktif, serta tidak memiliki internal pull-up/pull-down yang membebani sensor analog.
5. **Kesesuaian `L298N` dengan Logika 3,3V ESP32:**
   - L298N menerima tegangan logika `HIGH` mulai ~2,3V, sehingga sinyal `3,3V` dari ESP32 dapat mengendalikan `IN1–IN4`, `ENA`, dan `ENB` dengan baik. Pastikan jumper `ENA` dan `ENB` pada modul L298N **DILEPAS** sebelum kabel PWM (`GPIO 25` & `GPIO 23`) dipasang.
