---
name: flutter-performance-debug
description: Flutter performance tuning, layout overflow debugging, test coverage, and native build readiness guide. Covers RenderFlex overflow fixes, 60fps frame budget (<16ms), RepaintBoundary, Isolates/compute, LCOV coverage with mocktail, and iOS/Android 15 edge-to-edge compatibility. Use when resolving UI overflow exceptions, debugging performance jank, raising test coverage, or preparing native mobile builds.
---

# Flutter Performance, Layout Debugging & Platform Readiness

Panduan pemecahan masalah teknis (*troubleshooting*), optimasi performa tinggi 60fps, cakupan pengujian (*test coverage*), serta kesiapan kompilasi native iOS & Android modern. Menggabungkan pedoman resmi dari *Flutter Agent Plugins*, *Dart Lang Skills*, dan *Dash Skills (Kevin Moore)*.

---

## 1. Mengatasi RenderFlex Overflow & Unbounded Constraints

Penyebab nomor satu crash visual pada Flutter adalah konflik ukuran (*constraints conflict*). Ingat prinsip dasar Flutter:  
**"Constraints go down. Sizes go up. Parent sets position."**

### Kasus A: `A RenderFlex overflowed its boundaries by xx pixels`
- **Penyebab:** Anak dari `Row` atau `Column` melebihi ruang piksel layar (terutama pada layar kecil atau saat keyboard muncul).
- **Solusi Cepat:**
  1. Bungkus teks atau konten dinamis di dalam `Expanded` atau `Flexible(fit: FlexFit.loose)`.
  2. Jika konten berbentuk formulir/halaman vertikal, bungkus seluruh body dengan `SingleChildScrollView(physics: BouncingScrollPhysics(), child: ...)`.
  3. Bungkus `Text` dengan `overflow: TextOverflow.ellipsis` dan `maxLines: 2`.

### Kasus B: `Vertical viewport was given unbounded height`
- **Penyebab:** Memasukkan `ListView` atau `GridView` langsung ke dalam `Column` tanpa batasan tinggi.
- **Pola Perbaikan yang Benar:**
  ```dart
  // ✅ Opsi 1: Jika list harus mengisi sisa layar vertikal
  Column(
    children: [
      const CustomHeader(),
      Expanded(
        child: ListView.builder(
          itemCount: items.length,
          itemBuilder: (context, i) => ItemTile(item: items[i]),
        ),
      ),
    ],
  )

  // ✅ Opsi 2: Jika list adalah bagian dari scroll parent besar (nested)
  ListView.builder(
    shrinkWrap: true, // Ukur tinggi sesuai isi (gunakan hanya untuk item sedikit)
    physics: const NeverScrollableScrollPhysics(), // Matikan scroll independen
    itemCount: items.length,
    itemBuilder: (context, i) => ItemTile(item: items[i]),
  )
  ```

---

## 2. Optimasi 60fps & Frame Budget (<16ms Per Frame)

Agar aplikasi tidak mengalami *stutter* atau *jank*, setiap frame harus selesai dirender dalam waktu kurang dari **16 milidetik** (atau <8.3ms pada layar 120Hz ProMotion):

1. **Pakai `const` Constructor Secara Agresif:**
   - Mencegah rebuild subtree saat parent widget dirender ulang.
   - Aktifkan aturan lint `prefer_const_constructors: true` di `analysis_options.yaml`.
2. **Isolasi Animasi Berat dengan `RepaintBoundary`:**
   - Letakkan `RepaintBoundary` di sekeliling widget yang sering berubah (misal: widget video player, custom painter, atau timer) agar raster thread tidak me-repaint seluruh layar:
   ```dart
   RepaintBoundary(
     child: PulseWaveIndicator(),
   )
   ```
3. **Pindahkan Operasi Berat ke Isolate (`compute`):**
   - Dilarang memproses dekode gambar mentah, sorting array ribuan item, atau parsing JSON raksasa di UI thread:
   ```dart
   // Jalankan di thread terpisah di background
   final parsedList = await compute(parseLargePayload, rawJsonString);
   ```
