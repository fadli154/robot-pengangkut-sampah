# Robot Sampah Controller (Flutter Android)

Aplikasi Android pengendali Robot Pengangkut Sampah berbasis Bluetooth Low Energy (BLE) dengan dukungan pembaruan firmware ESP32 melalui **BLE OTA**.

## Fitur Utama

1. **Koneksi BLE Lokal** ke `ROBOT-SAMPAH-ESP32` (scan, connect, disconnect, reconnect, lifecycle safety).
2. **Kendali Motor Roda** (Maju, Mundur, Belok Kiri, Belok Kanan berbasis press-and-hold, tombol STOP terpisah, serta slider kecepatan 0–100%).
3. **Monitoring Sensor Air** (Turbidity ADC, TDS ppm, Temperatur °C) secara real-time melalui BLE notification.
4. **Firmware OTA** untuk memilih file `.bin` hasil kompilasi Arduino IDE dan mengunggahnya ke ESP32 melalui BLE dengan verifikasi CRC32.

> Motor konveyor dikendalikan oleh saklar ON/OFF fisik langsung ke baterai dan tidak ditampilkan di aplikasi.

## Perintah Pengembangan

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```
