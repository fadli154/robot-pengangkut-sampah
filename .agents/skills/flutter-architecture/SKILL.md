---
name: flutter-architecture
description: Official Flutter architecture and clean code best practices from the Flutter team. Enforces MVVM pattern, immutable domain models, repository pattern (SSOT), dependency injection, and separation of UI from business logic. Use when scaffolding Flutter features, structuring state management, creating repositories/services, or refactoring Flutter code.
---

# Flutter Architecture Best Practices (Official Guide)

Panduan arsitektur resmi dari tim Flutter untuk membangun aplikasi modular, mudah diuji (*testable*), dan berperforma tinggi. Menghindari kesalahan umum *massive widget tree* dan kode spageti.

---

## 1. Tiga Lapisan Utama Arsitektur

Setiap fitur dalam aplikasi Flutter harus dipisahkan menjadi 3 layer yang jelas:

```
┌─────────────────────────────────────────────────────────┐
│                    Presentation Layer                   │
│   ┌──────────────────────────┐   ┌───────────────────┐  │
│   │      Views (Widgets)     │◄──┤    ViewModels     │  │
│   └──────────────────────────┘   └─────────┬─────────┘  │
└────────────────────────────────────────────┼────────────┘
                                             │
┌────────────────────────────────────────────┼────────────┐
│                    Domain Layer (Opsional) │            │
│   ┌──────────────────────────┐             │            │
│   │  Entities & Use Cases    │◄────────────┤            │
│   └──────────────────────────┘             │            │
└────────────────────────────────────────────┼────────────┘
                                             │
┌────────────────────────────────────────────┼────────────┐
│                       Data Layer           ▼            │
│   ┌──────────────────────────┐   ┌───────────────────┐  │
│   │       Repositories       │◄──┤   Data Services   │  │
│   │   (SSOT / Cache / DTO)   │   │  (HTTP, DB, SDK)  │  │
│   └──────────────────────────┘   └───────────────────┘  │
└─────────────────────────────────────────────────────────┘
```

---

## 2. Alur Kerja Langkah Demi Langkah (Step-by-Step Feature Implementation)

Ikuti urutan ini setiap kali membuat fitur baru di Flutter:

### Langkah 1: Tentukan Domain Model (Entities)
* Buat kelas model immutable menggunakan `final` fields.
* Buat copy constructor (`copyWith`) dan value equality (`operator ==` atau gunakan `freezed` / `equatable`).
* Hindari meletakkan logika serialisasi HTTP JSON mentah di dalam domain entity.

### Langkah 2: Buat Data Service (Stateless)
* Service bertanggung jawab berkomunikasi langsung dengan sumber data eksternal (REST API, Firebase, SQLite/Drift, SharedPreferences).
* Kembalikan DTO mentah atau data terstruktur. Tangani pengecualian level protokol (HTTP 500, socket timeout).

### Langkah 3: Buat Repository (Single Source of Truth / SSOT)
* Repository mengonsumsi Service dan memetakan DTO menjadi Domain Model.
* Mengelola caching, offline-first fallback, dan sinkronisasi.
* Mengekspos interface bersih ke ViewModel dalam bentuk `Future<Result<T>>` atau `Stream<T>`.

### Langkah 4: Terapkan Use Case (Jika Logika Kompleks)
* Jika ada aturan bisnis yang melibatkan lebih dari satu repository (misal: validasi diskon + saldo user), isolasi ke dalam kelas Use Case mandiri dengan method `call()`.
* Jika hanya operasi CRUD sederhana, ViewModel dapat mengonsumsi Repository secara langsung.

### Langkah 5: Implementasikan ViewModel (UI State Holder)
* Gunakan kelas yang meng-extend `ChangeNotifier` (atau `StateNotifier` / BLoC / Riverpod notifier).
* Menyimpan state UI (misal: enum status `idle`, `loading`, `success`, `error`).
* Menerima repository via konstruktor (**Constructor Injection**).
* **ATURAN MUTLAK:** Dilarang menyimpan atau menggunakan instance `BuildContext` di dalam ViewModel!

### Langkah 6: Implementasikan View (Pure Widgets)
* View hanya bertanggung jawab me-render UI berdasarkan snapshot state ViewModel.
* Gunakan `ListenableBuilder`, `ValueListenableBuilder`, atau selector reaktif untuk rebuild widget yang relevan saja.
* Tangani event pengguna dengan memanggil method ViewModel (misal: `onTap: viewModel.submitForm`).

### Langkah 7: Dependency Injection (DI)
* Daftarkan Service, Repository, dan ViewModel menggunakan DI container seperti `Provider`, `Riverpod`, atau `GetIt`.
* Jangan pernah melakukan instansiasi Service/Repository langsung di dalam lifecycle widget (`initState()` / `build()`).

---

## 3. Clean Code & Widget Optimization Rules

1. **Extract Widgets, Jangan Gunakan Helper Methods:**
   * ✅ **BENAR:** Buat kelas terpisah `class _UserCard extends StatelessWidget { ... }`.
   * ❌ **SALAH:** Membuat method privat di dalam parent widget `Widget _buildUserCard() { ... }`.
   * *Alasan:* Helper method membuat Flutter me-rebuild seluruh tree tanpa manfaat caching element tree dan optimasi `const`.
2. **Pakai `const` Constructor Secara Konsisten:**
   * Pasang modifier `const` pada widget statis untuk memangkas alokasi memori dan mencegah rebuild yang tidak perlu.
3. **Isolasi Rebuild Scope:**
   * Jangan bungkus seluruh `Scaffold` dalam builder reaktif jika yang berubah hanya satu baris teks status. Bungkus hanya widget yang benar-benar membutuhkan update.
4. **Desain Error & Empty States Sejak Awal:**
   * Setiap layar yang mengambil data asinkron wajib memiliki penanganan 4 state:
     1. Initial / Shimmer Loading
     2. Konten Sukses
     3. Empty State (dengan ilustrasi & aksi retry)
     4. Error State (dengan pesan ramah pengguna & tombol coba lagi)

---

## 4. Checklist Audit Arsitektur
- [ ] Apakah widget terbebas dari direct database / HTTP calls?
- [ ] Apakah ViewModel terbebas dari ketergantungan `BuildContext`?
- [ ] Apakah seluruh dependensi dioper via constructor injection?
- [ ] Apakah domain model bersifat immutable?
- [ ] Apakah method `build()` widget ringkas dan didelegasikan ke widget-widget terpisah?
- [ ] Apakah kode unit test untuk Repository dan ViewModel dapat dijalankan tanpa emulator/device?
