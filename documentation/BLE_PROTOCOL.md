# Protokol Bluetooth Low Energy (BLE) — Robot Sampah

Protokol ini digunakan secara identik oleh firmware ESP32 ([ble_manager.cpp](../firmware/RobotSampah/ble_manager.cpp)) dan aplikasi Flutter ([ble_uuids.dart](../flutter_app/lib/core/constants/ble_uuids.dart)).

**Nama Advertising Perangkat:** `ROBOT-SAMPAH-ESP32`

---

## 1. Tabel Layanan dan Karakteristik (GATT UUID)

| Layanan | UUID Layanan | Karakteristik | UUID Karakteristik | Properti | Fungsi |
|---|---|---|---|---|---|
| **A. Robot Control** | `7e570001-4c4f-4b41-8a10-726f626f7400` | `CMD` | `7e570002-4c4f-4b41-8a10-726f626f7400` | Write, Write No Resp | Mengirim perintah gerak, kecepatan, dan heartbeat |
| | | `STATUS` | `7e570003-4c4f-4b41-8a10-726f626f7400` | Read, Notify | Status motor, kecepatan aktif, status OTA & timeout |
| **B. Sensor Telemetry** | `7e570010-4c4f-4b41-8a10-726f626f7400` | `SENSORS` | `7e570011-4c4f-4b41-8a10-726f626f7400` | Read, Notify | Mengirim pembacaan Turbidity, TDS, dan DS18B20 |
| **C. Device Information** | `7e570020-4c4f-4b41-8a10-726f626f7400` | `INFO` | `7e570021-4c4f-4b41-8a10-726f626f7400` | Read | Versi firmware, board, dan kapasitas maks partisi OTA |
| **D. Firmware OTA** | `7e570030-4c4f-4b41-8a10-726f626f7400` | `OTA_CTRL` | `7e570031-4c4f-4b41-8a10-726f626f7400` | Write | Kontrol sesi OTA (`START`, `FINISH`, `ABORT`) |
| | | `OTA_DATA` | `7e570032-4c4f-4b41-8a10-726f626f7400` | Write, Write No Resp | Mengirim frame biner `[4B seq LE][chunk firmware]` |
| | | `OTA_STATUS` | `7e570033-4c4f-4b41-8a10-726f626f7400` | Read, Notify | ACK per chunk, status verifikasi, dan kode error OTA |

---

## 2. Format Perintah Kendali (`CMD` — JSON UTF-8)

Panjang maksimal payload: `128 byte`.

| Perintah | Contoh JSON | Validasi di ESP32 |
|---|---|---|
| Maju | `{"cmd":"FORWARD","speed":50}` | `speed` wajib `0..100`; ditolak jika OTA aktif |
| Mundur | `{"cmd":"BACKWARD","speed":50}` | `speed` wajib `0..100`; ditolak jika OTA aktif |
| Belok Kiri | `{"cmd":"LEFT","speed":50}` | Motor kiri berhenti, motor kanan maju |
| Belok Kanan | `{"cmd":"RIGHT","speed":50}` | Motor kiri maju, motor kanan berhenti |
| Stop | `{"cmd":"STOP"}` | Menghentikan kedua motor roda segera |
| Ubah Kecepatan | `{"cmd":"SET_SPEED","value":75}` | `value` wajib `0..100` |
| Heartbeat | `{"cmd":"PING"}` | Mereset timer watchdog lokal ESP32 |

Perintah di luar daftar di atas, JSON cacat, atau kecepatan `< 0` / `> 100` akan ditolak aman tanpa menggerakkan motor.

---

## 3. Format Status Robot (`STATUS` — Notify)

```json
{"state":"STOP","speed":50,"ota":false,"hb_timeout":false}
```

---

## 4. Format Telemetry Sensor (`SENSORS` — Notify tiap 2000 ms)

```json
{
  "turb_adc": 2150,
  "turb_v": 1.73,
  "turb_ok": true,
  "tds_ppm": 245.5,
  "tds_ok": true,
  "temp_c": 27.25,
  "temp_ok": true,
  "ts": 18420
}
```

- Jika sensor terputus/tidak valid, flag `*_ok` bernilai `false` dan aplikasi Flutter menampilkan `"Sensor tidak tersedia"` (tidak menampilkan angka `0` sebagai hasil valid).
- `turb_adc` dan `turb_v` dikirim apa adanya karena Turbidity belum dikalibrasi ke **NTU**.

---

## 5. Format Informasi Perangkat (`INFO` — Read)

```json
{"fw":"1.0.0","hw":"ESP32-WROOM-32","board":"NodeMCU-32S (ESP32-WROOM-32)","ota_max":1966080}
```

---

## 6. Mekanisme Heartbeat dan Keselamatan

1. Aplikasi Flutter mengirim `{"cmd":"PING"}` setiap **1500 ms** selama terhubung.
2. ESP32 memiliki watchdog timeout lokal **4000 ms**. Jika tidak ada perintah/PING baru selama > 4000 ms, ESP32 otomatis memanggil `stopMotors()`.
3. Saat BLE disconnect atau aplikasi masuk ke background/pause, kedua motor roda langsung dihentikan (`STOP`).
4. Setelah reconnect, motor tetap dalam kondisi `STOP` sampai pengguna menekan tombol arah baru.

---

## 7. Protokol BLE OTA (`OTA_CTRL`, `OTA_DATA`, `OTA_STATUS`)

1. **Mulai (`OTA_CTRL`):** `{"op":"START","size":985600,"crc32":3182941021}`
   - ESP32 menghentikan motor, memeriksa ukuran terhadap `ota_max`, menjalankan `Update.begin()`, lalu mengirim notifikasi `{"st":"READY","chunk":200}`.
2. **Transfer Chunk (`OTA_DATA` — Biner):**
   - Byte `0..3`: `uint32` Little-Endian nomor urut chunk (`seq` dimulai dari `0`).
   - Byte `4..N`: potongan firmware `.bin` (maks. 200 byte per paket).
   - ESP32 memverifikasi `seq == expectedSeq`, menulis ke flash OTA non-aktif, lalu mengirim `{"st":"ACK","seq":0,"rx":200}`.
3. **Selesai (`OTA_CTRL`):** `{"op":"FINISH"}`
   - ESP32 memverifikasi total byte dan **CRC32 IEEE 802.3**, lalu memanggil `Update.end(true)`.
   - Mengirim `{"st":"VERIFIED"}` dan `{"st":"REBOOTING"}`, lalu restart setelah 600 ms.
4. **Error yang ditangani:** `SIZE_TOO_LARGE`, `SEQ_MISMATCH`, `CRC_MISMATCH`, `TIMEOUT` (30 detik tidak ada aktivitas), `ABORTED`, dan putus BLE mendadak (`Update.abort()`, firmware lama di partisi aktif tetap utuh).
