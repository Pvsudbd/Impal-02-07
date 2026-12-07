# Mobile UI Freeze & Desktop-Default Rules
<!-- Lokasi Resmi: .agents/rules/mobile_ui_freeze_rules.md -->

## 1. Tujuan & Lingkup Penggunaan
Aturan ini mengunci seluruh tampilan, tata letak, dan perilaku **UI Mobile** (`< 1024 dp` / jalur non-desktop pada `frontend/lib/presentation/**`) sebagai **final (fixed)** di repositori **Impal-02-07**.

---

## 2. Hukum Mutlak Perubahan UI (Mobile Freeze Law)
1. **UI Mobile Sudah Final (Freeze):** Dilarang mengubah tampilan, layout, styling, warna, animasi, maupun perilaku komponen pada jalur **Mobile** tanpa perintah eksplisit dari pengguna.
2. **Default Target Perubahan adalah Desktop (`>= 1024 dp`):** Apabila pengguna meminta perubahan tampilan, layout, komponen, atau halaman tanpa menyebutkan secara eksplisit untuk mengubah versi mobile, maka perubahan tersebut **WAJIB** diterapkan **hanya pada jalur Desktop** (berkas `widgets/desktop/` atau cabang `if (context.isDesktop)`).
3. **Aturan Penggunaan Ulang Komponen Mobile di Desktop:**
   - Saat menggunakan ulang komponen mobile di desktop, agen **dilarang** mengubah tampilan atau perilaku default komponen tersebut di mobile.
   - Jika komponen mobile memerlukan penyesuaian untuk desktop (misalnya `Key`, `sectionHeader`, atau callback modal), tambahkan **parameter opsional bernilai default `null`** sehingga rendering mobile tetap 100% identik.
4. **Verifikasi Wajib Sebelum Selesai:** Pastikan tidak ada perubahan efek samping pada cabang mobile (`_buildMobile*`, halaman mobile standalone, dan widget non-`desktop/`).

---

## 3. Anti-Patterns Khusus
- **DILARANG** mengubah layout, padding, warna, atau animasi pada `_buildMobileDashboardContent`, `HomeTaskCard`, `TaskExpandableCard`, `TeamTaskCard`, `ScheduleContentView`, `ProfilePage` cabang mobile, atau widget mobile lainnya saat mengerjakan permintaan desktop.
- **DILARANG** menghapus atau mengubah perilaku default parameter yang sudah dipakai di mobile saat memperluas komponen mobile agar kompatibel dengan desktop.
