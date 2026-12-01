# Form Design & Input Consistency Rules
<!-- Lokasi Resmi: .agents/rules/form_design_rules.md -->

Aturan ini menjadi **standar baku (*single source of truth*)** untuk seluruh formulir (Mobile & Desktop) di proyek **IMPAL** (`Auth`, `Schedule`, `Personal Task`, `Team Task`, `Meeting`, `Milestone`, `Create/Join Team`, `Course Rubric`, dan `Edit Profile`).

---

## 1. Tujuan & Lingkup Penggunaan

Berlaku untuk seluruh halaman dan modal formulir (`Create`, `Edit`, `Auth`, `Settings`) agar memiliki hierarki visual yang bersih, bebas duplikasi ikon dekoratif, konsisten secara tipografi, dan bebas pergeseran tata letak (*zero layout shift*).

---

## 2. Aturan Ikon pada Formulir (*Icon Restraint*)

1. **Dilarang `prefixIcon` / `leadingIcon` Dekoratif pada Kolom Teks:**
   - Seluruh `TextField` / `TextFormField` untuk input teks biasa (`Title`, `Name`, `Location / Room`, `Meeting Link`, `Notes`, `Description`, `Email`, `Username`, `Password`, `Phone`, `Bio`) **wajib tanpa ikon di dalam kotak input**.
2. **Ikon yang Wajib Dipertahankan (Fungsional):**
   - **Tanggal & Jam:** Ikon kalender (`Icons.calendar_today_rounded`, `Icons.edit_calendar_rounded`) dan jam (`Icons.access_time_rounded`) tetap ditampilkan dengan warna `AppColors.textMuted` sebagai penanda kontrol picker.
   - **Kontrol Interaktif:** Panah dropdown (`Icons.keyboard_arrow_down_rounded`), tombol *show/hide password*, serta ikon status/toggle fungsional (`Repeat Weekly`, `Additional Details`, `Alert On`, `ScheduleTypeSelector`).

---

## 3. Aturan Placeholder Teks (*Action-Oriented Ellipsis*)

1. **Gaya Instruksi Singkat:** Gunakan kalimat perintah singkat berbahasa Inggris yang diawali **`"Enter ..."`** (untuk input nama, judul, kode, tautan, kredensial) atau **`"Add ..."`** (untuk catatan, deskripsi, bio), dan **diakhiri tanda elipsis `"..."`**.
   - Contoh benar: `"Enter task title..."`, `"Enter meeting title..."`, `"Enter location or room..."`, `"Enter meeting link..."`, `"Add notes or reminders..."`.
2. **Dilarang Contoh `"e.g. ..."` dan Data Sampel:**
   - Jangan menulis contoh seperti `"e.g. Weekly Standup"` atau nama/email/nomor sampel pribadi (`"Yoga Perkasa Didik"`, `"+62 812-..."`).
3. **Dropdown Placeholder:** Gunakan format `"Select ..."` atau `"None (...)"` tanpa elipsis `"..."` (misal `"Select Course (None)"`, `"Select tasks to include"`).

---

## 4. Section Lipat `Additional Details` untuk Field Opsional (`>= 2` Field)

1. **Ambang Batas Minimal 2 Field Opsional:**
   - **Jika form memiliki `2` atau lebih field opsional** (`Schedule`, `Personal Task`, `Team Task`, `Meeting`, `Create Team`), seluruh field opsional wajib dikelompokkan ke dalam section lipat **`Additional Details`** (`Icons.tune_rounded` + ringkasan isi + `AnimatedRotation` panah + `AnimatedCrossFade` `220ms`, patuh *reduced motion*).
   - **Jika form hanya memiliki `1` field opsional** (misalnya `Create Milestone` yang hanya memiliki `Objective / Notes (Optional)`), tampilkan langsung tanpa membungkusnya ke dalam section lipat `Additional Details`.
