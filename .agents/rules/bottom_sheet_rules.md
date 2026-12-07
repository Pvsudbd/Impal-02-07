# Bottom Sheet Motion Rules (`Drag-to-Close` & `Content-Adaptive Snap Points`)
<!-- Lokasi Resmi: .agents/rules/bottom_sheet_rules.md -->

Issued by: **Motion Animator & VFX Engineer (Subagent 4)**  
Compliance: `AGENTS.md`, `motion_spec.md`, `design_tokens.md`  
Status: **Locked & Active**

---

## 1. Tujuan & Lingkup Penggunaan

Seluruh modal bottom sheet pada antarmuka mobile di proyek **IMPAL** wajib menggunakan wrapper standar [`showImpalModalBottomSheet`](../../frontend/lib/presentation/common_widgets/impal_motion_bottom_sheet.dart) (dilarang memanggil `showModalBottomSheet` mentah tanpa pembungkus standar).

---

## 2. Spesifikasi Motion Baku (`DragToClose` + `Content-Adaptive SnapPoints`)

Mengadopsi pola gerak `DragToCloseSheet` & `SnapPointsSheet` dengan prinsip **Anti-Empty-Space**:

1. **Content-Adaptive Sizing (Dilarang Kosong Melompong / Over-Stretch):**
   - Tinggi awal dan tinggi maksimum bottom sheet **wajib mengikuti ukuran konten alaminya** (`contentHeight`), dibatasi `maxChildSize` (maksimal `0.92` tinggi layar).
   - Jika konten pendek (misal hanya 2 anggota tim atau opsi ringkas), sheet **hanya setinggi konten tersebut** (`mainAxisSize: MainAxisSize.min`) dan **dilarang** bisa ditarik membesar hingga full-screen dengan ruang kosong di bawahnya.
2. **Snap Points (`snapSizes` & `snapSectionKeys`):**
   - Hanya aktif untuk rentang tinggi yang benar-benar dibutuhkan konten (detent di atas `contentHeight` otomatis diabaikan/di-clamp ke `contentHeight`).
   - Untuk bottom sheet dengan section lipat (*collapsible dropdown*), gunakan `snapSectionKeys` + `snapToSectionNotifier` agar setiap detent berhenti tepat di batas bawah tiap section.
   - **Auto-Snap saat Section Dibuka/Ditutup:** Saat pengguna membuka satu atau beberapa section (misalnya membuka `Manage Tasks` lalu `Manage Meetings / Schedule`), sheet **wajib otomatis men-snap ke batas bawah section yang baru dibuka / section terbawah yang aktif** sehingga seluruh section yang dibuka terlihat utuh tanpa terpotong (`Curves.easeOutCubic`, `240 ms`, atau `velocity > 500 px/s` saat di-drag).
3. **Rubber-Band Overscroll & Drag-to-Close:**
   - **Rubber Band:** Menarik ke atas melewati batas tinggi konten/maksimum memberikan efek regangan elastis teredam (*asymptotic rubber-band stretch*) yang membal kembali mulus saat dilepas (`280 ms`, `Curves.easeOutCubic`).
   - **Drag-to-Close:** Menarik ke bawah baru menutup sheet setelah melewati ambang yang cukup dalam (`> 140 dp` atau `> 44%` tinggi sheet) atau *flick* kuat ke bawah (`velocity > 750 px/s` setelah tertarik `> 36 dp`). Jika dilepas sebelum ambang, sheet membal kembali mulus ke posisi snap-nya.
4. **Drag Handle & Scroll Handoff:**
   - Wajib memiliki handle pill `40 × 4 dp` (`Color(0xFF434A59)`, `BorderRadius.circular(2)`) di area drag atas.
   - Saat daftar di dalam sheet di-scroll ke paling atas (`pixels <= 0`) dan pengguna terus menarik ke bawah, gestur langsung mengambil alih untuk `Drag-to-Close`.
5. **Kepatuhan *HP Kentang* & *Reduced Motion*:**
   - Durasi animasi otomatis menjadi `Duration.zero` saat `MediaQuery.disableAnimationsOf(context)` aktif.
   - Backdrop menggunakan flat dark scrim (`Colors.black.withValues(alpha: 0.65)`), **dilarang** memakai `BackdropFilter` blur berat.
   - Radius atas standar `24 dp` (`BorderRadius.vertical(top: Radius.circular(24))`) dengan warna permukaan `Color(0xFF282D37)` atau `AppColors.bgCard`.
6. **Header Bottom Sheet Judul Saja (*Title-Only Header*):**
   - Header bottom sheet hanya menampilkan judul utama (tanpa sub-judul deskriptif di bawah judul, kecuali identitas dinamis seperti nama anggota pada `Member Permissions` atau header halaman utama).
7. **Section Lipat & Keyboard Mobile:**
   - Bottom sheet dengan daftar section lipat (seperti `Member Permissions`) dimulai dalam kondisi semua section tertutup (`collapsed`) agar seluruh kategori langsung terlihat saat dibuka, dan otomatis men-snap saat section dibuka.
   - Karena `ImpalMotionBottomSheet` sudah menerapkan `viewInsets.bottom`, isi/footer sheet di dalamnya **dilarang** menambahkan `viewInsets.bottom` lagi.

---

## 3. Anti-Patterns

- **Dilarang** memanggil `showModalBottomSheet` langsung di feature page/widget tanpa `showImpalModalBottomSheet`.
- **Dilarang** memaksa tinggi bottom sheet lebih besar dari tinggi kontennya (`Expanded` / `DraggableScrollableSheet` kosong) sehingga muncul ruang kosong besar atau bisa ditarik ke full-screen padahal isinya sedikit.
