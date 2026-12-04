# 🗂️ Katalog & Indeks Kode Terpusat (Codebase Registry: `/core`, `/common`, & `Services`)

> **PANDUAN HEMAT TOKEN UNTUK AI AGENT (MANDATORY WRITE-THROUGH INDEX):**
> 1. **BACA FILE INI DULU SEBELUM NGODING:** Sebelum membuat fungsi helper, formatter, validator, widget UI umum, atau service/repository baru, **baca tabel di bawah ini**. Jika sudah ada, langsung `import` dan gunakan sesuai *Signature*-nya **tanpa perlu membuka/membaca isi file aslinya** (kecuali ingin memodifikasi file tersebut).
> 2. **WAJIB UPDATE SAAT MENAMBAH / MENGUBAH / MENGHAPUS:** Setiap kali Anda menambahkan, mengubah parameter/return, atau menghapus fungsi/service/komponen di `/core`, `/common`, atau `Services`, Anda **WAJIB memperbarui tabel di file ini pada giliran (turn) yang sama**.
> 3. **FORMAT HEMAT TOKEN (ULTRA-COMPACT):** Tulis **1 baris per item**. Dilarang menaruh blok kode panjang di file ini agar ukuran file tetap kecil ($\le 800$ token) dan cepat dibaca.

---

## Panduan Penempatan Folder: `/core` vs `/common`

Agar arsitektur proyek tetap rapi dan tidak tercampur, patuhi pembagian berikut:
- **`/core` (Mesin & Pondasi Aplikasi):** Hanya untuk konfigurasi tingkat aplikasi yang dipasang sekali, seperti *Theme Tokens (`AppColors`, `AppTypography`), HTTP/API Client, Database/Supabase/Firebase Initializer, Error/Result Wrapper (`Result<T>`, `Failure`), Router & Auth Guards, Localization (`AppStrings`),* dan *Env Config*.
- **`/common` atau `/shared` (Komponen & Alat Pakai Ulang):** Untuk potongan kode yang dipakai berulang lintas fitur, dibagi menjadi:
  - `/common/widgets` (atau `/shared/components`): Tombol, Input, Dialog, Empty State, Loading Skeleton, Responsive Wrapper.
  - `/common/utils` (atau `/shared/utils`): Formatter (Rupiah/Tanggal), Validator form, Debouncer, Extension helper.
- **`Services & Repositories` (Layanan Bisnis & Data):** Service lintas fitur atau repository pengelola data/API utama.

---

## 1. Kategori `/core` — Infrastruktur & Pondasi Aplikasi

| Nama Class / Modul | Lokasi File (`Path`) | Signature Utama (`Method / Getter -> Return`) | Kegunaan Singkat (1 Kalimat) |
| :--- | :--- | :--- | :--- |
| *Contoh: `AppColors`* | *`lib/core/theme/app_colors.dart`* | *`.primary`, `.surface`, `.canvas`, `.ink`, `.muted` -> `Color`* | *Token warna semantik tunggal (otomatis adaptif Light & Dark mode).* |
| *Contoh: `AppTypography`* | *`lib/core/theme/app_typography.dart`* | *`.headlineLarge`, `.titleMedium`, `.bodyMedium`, `.labelSmall` -> `TextStyle`* | *Hirarki tipografi tunggal proyek; modifikasi hanya via `.copyWith()`.* |
| *Contoh: `ApiClient` / `SupabaseConfig`* | *`lib/core/network/api_client.dart`* | *`get(path, {query})`, `post(path, {body})` -> `Future<Result<T>>`* | *Instance HTTP/Supabase client terpusat lengkap dengan auth header & timeout.* |
| *Contoh: `Result<T>`* | *`lib/core/error/result.dart`* | *`Result.ok(T data)`, `Result.err(AppFailure error)`* | *Pembungkus hasil operasi async agar bebas try-catch berulang di UI.* |

---

## 2. Kategori `/common/widgets` — Komponen UI Pakai Ulang (Shared UI)

| Nama Komponen / Widget | Lokasi File (`Path`) | Parameter Utama (`Props / Args`) | Kegunaan Singkat (1 Kalimat) |
| :--- | :--- | :--- | :--- |
| *Contoh: `AppPrimaryButton`* | *`lib/common/widgets/app_primary_button.dart`* | *`({required String label, VoidCallback? onPressed, bool isLoading, IconData? icon})`* | *Tombol aksi utama dengan tinggi sentuh $\ge 48\text{dp}$ dan state loading bawaan.* |
| *Contoh: `EmptyStateView`* | *`lib/common/widgets/empty_state_view.dart`* | *`({required String title, String? subtitle, String? actionLabel, VoidCallback? onAction})`* | *Tampilan standar saat list/data kosong beserta tombol CTA.* |
| *Contoh: `ResponsiveWrapper`* | *`lib/common/widgets/responsive_wrapper.dart`* | *`({required Widget child, double maxWidth = 960})`* | *Pembatas lebar konten agar rapi di Tablet (Medium) & Desktop (Expanded).* |

---

## 3. Kategori `/common/utils` — Helper, Formatter, Validator, & Extension

| Nama Fungsi / Helper | Lokasi File (`Path`) | Signature (`Input Params -> Return Type`) | Kegunaan Singkat (1 Kalimat) |
| :--- | :--- | :--- | :--- |
| *Contoh: `CurrencyFormatter`* | *`lib/common/utils/currency_formatter.dart`* | *`formatIdr(num value, {bool withSymbol = true}) -> String`* | *Mengubah angka menjadi format mata uang Rupiah (contoh: `Rp 150.000`).* |
| *Contoh: `DateFormatter`* | *`lib/common/utils/date_formatter.dart`* | *`formatShortDate(DateTime date) -> String`, `timeAgo(DateTime date) -> String`* | *Format tanggal lokal (`16 Nov 2026`) dan waktu relatif (`5 menit lalu`).* |
| *Contoh: `FormValidators`* | *`lib/common/utils/form_validators.dart`* | *`required(String? val)`, `email(String? val)`, `minLength(String? val, int n) -> String?`* | *Validator standar untuk field input form.* |
| *Contoh: `ScreenBreakpointsExt`* | *`lib/common/extensions/context_ext.dart`* | *`context.isCompact`, `context.isMedium`, `context.isExpanded -> bool`* | *Cek ukuran layar aktif secara instan untuk percabangan layout responsif.* |

---

## 4. Kategori `Services & Repositories` — Layanan Bisnis & Integrasi Data

| Nama Service / Repo | Lokasi File (`Path`) | Method Utama (`Signature -> Return Type`) | Kegunaan Singkat (1 Kalimat) |
| :--- | :--- | :--- | :--- |
| *Contoh: `AuthService`* | *`lib/features/auth/data/auth_service.dart`* | *`signIn(email, pass) -> Future<Result<User>>`, `signOut() -> Future<void>`, `currentUser -> User?`* | *Mengelola sesi login, logout, dan state autentikasi pengguna aktif.* |
| *Contoh: `LocalStorageService`* | *`lib/common/services/local_storage_service.dart`* | *`getString(key) -> String?`, `setString(key, val) -> Future<bool>`, `remove(key)`* | *Penyimpanan preferensi lokal ringan (tema, onboarding flag, cache sederhana).* |