2. **Auto-Expand saat Edit:** Saat membuka form ber-`Additional Details` dalam mode `Edit`, `_showAdditionalDetails` otomatis bernilai `true` apabila salah satu field opsional sudah memiliki isi.
3. **Tap Target Minimum:** Tombol toggle `Additional Details` wajib memiliki `ConstrainedBox(minHeight: 48)`.

---

## 5. Sub-Judul, Dropdown, & Pemilih Tanggal/Jam

1. **Sub-Judul Bersih Tanpa Bintang (`*`):**
   - Gunakan `Title Case` dengan `rFont(13, min: 11, max: 15)` / `FontWeight.w600` berwarna `AppColors.textMuted` (atau `AppColors.textWhite` pada form Task).
   - **Dilarang menambahkan tanda `*`** pada sub-judul field wajib, karena pemisahan wajib vs opsional sudah ditangani oleh section `Additional Details`.
2. **Dropdown 3D Origami Fold-Down Menu:**
   - Seluruh dropdown wajib menggunakan [`ImpalDropdownField`](../../frontend/lib/presentation/common_widgets/impal_dropdown_field.dart) atau [`AssigneeDropdown`](../../frontend/lib/presentation/features/team/widgets/assignee_dropdown.dart) (`460ms`, `OverlayPortal`, smart auto-flip ke atas, dan **`const ValueKey(...)`** agar tidak berkedip saat memilih item). Dilarang memakai `DropdownButtonFormField` bawaan.
3. **Keselarasan Jadwal & Pertemuan:**
   - Form `Create Meeting` dan `Create Schedule` wajib memakai penamaan sub-judul yang seragam: `Meeting Title`, `Location / Room`, `Date`, `Time Duration` (`[Start] - [End]` dengan `FontFeature.tabularFigures()`), `Repeat Weekly`, dan `Additional Details` (`Meeting Link / URL (Optional)`, `Notes (Optional)`).

---

## 6. Koneksi Wajib Backend Dart Frog & Database PostgreSQL

1. **Zero Dummy-Only Submission:**
   - Seluruh form (`Create`, `Edit`, `Delete`, `Auth`, `Edit Profile`, `Settings`, `Schedule`, `Task`, `Team Task`, `Meeting`, `Milestone`, `Create/Join Team`, dan `Course Rubric`) **wajib terhubung secara nyata (*end-to-end*) ke Backend Dart Frog API & Database PostgreSQL** (`db_manajemen_tugas`).
   - Dilarang membiarkan submit form hanya menyimpan ke state memori lokal/mock tanpa persistensi API + DB (kecuali fallback offline sementara yang tetap disinkronkan).
2. **Kontrak API, Loading, & Error Handling:**
   - Saat submit, tombol aksi wajib menampilkan indikator loading sambil **mempertahankan label teksnya** dan memblokir *double-submit* (`_isSubmitting`).
   - Gunakan envelope JSON baku (`{ "status": "success" | "error", "message": "...", "data": {} }`), JWT Bearer auth pada rute privat, dan tampilkan feedback hasil API ke pengguna via `PopUpPemberitahuan` / `TopToast`.
   - Jika endpoint/kolom DB belum tersedia untuk field form baru, buat/perbarui endpoint Dart Frog & skema PostgreSQL terlebih dahulu sesuai [backend_dart_frog_rules.md](./backend_dart_frog_rules.md) dan jalankan siklus `sync-project-skills`.

---

## 7. Anti-Patterns Khusus

- **Dilarang** memakai `ValueKey` yang bergantung pada nilai terpilih (`ValueKey(selectedId)`) pada `ImpalDropdownField` karena memicu remount dan menghilangkan animasi tutup.
- **Dilarang** menaruh field opsional di luar `Additional Details` apabila form memiliki `2` atau lebih field opsional.
- **Dilarang** menggunakan `hintText` berawalan `"e.g."` atau kalimat tanpa `"..."` pada input teks.
- **Dilarang** membuat form yang hanya mengubah state UI lokal tanpa memanggil API Backend Dart Frog dan menyimpan ke PostgreSQL.
