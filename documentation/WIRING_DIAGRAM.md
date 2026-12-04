# Diagram Pengkabelan (Wiring Diagram) — Robot Sampah

Seluruh diagram di bawah ini dipisahkan per subsistem agar mudah dirakit dan diperiksa kesalahannya sebelum baterai dihubungkan.

> **PERINGATAN KESELAMATAN SEBELUM MERAKIT:**
> 1. Lepas semua sumber baterai saat menyambung kabel.
> 2. **Jangan pernah** menyambungkan output 5V analog sensor langsung ke pin GPIO ESP32 (batas aman ESP32 adalah **3,3V**).
> 3. **Jangan** mengalirkan arus motor roda atau konveyor melewati breadboard.
> 4. **Jangan** menyambungkan ESP32 ke USB laptop bersamaan dengan suplai eksternal 5V dari buck converter kecuali menggunakan kabel data tanpa jalur VBUS/5V atau memutus sementara jalur buck ke `VIN`.

---

## 1. ESP32 dan Driver Motor L298N (2 Motor Roda)

> Pastikan jumper **ENA** dan **ENB** pada board L298N **DILEPAS**.

```text
+-----------------------+                  +------------------------------+
|  NodeMCU-32S (ESP32)  |                  |         MODUL L298N          |
|                       |                  |                              |
|  GPIO 25 (PWM Kiri)   |----------------->| ENA                          |
|  GPIO 26              |----------------->| IN1      OUT1 o--- Motor     |
|  GPIO 27              |----------------->| IN2      OUT2 o--- Roda Kiri |
|                       |                  |                              |
|  GPIO 18              |----------------->| IN3      OUT3 o--- Motor     |
|  GPIO 19              |----------------->| IN4      OUT4 o--- Roda Kanan|
|  GPIO 23 (PWM Kanan)  |----------------->| ENB                          |
|                       |                  |                              |
|  GND                  |------+---------->| GND                          |
+-----------------------+      |           | +12V / VMS <---- Dari Fuse   |
                               |           |                  & Baterai + |
                               |           | +5V (Regulator internal)     |
                               |           |   (JANGAN hubungkan ke 3V3!) |
                               v           +------------------------------+
                        Common Ground Sistem
```

**Catatan Jumper +5V L298N:**
- Jika menggunakan **Buck Converter terpisah** untuk menyuplai ESP32 (sangat disarankan), **biarkan pin `+5V` pada L298N tidak terhubung ke ESP32** agar tidak terjadi tabrakan dua sumber 5V.
- Jumper `5V_EN` pada L298N hanya untuk menghidupkan IC logika L298N internal (jika VMS ≤ 12V). Jika baterai > 12V (mis. 3S Li-Ion penuh 12,6V–14V+), lepas jumper `5V_EN` dan suplai pin `+5V` logika L298N dari Buck Converter 5V.

---

## 2. ESP32 dan Tiga Sensor Air

### A. Turbidity Sensor (dengan Voltage Divider 5V → 3,3V)

Banyak modul Turbidity bekerja pada `VCC = 5V` dan menghasilkan output analog hingga `~4,2V–4,5V` saat air jernih. Untuk melindungi `GPIO 34` (maks. 3,3V), pasang pembagi tegangan (*voltage divider*) menggunakan **R1 = 10 kΩ** dan **R2 = 20 kΩ** (rasio `20 / (10 + 20) = 0,667`; `5V × 0,667 = 3,33V`, atau lebih aman lagi **R1 = 10 kΩ, R2 = 18 kΩ** → `5V × 0,643 = 3,21V`).

```text
Modul Turbidity (VCC = 5V dari Buck)
  [VCC] <------ +5V (Buck Converter)
  [GND] ------> GND
  [AO]  ---+
           |
         [R1 = 10 kOhm]
           |
           +---------> GPIO 34 (ADC1_CH6 ESP32)  [Tegangan aman <= 3.3V]
           |
         [R2 = 18 kOhm]
           |
          GND
```

*(Status `BELUM TERVERIFIKASI`: Ukur tegangan `AO` modul Turbidity Anda dengan multimeter pada kondisi air jernih sebelum menentukan apakah divider wajib dipasang. Jika output maksimum ≤ 3,3V tanpa beban, divider dapat disesuaikan/dilewati; jika > 3,3V, voltage divider wajib dipasang.)*

