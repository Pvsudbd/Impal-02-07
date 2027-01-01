# 🛠️ Feature Log: Penyelarasan Team Schedule (Group & Team List), Schedule Page & Home Today's Schedule

**Tanggal**: 26 November 2026  
**Penanggung Jawab**: Yoga Perkasa Didik (Lead Backend)  
**Domain Terkait**: `agenda`, `groups` (`meeting_schedule`), `ScheduleRepository`, `TeamTaskRepository`, `TeamScheduleSection`, `HomeScheduleSection`

---

## 1. Perbaikan Aturan Tampilan & Sinkronisasi Jadwal
1. **Group Dashboard (`TeamScheduleSection` & `DesktopTeamScheduleBanner`):**
   - Di dalam Group (`isDashboard == true` / `DesktopGroupWorkspaceView`), jadwal berstatus `Overdue` kini disaring keluar — hanya `Ongoing` & `Upcoming` milik grup yang tampil.
2. **Team List (`TeamListPage` & `DesktopGroupDirectoryView`):**
   - `TeamScheduleSection` (`isDashboard == false`) & `DesktopTeamScheduleBanner` (`todayOnly: true`) menggabungkan meeting dari seluruh tim yang diikuti user (`TeamTaskRepository.allMeetings` + `ScheduleRepository`) dan memfilter khusus **tanggal hari ini**.
3. **Halaman Schedule Terpadu (`AgendaController.getAllSchedules`, `SchedulePage`, `DesktopScheduleMatrixView`):**
   - Backend `GET /api/agenda` menggabungkan `course_schedule`, `personal_schedule`, dan `meeting_schedule` milik semua grup yang dipimpin/diikuti user (dideduplikasi berdasarkan ID).
   - `DesktopScheduleMatrixView` pada mode `Today` memfilter tepat tanggal hari ini, dan seluruh halaman Schedule menampilkan jadwal kuliah, individu, dan seluruh meeting tim.
4. **Add Schedule (`Meeting` + Assign Team → Team Schedule Grup):**
   - `ScheduleRepository.addSchedule`/`updateSchedule`/`deleteSchedule` meneruskan objek ter-sinkron (UUID backend & `timeEnd`) ke `TeamTaskRepository`.
   - `TeamTaskRepository` me-resolve key berdasarkan `TeamModel.id`, `inviteCode`, dan `name` sehingga jadwal dari *Add Schedule* maupun *Create Meeting* langsung tersinkron dua arah di Schedule Page maupun Group Dashboard target (mis. `"Cihuy Otomotif"`).
   - `TeamMeetingAutocomplete` mendengarkan `TeamRepository.teamsNotifier`.
5. **Today's Schedule di Home (`HomeScheduleSection` & `DesktopStatsPanel`):**
   - Hanya menampilkan jadwal **hari ini** dengan status `Ongoing` & `Upcoming` (**tanpa `Overdue`** dan tanpa fallback ke jadwal hari lain).

