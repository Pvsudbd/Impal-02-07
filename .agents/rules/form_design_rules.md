# Form Design & Input Consistency Rules
<!-- Lokasi Resmi: .agents/rules/form_design_rules.md -->

Aturan ini menjadi **standar baku (*single source of truth*)** untuk seluruh formulir (Mobile & Desktop) di proyek **IMPAL** (`Auth`, `Schedule`, `Personal Task`, `Team Task`, `Meeting`, `Milestone`, `Create/Join Team`, `Course Rubric`, dan `Edit Profile`).

---

## 1. Tujuan & Lingkup Penggunaan

Berlaku untuk seluruh halaman dan modal formulir (`Create`, `Edit`, `Auth`, `Settings`) agar memiliki hierarki visual yang bersih, bebas duplikasi ikon dekoratif, konsisten secara tipografi, dan bebas pergeseran tata letak (*zero layout shift*).

---

## 2. Aturan Ikon & Shadow pada Formulir (*Icon Restraint & Flat Inputs*)

1. **Zero BoxShadow pada Kotak Input Formulir (*Flat Form Controls*):**
   - Seluruh kotak input formulir (`TextField`, `TextFormField`, `ImpalDropdownField`, `AssigneeDropdown`, pemilih tanggal/jam, dan kontrol isian lainnya) baik di **Desktop** maupun **Mobile** **DILARANG keras memiliki `boxShadow` / efek bayangan** pada kotak inputnya agar tetap rata (*flat*), bersih, dan konsisten. *(Bayangan hanya diperbolehkan pada cangkang modal/dialog terluar atau menu overlay mengambang.)*
2. **Dilarang `prefixIcon` / `leadingIcon` Dekoratif pada Kolom Teks:**
   - Seluruh `TextField` / `TextFormField` untuk input teks biasa (`Title`, `Name`, `Location / Room`, `Meeting Link`, `Notes`, `Description`, `Email`, `Username`, `Password`, `Phone`, `Bio`) **wajib tanpa ikon di dalam kotak input**.
3. **Ikon yang Wajib Dipertahankan (Fungsional):**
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
4. **Urutan Field Baku (*Canonical Form Order*):**
   - Seluruh form wajib mengikuti urutan logis dari atas ke bawah:
     1. **Identitas Utama:** Tipe/Kategori (`Schedule Type`, `Task Category`) & Judul/Nama (`Course`, `Task Title`, `Task Name`, `Meeting Title`, `Schedule Title`, `Milestone Title`, `Team Name`, `Full Name`).
     2. **Konteks Lokasi / Relasi / Kode:** `Location / Room`, `Team Meeting`, `Team Invite Code` (atau `Course` pada Personal Task).
     3. **Waktu & Pengulangan:** `Date` / `Submission Deadline` / `General Deadline`, `Time Duration`, `Repeat Weekly`.
     4. **Bobot / Pemilihan Item:** `Task Grade Weight`, `Assign To`, `Select Tasks to Include`.
     5. **Field Opsional (`Additional Details` jika `>= 2` field):** Field opsional non-deskripsi (`Milestone (Optional)`, `Course Grading Rubric (Optional)`, `Meeting Link / URL (Optional)`, `Tags`) berada di atas, dan **`Description` / `Notes` / `Objective / Notes` / `Status / Bio` WAJIB selalu berada di posisi paling bawah** sebelum tombol aksi.
5. **Tombol Submit & Delete Sticky di Bawah (*Sticky Footer Actions*):**
   - Seluruh form (kecuali form Auth: Login, Register, Forgot Password, Reset Password) **wajib menempatkan tombol Submit & Delete secara sticky di bagian bawah** (`Scaffold.bottomNavigationBar` untuk halaman penuh atau di luar `Flexible`/`Expanded(SingleChildScrollView)` untuk modal/dialog), sehingga tidak ikut ter-scroll.
   - **Mode Edit (`Delete` di Kiri `Submit` & Lebih Kecil):** Saat form berada di mode Edit, tombol **Delete** (`OutlinedButton` kompak berwarna `AppColors.primary`) **wajib diletakkan di sebelah kiri tombol Submit (`Save Changes`)** dalam satu `Row` dengan lebar lebih kecil (konten kompak + `SizedBox(width: 10..12)` + `Expanded` tombol Submit). Dilarang menaruh tombol Delete di dalam area scroll di bawah Submit.