### B. TDS Meter Module V1.0

Mayoritas modul TDS Meter V1.0 menerima `VCC = 3,3V–5V` dengan rentang output analog `0 – 2,3V`.

```text
Modul TDS Meter V1.0
  [VCC / +] <--- +3.3V ESP32 (jika spesifikasi modul mendukung 3.3V)
                 ATAU +5V Buck (jika wajib 5V -> WAJIB ukur AO <= 3.3V dulu!)
  [GND / -] ---> GND
  [AO / A]  ---> GPIO 35 (ADC1_CH7 ESP32)
```

*(Status `BELUM TERVERIFIKASI`: Periksa stiker/datasheet modul TDS V1.0 yang dimiliki. Jika `AO` mampu melebihi `3,3V`, pasang voltage divider yang sama seperti Turbidity.)*

### C. DS18B20 Waterproof Temperature Sensor

```text
                    +3.3V (ESP32)
                      |
                      +----[ 4.7 kOhm Pull-up ]----+
                      |                            |
DS18B20:              v                            v
  [Merah / VCC] ----> +3.3V ESP32
  [Kuning/DATA] ---------------------------------> GPIO 22 (OneWire)
  [Hitam / GND] ---------------------------------> GND ESP32
```

---

## 3. Sistem Distribusi Daya (Tiga Jalur Terpisah)

```text
                        [ BATERAI UTAMA ]
                       (Tegangan: BELUM TERVERIFIKASI)
                        (+)              (-)
                         |                |
         +---------------+----------------+---------------+
         |               |                |               |
         v               v                v               v
   [FUSE JALUR 1]  [FUSE JALUR 2]   [FUSE JALUR 3]       GND
   (Motor Roda)     (Konveyor)      (Elektronik)       BERSAMA
         |               |                |         (Star Ground)
         v               v                v
   VMS / +12V      Saklar ON/OFF    Buck Converter
     L298N          Fisik DC          5V (Min 2-3A)
         |               |                |
         v               v                +---> VIN/5V ESP32
   2x Motor Roda   2x Motor Konveyor      +---> VCC Sensor 5V
```

---

## 4. Motor Konveyor dengan Saklar Fisik (Terpisah dari ESP32)

```text
  Baterai (+) ---> [ Fuse Konveyor ] ---> [ Saklar ON/OFF DC ] ---> (+) Motor Konveyor 1
                                                                +--> (+) Motor Konveyor 2

  Baterai (-) <----------------------------------------------------- (-) Motor Konveyor 1
                                                                <--- (-) Motor Konveyor 2

  * Pasang kapasitor keramik 100 nF + dioda flyback (jika satu arah) di dekat terminal motor
    untuk meredam lonjakan induktif & percikan bunga api pada kontak saklar.
  * TIDAK ada koneksi ke GPIO ESP32, TIDAK ada MOSFET, TIDAK ada L298N tambahan.
```

---

## 5. Integrasi Keseluruhan Sistem

```mermaid
flowchart LR
  BAT["Baterai Utama<br/>(BELUM TERVERIFIKASI)"] --> F1["Fuse Roda"] --> L298N["L298N Driver<br/>(OUT1-4 -> 2 Motor Roda)"]
  BAT --> F2["Fuse Konveyor"] --> SW["Saklar ON/OFF Fisik"] --> CONV["2x Motor Konveyor (Paralel)"]
  BAT --> F3["Fuse Logika"] --> BUCK["Buck Converter 5V"] --> ESP["NodeMCU-32S ESP32<br/>(BLE + OTA)"]

  ESP <-->|"GPIO 25,26,27,18,19,23"| L298N
  TURB["Turbidity (GPIO 34 + Divider)"] --> ESP
  TDS["TDS V1.0 (GPIO 35)"] --> ESP
  TEMP["DS18B20 (GPIO 22 + 4.7k Pull-up)"] --> ESP
  APP["Aplikasi Android Flutter<br/>(ROBOT SAMPAH CONTROLLER)"] <-->|"BLE (Kendali, Sensor, OTA)"| ESP
```
