# Sistem Daya dan Keselamatan Listrik

Dokumen ini menjelaskan rancangan pemisahan jalur daya dan rumus perhitungan komponen proteksi. Karena spesifikasi aktual baterai, motor roda, dan motor konveyor belum diberikan, seluruh nilai Ampere/AWG ditandai **BELUM TERVERIFIKASI** hingga dilakukan pengukuran atau pengecekan datasheet.

---

## 1. Pemisahan Tiga Jalur Daya (Power Rails)

1. **Jalur 1 — Motor Roda (`L298N`):**
   - Mengambil daya langsung dari terminal baterai melalui **Fuse Jalur 1**.
   - Arus tinggi motor roda **tidak boleh** melewati pin `VIN` ESP32 maupun breadboard.
2. **Jalur 2 — Motor Konveyor (Saklar Fisik):**
   - Mengambil daya langsung dari baterai melalui **Fuse Jalur 2 → Saklar ON/OFF fisik → 2× Motor Konveyor paralel**.
   - Sepenuhnya terisolasi dari kendali mikrokontroler ESP32.
3. **Jalur 3 — ESP32 dan Sensor:**
   - Mengambil daya dari baterai melalui **Fuse Jalur 3 → Buck Converter Step-Down 5V (minimal 2A–3A kontinu)** → pin `VIN / 5V` NodeMCU-32S.
   - Menggunakan buck converter terpisah mencegah ESP32 mengalami *brownout reset* (tegangan anjlok) saat motor roda atau konveyor mulai berputar (*inrush/stall current*).

---

## 2. Peringatan Tegangan Baterai ("7V" / Nominal vs Tegangan Penuh)

Jangan pernah mengasumsikan baterai berlabel `7V` atau `7,4V` hanya memiliki tegangan maksimum `7V`:

| Jenis Baterai | Tegangan Nominal | Tegangan Penuh (Full Charge) | Tegangan Kosong Aman (Cut-off) |
|---|---|---|---|
| **Li-Ion / LiPo 2S** | 7,2V / 7,4V | **8,4V** | ~6,0V – 6,4V |
| **Li-Ion / LiPo 3S** | 11,1V | **12,6V** | ~9,0V – 9,6V |
| **LiFePO4 2S** | 6,4V | **7,3V** | ~5,0V |
| **Aki Kering / SLA 12V** | 12,0V | **13,8V – 14,4V** | ~10,8V |

- **Aturan Wajib:** Pastikan tegangan maksimum (full charge) baterai masih berada di bawah batas input maksimum **Buck Converter**, **L298N** (maks. ~35V–46V tergantung varian modul; batas aman L298N disarankan ≤ 24V dengan jumper 5V dilepas di atas 12V), **kapasitor**, dan **tegangan kerja motor**.
- **Aturan Seri/Paralel:** Jangan menyusun sel baterai secara seri/paralel tanpa memastikan kesamaan tipe/kapasitas/umur sel serta memasang **BMS (Battery Management System)** yang sesuai.

---

## 3. Rumus Perhitungan Komponen (`BELUM TERVERIFIKASI`)

Isi variabel berikut setelah membaca label atau mengukur motor & baterai Anda:
- $I_{\text{roda\_nom}}$, $I_{\text{roda\_stall}}$: Arus nominal & stall satu motor roda (Ampere).
- $I_{\text{konv\_nom}}$, $I_{\text{konv\_stall}}$: Arus nominal & stall satu motor konveyor (Ampere).
- $V_{\text{bat\_max}}$: Tegangan baterai saat terisi penuh (Volt).

### A. Kelayakan Driver Motor L298N
- Batas arus kontinu L298N ≈ **2 A per channel** (puncak sesaat 3 A dengan heatsink baik, namun drop tegangan internal besar: ~1,8 V – 3,2 V).
- **Syarat layak:**
  $$I_{\text{roda\_stall}} \le 2{,}0\text{ A}$$
- Jika $I_{\text{roda\_stall}} > 2{,}5\text{ A}$, **L298N akan cepat panas, mengalami thermal shutdown, atau rusak**. Rekomendasi pengganti: driver berbasis MOSFET seperti **BTS7960 (43A)** atau **Cytron MD10C / MD13S**.

### B. Penentuan Nilai Fuse (Sekering DC)
- **Jalur Konveyor (2 motor paralel):**
  $$I_{\text{konv\_total}} = 2 \times I_{\text{konv\_nom}}$$
  $$\text{Rating Fuse Konveyor} \approx 1{,}25 \times I_{\text{konv\_total}} \quad \text{(di bawah batas kabel & arus stall hubung singkat)}$$
- **Jalur Motor Roda:**
  $$\text{Rating Fuse Roda} \approx 1{,}25 \times (2 \times I_{\text{roda\_nom}})$$
- **Jalur Buck Converter + ESP32 + Sensor:**
  - Konsumsi ESP32 (BLE aktif) + sensor rata-rata ~0,25 A – 0,5 A (puncak ~0,8 A).
  - Fuse input sebelum Buck Converter: umumnya **1 A – 2 A** (tergantung tegangan baterai dan efisiensi buck).
- **Posisi Wajib:** Pasang fuse **sedekat mungkin** ke terminal positif (`+`) baterai.

### C. Pemilihan Rating Saklar Fisik Konveyor
- Pastikan tertulis **rating arus DC** (bukan hanya AC, karena busur api DC lebih sulit padam dibanding AC):
  $$I_{\text{saklar\_DC}} \ge 1{,}5 \times (2 \times I_{\text{konv\_nom}})$$
  $$V_{\text{saklar\_DC}} \ge V_{\text{bat\_max}}$$

### D. Ukuran Kabel (AWG)
- Gunakan acuan aman kerapatan arus kabel otomotif/robotika DC:
  - Total arus ≤ 5 A → minimal **20 AWG** (~0,5 mm²)
  - Total arus 5–10 A → minimal **16–18 AWG** (~0,8–1,3 mm²)
  - Total arus 10–20 A → minimal **14 AWG** (~2,0 mm²)

### E. Kapasitor Decoupling & Proteksi Induktif
- **Rating Tegangan Kapasitor:**
  $$V_{\text{cap}} \ge 2 \times V_{\text{bat\_max}}$$
  *(Contoh: jika $V_{\text{bat\_max}} = 12{,}6\text{ V}$, gunakan kapasitor minimal **25 V** atau **35 V**).*
- Pasang kapasitor elektrolit **470 µF – 1000 µF** + keramik **100 nF** di terminal input daya L298N, serta **100 µF + 100 nF** di dekat pin `5V/VIN` ESP32.

---

## 4. Aturan Grounding dan Kabel

1. **Star Grounding (Satu Titik Referensi):** Gabungkan negatif baterai, GND L298N, GND Buck Converter, GND ESP32, dan GND sensor ke satu simpul ground yang kokoh agar arus balik motor tidak menggeser referensi ADC sensor.
2. **Pisahkan Jalur Fisik Kabel:** Jangan mengikat kabel daya motor berdekatan/sejajar panjang dengan kabel sensor analog (`GPIO 34`, `GPIO 35`) dan kabel `OneWire` (`GPIO 22`) untuk mencegah interferensi elektromagnetik (EMI).
3. **Larangan Multi-Suplai ESP32:** Jangan mencolokkan kabel USB tipe-C ke PC bersamaan saat Buck Converter masih memberi daya ke pin `5V/VIN` ESP32 (kecuali board terbukti memiliki dioda pemblokir balik yang aman, atau putus sementara kabel `5V` buck saat flashing USB).