6. **Header Ikut Ter-Scroll (*Scrollable Header*):**
   - Pada form layar penuh (`Scaffold`), header form (tombol back `38×38dp` & judul halaman) **wajib diletakkan di dalam area scroll** (`SingleChildScrollView` / `SliverList`) sehingga ikut naik saat pengguna scroll ke bawah (seperti `CreateTaskPage` dan `CreateTaskTeamPage`). Dilarang memakai `AppBar` statis pada form.
7. **Liquid Toggle (`ImpalLiquidToggle`):**
   - Seluruh toggle on/off pada form dan pengaturan wajib menggunakan [`ImpalLiquidToggle`](../../frontend/lib/presentation/common_widgets/impal_liquid_toggle.dart) (adaptasi `LiquidToggle` dari `flutter_motion_studio`: durasi `240ms`, `Curves.easeInOutCubic`, *volume-preserving droplet stretch & squash*, track dark-slate `#252932` → `#323846` + border `#434A59` saat OFF, adaptif `activeColor` saat ON, serta patuh *reduced motion*). Dilarang memakai `Switch` Material bawaan.

---

## 6. Koneksi Wajib Backend Dart Frog & Database PostgreSQL

1. **Zero Dummy-Only Submission:**
   - Seluruh form (`Create`, `Edit`, `Delete`, `Auth`, `Edit Profile`, `Settings`, `Schedule`, `Task`, `Team Task`, `Meeting`, `Milestone`, `Create/Join Team`, dan `Course Rubric`) **wajib terhubung secara nyata (*end-to-end*) ke Backend Dart Frog API & Database PostgreSQL** (`db_manajemen_tugas`).
   - Dilarang membiarkan submit form hanya menyimpan ke state memori lokal/mock tanpa persistensi API + DB (kecuali fallback offline sementara yang tetap disinkronkan).
2. **Kontrak API, Loading, & Error Handling:**
   - Saat submit, tombol aksi wajib menampilkan indikator loading sambil **mempertahankan label teksnya** dan memblokir *double-submit* (`_isSubmitting`).
   - **Validasi No-Op pada Form Edit / Settings:** Jika pengguna menekan `Save Changes` tanpa mengubah nilai field apa pun dibanding kondisi awal, form **wajib langsung menutup diri** tanpa indikator loading, tanpa request API, dan tanpa notifikasi sukses/update.
   - Gunakan envelope JSON baku (`{ "status": "success" | "error", "message": "...", "data": {} }`), JWT Bearer auth pada rute privat, dan tampilkan feedback hasil API ke pengguna via `PopUpPemberitahuan` / `TopToast`.
   - Jika endpoint/kolom DB belum tersedia untuk field form baru, buat/perbarui endpoint Dart Frog & skema PostgreSQL terlebih dahulu sesuai [backend_dart_frog_rules.md](./backend_dart_frog_rules.md) dan jalankan siklus `sync-project-skills`.

---

## 7. Anti-Patterns Khusus

- **Dilarang** memakai `ValueKey` yang bergantung pada nilai terpilih (`ValueKey(selectedId)`) pada `ImpalDropdownField` karena memicu remount dan menghilangkan animasi tutup.
- **Dilarang** menaruh field opsional di luar `Additional Details` apabila form memiliki `2` atau lebih field opsional.
- **Dilarang** meletakkan `Description`, `Notes`, atau `Objective / Notes` di tengah form; field tersebut wajib selalu berada di posisi paling bawah.
- **Dilarang** menggunakan `hintText` berawalan `"e.g."` atau kalimat tanpa `"..."` pada input teks.
- **Dilarang** membuat form yang hanya mengubah state UI lokal tanpa memanggil API Backend Dart Frog dan menyimpan ke PostgreSQL.
- **Dilarang** memakai `Switch` Material bawaan pada form/pengaturan; wajib memakai [`ImpalLiquidToggle`](../../frontend/lib/presentation/common_widgets/impal_liquid_toggle.dart).
- **Dilarang** menambahkan `boxShadow` pada kotak input formulir (`TextField`, `ImpalDropdownField`, `AssigneeDropdown`, date/time picker) baik di Desktop maupun Mobile.
- **Dilarang** menambahkan garis pembatas (`Divider`, `VerticalDivider`, atau border pemisah header/footer/antar-kolom) di dalam dialog/modal formulir; gunakan spasi bersih (*whitespace*) sebagai pemisah antarbagian dan antarkolom.
