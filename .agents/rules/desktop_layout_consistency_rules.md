# Desktop Layout & Sidebar Consistency Rules
<!-- Lokasi Resmi: .agents/rules/desktop_layout_consistency_rules.md -->

## 1. Tujuan & Lingkup
Menjaga konsistensi dimensi panel, sidebar, dan format tampilan antar-halaman Desktop (`Home`, `Team List`, dan `Dashboard Team`) agar pengguna tidak perlu beradaptasi ulang saat berpindah tab atau workspace.

---

## 2. Ukuran Panel & Sidebar Wajib (Single Source of Truth)

| Komponen Panel | Halaman Berlaku | Ukuran Wajib |
| :--- | :--- | :--- |
| **Left Filter Sidebar** | `Home` (`DesktopHomeThreePaneView`), `Dashboard Team` (`DesktopGroupWorkspaceView`) | Tetap **`240.0` dp** saat `constraints.maxWidth >= 820`. Dilarang memakai breakpoint lebar yang berbeda antar-halaman. |
| **Right Detail / Overview Sidebar** | `Home`, `Team List` (`DesktopGroupDirectoryView`), `Dashboard Team` | Mengikuti standar `Team List`: **`(constraints.maxWidth * 0.34).clamp(320.0, 430.0)`** (saat panel tidak di-collapse). |

---

## 3. Konsistensi Format Data & Kartu Antar-Halaman
1. **Format Tanggal Deadline:** Semua kartu tugas Desktop (`Home` & `Dashboard Team`) wajib menggunakan `TaskItemModel.formatDeadlineDateTime(...)` (contoh: `Sat 11 Oct 2026, 23: 59 WIB`) dengan `FontFeature.tabularFigures()`.
2. **Kartu Tugas Tim di Home:** Menampilkan nama tim saja tanpa kode invite (`• XXXX`) di baris meta di bawah judul tugas.
3. **Kartu Milestone:** Ukuran kartu milestone di sidebar kanan `Dashboard Team` wajib mengikuti dimensi mobile (`width: 142`, `height: 58`).

---

## 4. Anti-Patterns
- Dilarang mengubah lebar sidebar filter atau sidebar kanan di satu halaman desktop tanpa menyamakannya ke halaman desktop lainnya.
- Dilarang menyentuh tampilan mobile saat menerapkan perubahan konsistensi desktop (mengacu pada `mobile_ui_freeze_rules.md`).
