# Checklist Optimasi Frontend Flutter (Keringanan Aplikasi & Beban Server)

**Tanggal Audit:** 2026-12-02  
**Target:** Mengurangi beban request ke server Dart Frog/PostgreSQL serta meringankan CPU, RAM, disk I/O, dan menjaga 60 FPS di frontend **tanpa mengubah tampilan UI**.  
**Cakupan:** `frontend/lib/` (`194` file Dart), `frontend/pubspec.yaml`, `frontend/web/index.html`.

---

## Prioritas 1 — Optimasi Beban Server & Jaringan (Dampak Tertinggi)

- [x] **1. Hapus Request ID Dummy (`1..4`) & Triple-Sync Saat Startup**
  - **Lokasi:**
    - `frontend/lib/presentation/features/team/models/team_repository.dart` (baris `13–58`)
    - `frontend/lib/presentation/features/dashboard/home_page.dart` (baris `107–111`, `146–194`)
  - **Masalah:**
    1. `TeamRepository` mengisi `_teams` dengan 4 tim dummy (`id: '1'..'4'`). Saat `HomePage.initState()` memanggil `_syncTeamsFromRepo()`, `apiTeams.isNotEmpty` bernilai `true` lalu memanggil `_syncAssignedTeamTasksFromApi()` → mengirim `GET /api/groups/1..4/tasks` dan `GET /api/groups/1..4` ke server untuk ID fiktif.
    2. Setelah `fetchTeamsFromApi()` selesai, `teamsNotifier` memicu `_syncTeamsFromRepo()` (panggilan ke-2) dan callback `.then((_) => _syncAssignedTeamTasksFromApi())` memanggilnya lagi (panggilan ke-3).
  - **Saran Perbaikan:**
    - Kosongkan `_teams` secara default di runtime API (gunakan fixture hanya saat offline/testing) dan tambahkan flag `_hasFetchedFromApi`.
    - Hapus pemanggilan ganda `_syncAssignedTeamTasksFromApi()` di `.then(...)` atau pastikan sinkronisasi hanya berjalan 1× setelah `fetchTeamsFromApi()` sukses.

- [x] **2. Hentikan Badai Duplikasi `GET /api/courses?scope=mine` (6–10× per Load)**
  - **Lokasi:**
    - `frontend/lib/presentation/features/smart_system/models/course_rubric_repository.dart` (baris `225–229`)
    - `frontend/lib/presentation/features/team/models/team_repository.dart` (baris `84`, `197`, `401`, `444`)
    - `frontend/lib/presentation/features/smart_system/smart_priority_page.dart` (baris `59–67`)
  - **Masalah:**
    - `CourseRubricRepository.init()` selalu memanggil `fetchCoursesFromApi()` meskipun `_initialized == true`.
    - `TeamRepository` memanggil `await CourseRubricRepository().init()` di `fetchTeamsFromApi()`, `fetchGroupMembers()`, `kickMember()`, dan `updateMemberPermissions()`.
    - Saat `preloadAllTeamMembers()` memuat `N` tim paralel, endpoint `/api/courses?scope=mine` ditembak `N + 2` kali bersamaan. Di `SmartPriorityPage.initState()`, endpoint yang sama ditembak 3× beruntun.
  - **Saran Perbaikan:**
    - Pisahkan `ensureLocalLoaded()` (baca local storage 1×) dari `fetchCoursesFromApi({bool force = false})`.
    - Tambahkan **in-flight deduplication** (`Future<void>? _inFlightFetch`) + **cache TTL** (misal `30–60 detik`) di semua repository (`CourseRubricRepository`, `ScheduleRepository`, `TaskRepository`, `TaskTagRepository`, `TeamRepository`, `NotificationRepository`).