4. **Hindari `Opacity` Widget untuk Animasi Fade:**
   - Gunakan `AnimatedOpacity` atau kontrol `Color(0x...)` langsung. Widget `Opacity` memaksa penyimpanan layer offscreen yang menguras GPU.

---

## 3. Strategi Testing Menyeluruh & LCOV Coverage

Kombinasi unit test dan widget test menggunakan `mocktail` dan matcher modern:

### A. Unit Test dengan Mocktail (Null-Safe)
```dart
// test/features/feed/feed_repository_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockDioClient extends Mock implements DioClient {}

void main() {
  late MockDioClient mockDio;
  late PostRepository repository;

  setUp(() {
    mockDio = MockDioClient();
    repository = PostRepository(mockDio);
  });

  test('mengembalikan list post ketika response HTTP 200', () async {
    when(() => mockDio.get(any())).thenAnswer(
      (_) async => Response(data: [{'id': '1', 'title': 'Test'}], statusCode: 200),
    );

    final result = await repository.getRecentPosts();

    expect(result, isA<List<Post>>());
    expect(result.first.title, equals('Test'));
    verify(() => mockDio.get('/posts')).called(1);
  });
}
```

### B. Widget Test dengan Verifikasi Rendering Lengkap
```dart
testWidgets('menampilkan shimmer loading lalu konten artikel', (tester) async {
  await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: FeedScreen())));

  // Verifikasi initial loading
  expect(find.byType(CircularProgressIndicator), findsOneWidget);

  // Selesaikan semua microtask dan animasi
  await tester.pumpAndSettle();

  // Verifikasi konten muncul
  expect(find.text('Judul Artikel'), findsOneWidget);
});
```

### C. Menghasilkan Laporan Test Coverage
```bash
# Jalankan test dengan coverage LCOV
flutter test --coverage

# Format laporan HTML (jika lcov terpasang)
genhtml coverage/lcov.info -o coverage/html
```

---

## 4. Kesiapan Kompilasi Native (iOS & Android 15)

### A. Target iOS (SwiftPM & Privacy Manifest)
1. **Pembaruan Plugin:** Pastikan dependensi mendukung Swift Package Manager (SwiftPM) integrasi modern pada Flutter 3.24+.
2. **Kepatuhan Privasi (`PrivacyInfo.xcprivacy`):**
   - Periksa folder `ios/Runner/PrivacyInfo.xcprivacy`. Wajib mendeklarasikan alasan pengaksesan disk space, file timestamp, atau system boot time.
3. **Simulasi Release Build Lokal:**
   ```bash
   flutter build ipa --no-codesign --obfuscate --split-debug-info=./debug_symbols
   ```

### B. Target Android 15 (Edge-to-Edge Mandatory)
1. **Aktifkan Edge-to-Edge:**
   - Mulai Android 15 (API 35), aplikasi dipaksa render di balik status bar dan navigation bar.
   - Panggil `SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge)` di `main()`.
   - Gunakan `SafeArea` pada widget tingkat atas untuk mencegah tombol navigasi tertutup bilah gesture Android.
2. **Kompilasi Release Bundle:**
   ```bash
   flutter build appbundle --obfuscate --split-debug-info=./debug_symbols
   ```

---

## 5. Checklist Verifikasi Sebelum Rilis

- [ ] Bebas dari log error `RenderFlex overflow` pada ukuran layar minimal (360x640) hingga tablet.
- [ ] Profiling DevTools menunjukkan frame time $<16\text{ms}$ pada interaksi scroll berat.
- [ ] Seluruh constructor widget statis menggunakan keyword `const`.
- [ ] Cakupan test (*coverage*) mencapai target minimal proyek ($\ge 75\%$).
- [ ] Obfuscation kode dan pemisahan simbol debug (`--split-debug-info`) diaktifkan pada build release.
