# Inventaris Perangkat Keras — Robot Pengangkut Sampah

Dokumen ini memisahkan komponen yang sudah tersedia, komponen yang wajib dibeli untuk keselamatan dan integrasi, komponen opsional, serta parameter yang masih **BELUM TERVERIFIKASI** dan harus diukur sebelum perakitan penuh.

---

## 1. Sudah Dimiliki (Sesuai Informasi Proyek)

| No | Komponen | Jumlah | Catatan |
|---|---|---|---|
| 1 | Mikrokontroler **NodeMCU-32S ESP32 38-pin (USB Type-C)** | 1 | **WAJIB** pastikan chip bertanda **ESP32-WROOM-32** (ESP32 klasik dengan BLE), **bukan** ESP32-S2 (ESP32-S2 tidak memiliki Bluetooth/BLE). |
| 2 | Driver Motor **L298N Dual H-Bridge** | 1 | Untuk 2 motor roda (kiri & kanan). Cek arus nominal & stall motor roda terlebih dahulu. |
| 3 | Motor DC Roda | 2 | Dikendalikan oleh L298N. Spesifikasi tegangan & arus: **BELUM TERVERIFIKASI**. |
| 4 | Motor DC Konveyor | 2 | Dihubungkan paralel langsung ke baterai melalui fuse + saklar fisik. Spesifikasi tegangan & arus: **BELUM TERVERIFIKASI**. |
| 5 | Turbidity Sensor Module | 1 | Output analog (umumnya 0–4,5V pada modul 5V; wajib cek tegangan maks sebelum ke GPIO 34). |
| 6 | TDS Meter Module V1.0 | 1 | Output analog 0–2,3V (umumnya kompatibel 3,3V–5V; wajib verifikasi tipe modul aktual). |
| 7 | DS18B20 Waterproof Temperature Sensor | 1 | Sensor suhu digital OneWire tahan air. |

---

## 2. Perlu Dibeli (Wajib untuk Keselamatan & Fungsi)

| No | Komponen | Jumlah | Fungsi |
|---|---|---|---|
| 1 | **Buck Converter DC-DC Step-Down (5V, min. 2A–3A)** | 1 | Menurunkan tegangan baterai ke 5V stabil untuk pin `VIN/5V` ESP32 dan sensor (terpisah dari jalur motor). |
| 2 | **Resistor 4,7 kΩ (1/4 W)** | 1 | Resistor pull-up wajib antara pin `DATA` DS18B20 dan `3,3V` ESP32. |
| 3 | **Resistor Voltage Divider (mis. 10 kΩ dan 20 kΩ, 1/4 W)** | 1 set | Menurunkan sinyal analog 5V dari Turbidity Sensor (dan TDS jika output > 3,3V) agar aman untuk ADC ESP32 (maks. 3,3V). |
| 4 | **Saklar ON/OFF DC Heavy-Duty (Toggle / Rocker Switch)** | 1 | Saklar fisik khusus rangkaian 2 motor konveyor. Pastikan rating arus DC ≥ 1,5× total arus konveyor. |
| 5 | **Fuse Holder + Fuse (Sekering DC)** | Min. 2–3 | Proteksi arus pendek sedekat mungkin dengan kutub positif baterai (1 untuk jalur konveyor, 1 untuk jalur roda, 1 untuk jalur logika/buck). Nilai Ampere dihitung setelah arus terukur. |
| 6 | **Kapasitor Electrolytic (mis. 470 µF–1000 µF) & Ceramic 100 nF** | Beberapa | Decoupling di rail daya motor (rating tegangan ≥ 2× tegangan baterai penuh, mis. 25V/35V) dan rail 5V/3,3V ESP32. |
| 7 | **Dioda Flyback / Snubber (opsional/disarankan untuk konveyor, mis. 1N5408 / Schottky)** | 2 | Dipasang antiparalel di terminal motor konveyor (jika satu arah) untuk meredam lonjakan tegangan induktif saat saklar dimatikan. |
| 8 | **Kabel Daya (AWG sesuai arus) + Terminal Block / Konektor XT60/T-Plug** | Secukupnya | Menghubungkan baterai, fuse, saklar, L298N, dan motor tanpa melewati breadboard. |
| 9 | **Kabel Jumper Female-Female / PCB Prototype / Screw Shield ESP32** | 1 set | Koneksi sinyal GPIO yang kokoh dan tahan getaran. |

---

## 3. Opsional (Disarankan untuk Perawatan & Debugging)

- **Multimeter Digital:** Sangat disarankan untuk memeriksa tegangan penuh baterai, output buck converter (wajib tepat 5,0V sebelum dicolok ke ESP32), dan output analog sensor.
- **Saklar Utama Baterai (Main Power Switch):** Mematikan seluruh sistem robot dengan cepat.
- **Voltmeter Mini DC / Indikator Tegangan Baterai:** Memantau kondisi baterai agar tidak drop di bawah batas aman saat operasi maupun sebelum BLE OTA.
- **Enclosure / Kotak Elektronik Tahan Percikan Air:** Melindungi ESP32 dan L298N dari cipratan air sampah basah.

---

## 4. Belum Dapat Dipastikan (`BELUM TERVERIFIKASI`)

Parameter berikut **belum tersedia** dan **tidak boleh ditebak**:

1. **Identitas Fisik Chip ESP32 pada Board Anda:** Pastikan tulisan di kaleng RF modul bertuliskan `ESP32-WROOM-32` (bukan `ESP32-S2`).
2. **Jenis, Jumlah Sel, Kapasitas (mAh/Ah), dan Keberadaan BMS pada Baterai:** Menentukan tegangan penuh sebenarnya (mis. 2S Li-Ion = 8,4V saat penuh, bukan 7,0V; 3S = 12,6V; SLA 12V = 13,8V).
3. **Arus Nominal dan Arus Stall Motor Roda:** Diperlukan untuk memastikan apakah **L298N** (batas kontinyu ~2A per channel, drop tegangan ~1,8–2V) cukup atau perlu diganti ke driver MOSFET seperti **BTS7960 / TB6612FNG / Cytron MD10C**.
4. **Arus Nominal dan Arus Stall Kedua Motor Konveyor:** Diperlukan untuk menentukan nilai **Fuse**, **AWG kabel**, dan **rating DC saklar fisik**.
5. **Tegangan Output Maksimum Aktual Modul Turbidity dan TDS V1.0:** Diukur dengan multimeter saat modul disuplai sebelum disambungkan ke GPIO 34 dan GPIO 35.
