# Desktop Form Modal & Mobile Wording Parity Rules
<!-- Lokasi Resmi: .agents/rules/desktop_form_modal_rules.md -->

## 1. Tujuan & Lingkup Penggunaan
Aturan ini mengikat seluruh modal/dialog formulir Desktop (`>= 1024 dp`) maupun modal terpadu Mobile–Desktop pada proyek **IMPAL**.

> **Desktop Mobile-Form Pop-Up Law:** Seluruh formulir pada Desktop wajib menggunakan **widget formulir Mobile asli** yang dibungkus dalam pop-up dialog terpusat via `showDesktopMobileFormPopup` (`common_widgets/desktop_mobile_form_popup.dart`, ukuran tetap `500 × 620 dp` dengan `maxHeightFactor: 0.88`, `MediaQuery` mobile-clamped, area tengah scrollable, header & tombol CTA footer sticky) — dilarang memakai form desktop terpisah atau slide drawer untuk formulir, **kecuali `DesktopPersonalTaskModal.show`** yang memakai **Centered 1-Column Desktop Modal** berukuran tetap (`500 × 620 dp`, latar `AppColors.bgPrimary` dengan input `AppColors.bgCard`, header sticky 1 baris `Create Task`/`Edit Task` + `Alert On/Off` + `[✕]`, area tengah scrollable, tanpa garis pembatas `Zero Modal Dividers`, dan footer sticky dengan tombol CTA full-width / `Delete Task` di kiri saat Edit) dengan tetap menjaga paritas wording & field mobile:
- `DesktopPersonalTaskModal.show` → `DesktopPersonalTaskModal` (`features/task/widgets/desktop/desktop_personal_task_modal.dart`, 1-column `500 × 620 dp`)
- `DesktopScheduleModal.show` → `ScheduleFormPage` (`features/schedule/schedule_form_page.dart`)
- `DesktopTeamTaskModal.show` → `CreateTaskTeamPage` (`features/team/create_task_team.dart`)
- `DesktopTeamMeetingModal.show` / `showEdit` → `PopUpCreateMeeting` (`features/team/pop_up_create_meeting.dart`)
- `PopUpCreateMilestone.show` → `PopUpCreateMilestone` (`features/team/widgets/pop_up_create_milestone.dart`, `MediaQuery` mobile-clamped)
- `PopUpJoinTeam` & `PopUpCreateTeam` (`features/team/`)
- `DesktopEditProfileModal.show` → `EditProfilePage` (`features/profile/edit_profile_page.dart`)
- `DailyBriefingSettingsModal.show` → `DailyBriefingSettingsModal` (`features/profile/widgets/daily_briefing_settings_modal.dart`)
- `DeadlineAlertSettingsModal.show` → `DeadlineAlertSettingsModal` (`features/profile/widgets/deadline_alert_settings_modal.dart`)
- `CourseEditorDialog.show` / Smart Priority Add Course → `CourseFormPage` (`features/smart_system/course_form_page.dart`)
- `DesktopChangePasswordModal` (`features/profile/widgets/desktop/desktop_profile_modals.dart`)

---

## 2. Hukum Paritas Wording & Header Mobile (Strict Mobile Parity Law)

1. **Dilarang Menambah Subtitle Ekstra di Bawah Judul Modal:**
   - Jika halaman/modal versi **Mobile** tidak menampilkan teks deskriptif/subjudul di bawah judul utama, maka modal **Desktop** juga **DILARANG KERAS** menambahkan kalimat subjudul dari FigCraft (contoh: jangan tambahkan *"Add a weekly lecture..."*, *"Team Task Details"*, *"Meeting Details"*, atau kalimat penjelasan di bawah judul).
   - Header modal cukup menampilkan judul utama (`Add Schedule`, `Create Task`, `Create Team Task`, `Create Meeting`, `Create Milestone`, `Join Team`, `Create Team`, `Edit Profile`, `Change Password`) + kontrol kanan atas (`Alert On`/`Alert Off` bila relevan & tombol `[✕]`). *(Seluruh aturan ikon, placeholder `"Enter ..."`/`"Add ..."`, dan `Additional Details` mengacu pada [form_design_rules.md](./form_design_rules.md).)*