- [x] **3. Cegah Badai API Saat Pindah Tab (`HomePage`)**
  - **Lokasi:**
    - `frontend/lib/presentation/features/dashboard/home_page.dart` (baris `493–541`)
    - `frontend/lib/presentation/features/task/task_page.dart` (baris `174–188`)
    - `frontend/lib/presentation/features/team/team_list_page.dart` (baris `195–202`)
    - `frontend/lib/presentation/features/schedule/schedule_page.dart` (baris `241`)
  - **Masalah:**
    - `HomePage` memakai `AnimatedSwitcher` yang men-dispose tab lama setiap pindah tab, lalu tab baru menjalankan `initState()` dari nol dan memicu 3–10 HTTP request baru.
  - **Saran Perbaikan:**
    - Dengan cache TTL + in-flight guard di repository (poin #2), `initState()` tab tidak akan memukul server ulang bila data masih segar (pull-to-refresh tetap pakai `force: true`).
    - Opsional: pertahankan state tab aktif menggunakan lazy `IndexedStack` (tetap bisa dipadukan efek fade agar tampilan/transisi identik).

- [x] **4. Aktifkan Connection Pooling / HTTP Keep-Alive di `ApiClient`**
  - **Lokasi:** `frontend/lib/core/network/api_client.dart` (baris `33–165`)
  - **Masalah:**
    - Method statis `ApiClient.get/post/put/delete/patch` memanggil top-level `http.get/post/...` yang membuat dan langsung menutup `http.Client()` baru di setiap request (tidak ada socket reuse / Keep-Alive).
  - **Saran Perbaikan:**
    - Gunakan satu `static final http.Client _sharedClient = http.Client();` untuk semua method statis di `ApiClient`.

- [x] **5. Hapus Request Ganda & Request Pasti-404 pada Mutasi Tim & Meeting**
  - **Lokasi:**
    - `frontend/lib/presentation/features/schedule/models/schedule_repository.dart` (baris `291–366`)
    - `frontend/lib/presentation/features/team/team_list_page.dart` (baris `209–214`)
    - `frontend/lib/presentation/features/team/models/team_repository.dart` (baris `676`)
    - `frontend/lib/presentation/features/dashboard/home_page.dart` (baris `878`)
    - `frontend/lib/presentation/features/team/pop_up_join_team.dart` (baris `54`)
  - **Masalah:**
    - Saat update/toggle alert meeting tim, `ScheduleRepository.updateSchedule()` memanggil `PUT /api/groups/<id>/meetings/<id>` lalu tetap menembak `PUT /api/agenda/<id>` yang berujung `404`. Di `team_list_page.dart`, `_toggleScheduleAlert()` memanggil `ScheduleRepository().updateSchedule()` sekaligus `TeamTaskRepository().updateMeeting()` (total 3 HTTP request untuk 1 klik).
    - `joinTeamApi()` sudah memanggil `fetchTeamsFromApi()`, namun pemanggilnya di `home_page.dart:878` dan `pop_up_join_team.dart:54` memanggilnya lagi.
  - **Saran Perbaikan:**
    - Di `ScheduleRepository.updateSchedule()`, jika `isTeamMeeting == true` dan sudah di-handle `TeamTaskRepository.updateMeeting()`, langsung `return` tanpa memanggil `PUT /api/agenda/<id>`. Hapus panggilan ganda di `team_list_page.dart:212–214`.
    - Hapus `fetchTeamsFromApi()` berulang di `home_page.dart:878` dan `pop_up_join_team.dart:54`.

- [x] **6. Debounce Sinkronisasi Preferensi Profil**
  - **Lokasi:** `frontend/lib/presentation/features/profile/models/user_profile_model.dart` (baris `784–792`, `878–881`)
  - **Masalah:**
    - Setiap toggle/switch preferensi langsung menembak `PUT /api/profile/preferences` tanpa debounce (jika 4 toggle diubah cepat → 4 request `PUT` beruntun).
  - **Saran Perbaikan:**
    - Tambahkan debounce `500–800 ms` pada `_syncPreferencesToBackend()` sambil tetap memperbarui UI & cache lokal secara instan.

- [x] **7. Kurangi N+1 Request di `preloadAllTeamMembers()` & `fetchTasksForTeams()`**
  - **Lokasi:**
    - `frontend/lib/presentation/features/team/models/team_repository.dart` (baris `550–561`)
    - `frontend/lib/presentation/features/team/models/team_task_repository.dart` (baris `530–554`)
  - **Masalah:**
    - Memanggil `GET /api/groups/<id>` dan `GET /api/groups/<id>/tasks` per tim (`2 × N` request) dan `preloadAllTeamMembers()` tetap menembak ulang meski anggota tim sudah ada di `_cachedMembers`.
  - **Saran Perbaikan:**
    - Lewati tim yang sudah ada di `_cachedMembers` (dengan TTL), dan lazy-load detail member saat tim dibuka atau saat cek permission dibutuhkan.

- [x] **8. Bersihkan / Optimalkan `OfflineSyncManager` yang Belum Terpakai**
  - **Lokasi:** `frontend/lib/data/local/sync/offline_sync_manager.dart` (baris `58–109`)
  - **Masalah:**
    - `_pushUnsyncedTasks()` melakukan loop `await` sekuensial dan `_pullLatestAgendas()` belum menyimpan hasil ke Isar; kelas ini juga belum dipanggil di mana pun.
  - **Saran Perbaikan:**
    - Hapus/arsipkan jika belum digunakan, atau ubah ke batch sync saat diaktifkan nanti.

---

## Prioritas 2 — Optimasi Keringanan Aplikasi (60 FPS, CPU, RAM, Disk I/O)

- [x] **9. Hilangkan Frame-by-Frame Rebuild di `ImpalGooDropRefresh`**
  - **Lokasi:** `frontend/lib/presentation/common_widgets/impal_goo_drop_refresh.dart` (baris `51–60`, `87–99`, `204–232`)
  - **Masalah:**
    - `_springController.addListener` dan `_applyDragDelta` memanggil `setState(() => _dragOffset = ...)` sehingga seluruh `widget.child` (halaman utama) ikut di-rebuild di setiap frame drag/spring.
  - **Saran Perbaikan:**
    - Ganti `_dragOffset` dengan `ValueNotifier<double>` dan bungkus hanya indikator goo-drop + `Transform.translate` memakai `ValueListenableBuilder<double>` dengan meneruskan `child: widget.child`.

- [x] **10. Memoize Perhitungan Task di `TaskContentView`**
  - **Lokasi:** `frontend/lib/presentation/features/task/task_page.dart` (baris `220–325`, `501–515`)
  - **Masalah:**
    - `_allMergedTasks` dieksekusi **4 kali** dalam 1× `build()` (merge + sort + `RegExp` berulang setiap ketikan search).
  - **Saran Perbaikan:**
    - Hitung `merged`, `scoped`, `active`, dan `completed` **1 kali saja** di awal `build()` (atau cache saat dependensi tidak berubah), dan tambah debounce ringan (`150 ms`) pada input search bila diperlukan.

- [x] **11. Virtualisasi Daftar Panjang (`SliverList.builder` / `ListView.builder`)**
  - **Lokasi:**
    - `frontend/lib/presentation/features/dashboard/home_page.dart` (baris `786–801`)
    - `frontend/lib/presentation/features/task/task_page.dart` (baris `717–763`)
    - `frontend/lib/presentation/features/schedule/schedule_page.dart` (baris `668`)
    - `frontend/lib/presentation/features/notifikasi/widgets/notification_feed_body.dart` (baris `48–95`)
  - **Masalah:**
    - Loop `for` di dalam `Column` / `ListView(children: [...])` membangun seluruh kartu sekaligus meski di luar layar.
  - **Saran Perbaikan:**
    - Ganti ke `SliverList.builder` / `ListView.builder` (untuk `NotificationFeedBody`, flatten header tanggal + item ke satu list model). Tampilan tetap 100% identik.

- [x] **12. Hentikan Timer Disk I/O 30 Detik di `SwipeHintService` Bila Tidak Perlu**
  - **Lokasi:** `frontend/lib/core/services/swipe_hint_service.dart` (baris `61–65`, `88–103`)
  - **Masalah:**
    - `Timer.periodic(Duration(seconds: 30))` terus menulis ke `SharedPreferences` selamanya bahkan setelah `_hasUsedSwipe == true` atau `_peekSessionsShown >= maxHintSessions`.
  - **Saran Perbaikan:**
    - Jangan jalankan `_flushTimer` jika hint tidak akan pernah tampil lagi, panggil `_flushTimer?.cancel()` di `markSwipeUsed()`, dan cukup flush saat lifecycle `paused`/`inactive`.

- [x] **13. Coalesce / Debounce Evaluasi `ReminderNotificationService` & `SmartPriorityRepository`**
  - **Lokasi:**
    - `frontend/lib/core/services/reminder_notification_service.dart` (baris `58–74`, `202–253`)
    - `frontend/lib/presentation/features/smart_system/models/smart_priority_repository.dart` (baris `16–23`, `56–59`)
  - **Masalah:**
    - `ReminderNotificationService` menjalankan `evaluateNow()` penuh pada setiap `notifyListeners()` dari 4 repo (~8–12× saat startup). `SmartPriorityRepository` juga rebuild sinkron pada setiap notifikasi 5 repo.
  - **Saran Perbaikan:**
    - Debounce `_onSourceChanged()` di `ReminderNotificationService` (`~500 ms`) dan gunakan dirty flag + `scheduleMicrotask` di `SmartPriorityRepository`.

- [x] **14. Ganti `MediaQuery.of(context)` ke `sizeOf` / `paddingOf`**
  - **Lokasi (13 titik):**
    - `home_page.dart:454`, `schedule_page.dart:75`, `team_list_page.dart:68`, `dashboard_team_page.dart:624`, `profile_page.dart:406`, `edit_profile_page.dart:321`, `team_milestone_card.dart:40`, `top_toast.dart:183`, `pop_up_pemberitahuan.dart:590`, `impal_dropdown_field.dart:139`, `impal_motion_bottom_sheet.dart:201,408`, `main.dart:56` (khusus `main.dart` memang butuh `copyWith`).
  - **Masalah:**
    - `MediaQuery.of(context)` menyebabkan widget rebuild di setiap frame animasi keyboard (`viewInsets`).
  - **Saran Perbaikan:**
    - Ganti menjadi `MediaQuery.sizeOf(context)` (atau `context.screenWidth`) dan `MediaQuery.paddingOf(context)`.

---

## Prioritas 3 — Hygiene Kode, Memori & Ukuran Build

- [x] **15. Cache Token & `userId` Terpusat (Kurangi 51× `SharedPreferences.getInstance()`)**
  - **Lokasi:** `_getToken()` di `TaskRepository`, `ScheduleRepository`, `TeamRepository`, `TeamTaskRepository`, `CourseRubricRepository`, `TaskTagRepository`, `NotificationRepository`, `UserProfileRepository`.
  - **Saran Perbaikan:**
    - Buat satu `AuthSessionCache` in-memory yang diisi saat login/startup dan di-clear saat logout; debounce `_persist()` (`300–500 ms`) di `ScheduleRepository` & `NotificationRepository`.

- [x] **16. Hoist `RegExp` ke `static final` (55 Lokasi)**
  - **Lokasi:** `team_task_repository.dart:1198–1202`, `reminder_notification_service.dart:153–191`, `user_profile_model.dart:185–193`, `impal_bottom_nav_bar.dart:223`, `regist_page.dart:65–89`, dll.
  - **Saran Perbaikan:**
    - Pindahkan `RegExp(...)` dari dalam method/loop menjadi `static final RegExp`.

- [x] **17. Ringankan `_BlinkingCodeCursor` (60 FPS → 2 Hz)**
  - **Lokasi:** `frontend/lib/presentation/features/team/pop_up_join_team.dart` (baris `688–721`)
  - **Saran Perbaikan:**
    - Ganti `AnimationController..repeat()` (yang hanya menghasilkan 2 nilai diskrit `1.0` / `0.15`) menjadi `Timer.periodic(const Duration(milliseconds: 550))` + toggle `bool`.

- [ ] **18. Bersihkan Dependency Tak Terpakai & Koleksi Isar**
  - **Lokasi:** `frontend/pubspec.yaml` (baris `24–29`), `frontend/lib/data/local/collections/`
  - **Saran Perbaikan:**
    - Hapus `window_manager: ^0.3.8` dari `pubspec.yaml` (0 import di `lib/`).
    - Putuskan strategi local storage: hapus koleksi Isar yang tidak terpakai (atau pindahkan cache JSON besar dari `SharedPreferences` ke Isar agar tidak dobel).

- [x] **19. Guard `debugPrint` Besar dengan `kDebugMode` (78 Lokasi)**
  - **Lokasi:** Tersebar di repository (termasuk `task_repository.dart:99–105`, `team_repository.dart:201`).
  - **Saran Perbaikan:**
    - Bungkus log payload/response dengan `if (kDebugMode)` agar alokasi string & potensi kebocoran data hilang di build rilis.

---

## Verifikasi Setelah Perbaikan

Jalankan perintah berikut dari folder `frontend/` setelah setiap fase perubahan:

```powershell
flutter analyze
flutter test
```

Pastikan `flutter analyze` menghasilkan **0 error dan 0 warning**, serta seluruh unit/widget test lulus tanpa perubahan tampilan UI.
