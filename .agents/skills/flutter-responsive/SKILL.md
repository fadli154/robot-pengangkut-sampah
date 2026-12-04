---
name: flutter-responsive
description: Official Flutter responsive and adaptive layout guidelines from the Flutter team. Enforces adaptive layouts across phones, foldables, tablets, and desktop/web. Prevents pixel overflows, handles orientation changes, and applies LayoutBuilder, MediaQuery, and adaptive navigation patterns. Use when building multi-screen UI, responsive grids, master-detail layouts, or fixing layout overflows.
---

# Flutter Responsive & Adaptive Layout (Official Guide)

Panduan resmi dari tim Flutter untuk membangun antarmuka yang adaptif di berbagai ukuran layar (smartphone, ponsel lipat/foldable, tablet, dan desktop) tanpa mengalami *layout overflow* (garis kuning-hitam).

---

## 1. Perbedaan Mendasar: Responsive vs Adaptive

* **Responsive:** Menyesuaikan tata letak visual berdasarkan dimensi layar yang tersedia (lebar/tinggi, grid kolom, perataan fleksibel).
* **Adaptive:** Menyesuaikan perilaku aplikasi dengan karakteristik perangkat (input sentuh vs mouse/keyboard, keyboard shortcuts, platform gestures Android vs iOS).

---

## 2. Standar Breakpoint Resmi

Gunakan standar breakpoint berikut untuk menentukan layout:

| Ukuran Layar | Window Size Class | Range Lebar (dp) | Pola Navigasi Direkomendasikan |
| :--- | :--- | :--- | :--- |
| **Compact** | Phone (Portrait) | `< 600` | `NavigationBar` (Bawah) |
| **Medium** | Foldable / Tablet (Portrait) | `600 - 839` | `NavigationRail` (Samping Kiri) |
| **Expanded** | Tablet (Landscape) / Desktop | `≥ 840` | `NavigationDrawer` (Expanded Samping) |

---

## 3. Aturan Pencegahan Overflow (Anti-Overflow Rules)

1. **Gunakan `LayoutBuilder` daripada `MediaQuery.sizeOf(context)` untuk Komponen Lokal:**
   * `MediaQuery.sizeOf(context)` mengembalikan ukuran seluruh layar window.
   * `LayoutBuilder` memberikan batasan (*BoxConstraints*) spesifik dari parent widget, sehingga aman saat widget ditaruh di dalam dialog, bottom sheet, atau split view.
2. **Defensive Scroll View:**
   * Jangan meletakkan `Column` berisi banyak input/teks di dalam layar statis tanpa scroll. Bungkus dengan `SingleChildScrollView` atau `CustomScrollView`.
   * Gunakan `keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag` agar keyboard otomatis tertutup saat pengguna menggeser layar.
3. **Pahami Perilaku `Expanded` dan `Flexible`:**
   * Hanya gunakan `Expanded` di dalam widget flex (`Row`, `Column`, `Flex`) yang memiliki batasan ukuran pasti.
   * Gunakan `Flexible(fit: FlexFit.loose)` jika anak widget diperbolehkan lebih kecil dari sisa ruang yang ada.
4. **Gunakan Text Ellipsis & MaxLines:**
   * Semua teks dinamis dari API/user wajib memiliki batasan tampilan agar tidak merusak layout:
     ```dart
     Text(
       userName,
       maxLines: 1,
       overflow: TextOverflow.ellipsis,
     )
     ```

---

## 4. Pola Implementasi Layout Adaptif

### Pola Master-Detail (Dua Panel pada Tablet/Desktop)

```dart
Widget build(BuildContext context) {
  final width = MediaQuery.sizeOf(context).width;

  if (width >= 840) {
    // Tampilan Tablet/Desktop (Split View)
    return const Row(
      children: [
        SizedBox(width: 320, child: ItemListPane()),
        VerticalDivider(width: 1),
        Expanded(child: ItemDetailPane()),
      ],
    );
  }

  // Tampilan Smartphone Standar
  return const ItemListPane();
}
```

### Grid Adaptif dengan `maxCrossAxisExtent`

Gunakan `maxCrossAxisExtent` alih-alih hardcoded count agar jumlah kolom otomatis bertambah seiring membesarnya layar:

```dart
GridView.builder(
  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
    maxCrossAxisExtent: 280, // Maksimal lebar 1 kartu 280dp
    mainAxisSpacing: 16,
    crossAxisSpacing: 16,
    childAspectRatio: 0.75,
  ),
  itemBuilder: (context, index) => const ProductCard(),
)
```

---

## 5. Checklist Verifikasi Responsivitas
- [ ] Apakah aplikasi telah diuji pada layar kecil (misal: iPhone SE 375×667dp) tanpa overflow?
- [ ] Apakah formulir tetap aman saat keyboard virtual muncul?
- [ ] Apakah tata letak beradaptasi dengan baik saat orientasi diputar ke Landscape?
- [ ] Apakah navigasi berubah dari bottom bar ke navigation rail pada layar lebar?
- [ ] Apakah semua teks berpotensi panjang memiliki `overflow: TextOverflow.ellipsis`?