2. **Kata-Kata & Subjudul Bagian Wajib Mengikuti Mobile Secara Persis:**
   - Dilarang mengganti istilah mobile dengan istilah baru dari FigCraft:
     - **Schedule (`DesktopScheduleModal`):** `Schedule Type` (`Lecture`, `Meeting`, `External`), `Course` / `Meeting Title` / `Schedule Title`, `Location / Room`, `Date` (`d MMM yyyy`, **tanpa kotak hari terpisah**), **`Time Duration`** (dua kotak jam `HH:mm` dengan pemisah `-`, tanpa prefix `Start:`/`End:` dan tanpa badge `Duration (Valid)` tambahan), **`Repeat Weekly`** (satu baris switch tanpa teks tambahan), dan `Additional Details` (`Meeting Link / URL (Optional)`, `Notes (Optional)`), CTA `Create Schedule` / `Create Meeting` / `Save Changes`.
     - **Personal Task (`DesktopPersonalTaskModal`):** `Task Category` (`College Task`, `Personal`), `Task Title`, `Course`, `Submission Deadline`, `Task Grade Weight` (`Automatic` menyembunyikan `High`/`Medium`/`Low`), dan `Additional Details` (`Tags`, `Notes & Instructions`).
     - **Team Task (`DesktopTeamTaskModal`):** `Task Name`, `Submission Deadline`, `Assign To`, `Task Grade Weight`, dan `Additional Details` (`Milestone (Optional)`, `Tags`, `Description`).
     - **Team Meeting (`DesktopTeamMeetingModal` & `PopUpCreateMeeting`):** `Meeting Title`, `Location / Room`, `Date`, `Time Duration` (`[Start] - [End]`), `Repeat Weekly`, dan `Additional Details` (`Meeting Link / URL (Optional)`, `Notes (Optional)`). Ketika dibuka dari **`DashboardTeamPage`** (`showTeamMeetingOption: false`), checkbox & pemilih `Team Meeting` otomatis disembunyikan baik di Mobile maupun Desktop.
     - **Join & Create Team:** `Join Team` (4 kotak persegi 1:1 rata tengah + lookup dinamis `TEAM FOUND` / `TEAM NOT FOUND` saat 4 karakter terisi), `Create Team` (`Team Name`, `Team Invite Code` dengan `[↻ Generate New]` di kanan judul dan tombol salin **ikon murni**, serta `Additional Details` berisi `Description (Optional)` & `Course Grading Rubric (Optional)`).

3. **Title Case & 100% Bahasa Inggris (Dilarang ALL-CAPS):**
   - Seluruh label field, judul bagian, dan teks tombol wajib menggunakan **Title Case Bahasa Inggris** sesuai versi mobile (misal: `Time Duration`, `Full Name`, `Current Password`), **DILARANG** menyalin teks **FULL KAPITAL** (`COURSE NAME`, `TIME SLOT`, `NAMA LENGKAP`, `CURRENT PASSWORD`) atau Bahasa Indonesia dari FigCraft.

---

## 3. Spesifikasi UI, Interaksi & Anti-Patterns

- **Quick Dismiss Tanpa Tombol `Cancel` Redundan:** Gunakan tombol `[✕]` di pojok kanan atas untuk menutup modal; **dilarang** menampilkan tombol `Cancel` di pojok kiri bawah modal form yang sudah memiliki `[✕]`. Mode Edit menampilkan `[Delete ...]` di kiri + `[Save Changes]` di kanan; mode Create menampilkan tombol CTA full-width.
- **Unfocus Sebelum Menutup Modal:** Selalu panggil `FocusManager.instance.primaryFocus?.unfocus();` sebelum `Navigator.of(context).pop()` agar tidak memicu *white flash* pada Flutter Web.
- **Border Fokus Adaptif:** `border` dan `enabledBorder` menggunakan `AppColors.borderSubtle` (`#3B4150`); border hanya berubah oranye (`AppColors.primary` / `#FA6144`) saat `focusedBorder` (ditekan/aktif).
- **Zero Overflow (`Row` Headers):** Seluruh label teks di dalam `Row` header form wajib dibungkus `Expanded` atau `Flexible(child: Text(..., maxLines: 1, overflow: TextOverflow.ellipsis))`.
- **Zero Modal Dividers (*Tanpa Garis Pembatas pada Dialog Form*):** Pada modal/dialog formulir Desktop, **dilarang** menambahkan garis pembatas (`Divider`, `VerticalDivider`, atau `Border` horizontal/vertikal) di bawah header, di atas footer, maupun di antara kolom; pisahkan area header, kolom, dan footer secara bersih menggunakan ruang kosong (*whitespace/spacing*, misal `24–28 dp` antar-kolom).
