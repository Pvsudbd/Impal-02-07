# 📚 Indeks Aturan & Panduan Desain Modular (Proyek IMPAL)
<!-- Lokasi: .agents/rules/README.md -->

Direktori ini adalah **pusat standarisasi modular (*single source of truth*)** untuk seluruh aturan antarmuka, backend, keamanan, dan navigasi di proyek **IMPAL**. Setiap agen wajib membaca aturan relevan sebelum membuat atau memodifikasi komponen terkait.

---

## 📑 Daftar Aturan Aktif

| Berkas Aturan | Deskripsi & Lingkup Komponen |
| :--- | :--- |
| [backend_dart_frog_rules.md](./backend_dart_frog_rules.md) | Standar Backend Dart Frog, PostgreSQL Connection Pool, Transaksi `runTx`, Tipe Kolom Live DB, Keamanan BOLA/OWASP, & Sinkronisasi Skill. |
| [header_rules.md](./header_rules.md) | Standarisasi Header Halaman, Tombol Back Kotak (`38x38 dp`), Avatar Profil Inisial, dan gap 16 dp. |
| [typography_rules.md](./typography_rules.md) | Skala Font Inter, Tier Ukuran Tombol (Large, Medium, Small, Filter), Sistem Spacing 8-Point Grid, & Top Banner Toast. |
| [ui_language_rules.md](./ui_language_rules.md) | Bahasa UI 100% Bahasa Inggris, Format Hari/Tanggal Kalender, dan Desain `ImpalTimePickerDialog`. |
| [schedule_card_rules.md](./schedule_card_rules.md) | Komponen Kartu `ImpalScheduleCard` (mode horizontal/vertikal), Form Input Jadwal, Scrollable Modal, & Dialog Konfirmasi. |
| [navbar_rules.md](./navbar_rules.md) | Bilah Navigasi Bawah (*Bottom Navigation Bar*), Active Indicator Coral Pill, & Translasi ke Desktop Navigation Rail. |
| [design_tokens.md](./design_tokens.md) | Palet Hex Presisi Dark Mode (`#252932`, `#323846`, `#FA6144`), Layered Shadows, dan Concentric Border Radius. |
| [motion_spec.md](./motion_spec.md) | Protokol Animasi 60 FPS, Durasi 150–350 ms, Shimmer Skeleton Loader, dan Kepatuhan *Reduced Motion*. |
| [bottom_sheet_rules.md](./bottom_sheet_rules.md) | Standar Motion Bottom Sheet (`Drag-to-Close` & `Snap Points`) via `showImpalModalBottomSheet` untuk seluruh modal bottom sheet mobile. |
| [security_hardening_rules.md](./security_hardening_rules.md) | Standar Keamanan OWASP Mobile Top 10, Zero Insecure Storage (`flutter_secure_storage`), Anti-SQL Injection, & Proteksi Token. |
| [figcraft_canvas_rules.md](./figcraft_canvas_rules.md) | Inisiasi Day-0 Design System (9 Pilar), Gerbang Persetujuan Skill Desain, & Sinkronisasi Tiga Arah (Figma $\leftrightarrow$ Flutter). |
| [desktop_form_modal_rules.md](./desktop_form_modal_rules.md) | Paritas Wording & Header Mobile pada Modal Formulir Desktop (`Title Case` non-ALL-CAPS, tanpa subjudul ekstra di bawah judul, `Time Duration`/`Repeat Weekly`, `[✕]` tanpa `Cancel` redundan, & border fokus oranye). |
| [form_design_rules.md](./form_design_rules.md) | Standar Desain Formulir (Tanpa `prefixIcon` dekoratif kecuali Tanggal/Jam/Fungsional, Placeholder `"Enter ..."`/`"Add ..."` berakhiran `"..."`, Section Lipat `Additional Details` untuk `>= 2` field opsional, Sub-judul tanpa `*`, Dropdown 3D Origami Fold-Down, & Koneksi Wajib Backend Dart Frog + PostgreSQL). |
| [mobile_ui_freeze_rules.md](./mobile_ui_freeze_rules.md) | Penguncian UI Mobile (*Mobile UI Freeze*): Tampilan mobile sudah final & dilarang diubah tanpa perintah eksplisit; permintaan perubahan UI tanpa menyebut mobile otomatis hanya menargetkan **Desktop**. |
| [desktop_layout_consistency_rules.md](./desktop_layout_consistency_rules.md) | Standar konsistensi lebar Left Filter Sidebar (`240.0` dp), Right Detail Sidebar (`(maxWidth * 0.34).clamp(320, 430)` mengikuti `Team List`), format deadline, dan dimensi kartu antar-halaman Desktop (`Home`, `Team List`, `Dashboard Team`). |
| [filter_pill_rules.md](./filter_pill_rules.md) | Standar desain **Filter Pill** (kategori, prioritas, & tag dengan dot warna) mengikuti gaya kanonik Home Page Mobile (translucent fill `0.16`/`0.24`, border `activeColor`, radius `999`, horizontal scroll `8 dp` gap). |
| [interactive_control_size_rules.md](./interactive_control_size_rules.md) | Aturan ukuran tetap (*Zero Layout Shift*) untuk seluruh button, pill, dan toggle interaktif agar dimensi tidak berubah antar-state (misal `Mamdani On` ↔ `Mamdani Off`). |
| [user_manual_rules.md](./user_manual_rules.md) | Aturan Penulisan User Manual (Task-Based, **Minimalis ala Apple + Full Dark Mode Aplikasi `#1E222B`/`#282D37`/`#FA6144`**, **SS UI Fokus & Hairline `#3B4150`**, Ringkas & Zero Jargon Teknis, **Akurasi Alur Umum: Username/Email tanpa Student ID/NIM**, Kedalaman Maks 3 Level, Docs-as-Code / Diátaxis, & ISO/IEC/IEEE 26514:2022). |

---

## ⚙️ SOP Pembuatan Rules atau Guide Baru oleh Agen

1. **Lokasi Wajib:** Semua rule baru wajib ditaruh di `.agents/rules/` dengan penamaan snake_case (`[nama_fitur]_rules.md`). Dilarang menaruh rule baru di root proyek.
2. **Pembaruan Indeks:** Setelah membuat berkas rule baru, wajib mendaftarkannya ke tabel di `.agents/rules/README.md` menggunakan relative link (`./nama_file.md`), lalu jalankan `validate_agent_sync.dart`.
