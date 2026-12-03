# Frontend Mobile Optimization Checklist (IMPAL Smart To-Do List)

Daftar optimasi khusus **Mobile (Android & iOS)** hasil audit statis seluruh codebase `frontend/`. Seluruh item dirancang untuk meningkatkan performa (**60 FPS HP Kentang**, pengurangan rebuild, efisiensi memori/jaringan, dan ukuran APK) **tanpa menurunkan kualitas UI/UX** sedikit pun.

---

## Fase 1 — Prioritas Tinggi (60 FPS Rendering, Rebuild Scope & Memori Kartu)

- [x] **1. Isolasi build tab Mobile & gabung double `setState()` di `HomePage`**
  - **Lokasi:** `lib/presentation/features/dashboard/home_page.dart` (baris 192–197, 469–563)
  - **Masalah:** `dashboardContent` dan `_buildOngoingTaskSlivers()` tetap di-build di setiap `HomePage.build()` meskipun pengguna sedang berada di tab lain (`_currentTab != 0`). Selain itu, `_syncTeamsFromRepo()` memanggil `setState()` lalu langsung memanggil `_syncTasksFromRepo()` yang memanggil `setState()` kedua kali secara sinkron.
  - **Optimasi:** Pindahkan konten tab Home ke sub-widget/builder terpisah agar hanya rebuild saat data Home berubah, dan gabungkan pembaruan state di `_syncTeamsFromRepo()` + `_syncTasksFromRepo()` menjadi satu `setState()`.

- [x] **2. Ubah `TaskAccordionReveal` dari `Offstage` menjadi Lazy `WidgetBuilder`**
  - **Lokasi:**
    - `lib/core/widgets/task_accordion_reveal.dart` (baris 82–128)
    - `lib/presentation/features/dashboard/widgets/home_task_card.dart` (baris 53–70, 227–400)
    - `lib/presentation/features/task/widgets/task_expandable_card.dart` (baris 62–79, 260–400)
  - **Masalah:** `Offstage(offstage: true)` tetap membangun seluruh Element/RenderObject dan menghitung layout ~150 baris detail (Group Member, Course, Rubric, Notes, Date Created, Centroid, tombol Edit) untuk semua kartu yang sedang tertutup. `_shouldShowDeleteRestrictionNotice()` juga mengeksekusi lookup `TeamRepository().resolveTeamForTask` + `hasTeamPermission` di setiap build kartu terlipat.
  - **Optimasi:** Terima `WidgetBuilder` pada `TaskAccordionReveal` dan kembalikan `const SizedBox.shrink()` saat `p <= 0.001` agar subtree detail & pengecekan izin hanya dijalankan ketika kartu mulai dibuka.

- [ ] **3. Lazy-init `AnimationController` & optimasi animasi undo di `TaskSwipeRevealAction`**
  - **Lokasi:** `lib/core/widgets/task_swipe_reveal_action.dart` (baris 120–139, 658–682, 774–794)
  - **Masalah:**
    - Setiap kartu task/schedule langsung mengalokasikan 4 `AnimationController` di `initState()` (+1 dari `OneAtATimeAccordionMixin` = 5 controller per kartu), padahal sebagian besar kartu tidak pernah masuk fase undo/collapse.
    - Pada animasi undo, 2 widget `Opacity` memicu offscreen `saveLayer` GPU, `_buildInlineUndoStripContent` di-rebuild tiap frame, dan progress bar memakai `FractionallySizedBox(widthFactor: remaining)` yang memicu re-layout di 60 FPS.
  - **Optimasi:**
    - Lazy-init `_undoTransitionController`, `_undoClockController`, dan `_collapseController` hanya saat `_enterUndoFlow()` dipanggil.
    - Hoist child undo strip di luar `AnimatedBuilder` dan ganti `Opacity` ke `FadeTransition`.
    - Ganti `FractionallySizedBox` pada countdown bar ke `Transform.scale(scaleX: remaining, alignment: Alignment.centerLeft)` agar murni compositor-only.

- [ ] **4. Hilangkan `setState()` 60 FPS saat drag/snap di `ImpalMotionBottomSheet`**
  - **Lokasi:** `lib/presentation/common_widgets/impal_motion_bottom_sheet.dart` (baris 168–178, 201, 407–460)
  - **Masalah:** Setiap tick animasi/drag memanggil `setState()` yang memanggil ulang `widget.builder(context, _scrollController)`, me-rebuild seluruh isi bottom sheet (`TeamMembersSheet`, `DeadlineAlertSettingsModal`, `DailyBriefingSettingsModal`, `TeamSettingsSheet`, dll.) 60 kali per detik. Juga memakai `MediaQuery.of(context)` yang terlalu luas.
  - **Optimasi:** Pindahkan `_dragOffsetY`, `_rubberBandStretch`, dan `_activeSnapFraction` ke `ValueNotifier` + `ValueListenableBuilder` dengan meng-cache hasil `widget.builder(...)` sebagai `child:`. Ganti `MediaQuery.of(context)` ke `MediaQuery.sizeOf`, `viewInsetsOf`, `viewPaddingOf`, dan `disableAnimationsOf`.

---

## Fase 2 — Prioritas Menengah (Animasi GPU, Virtualisasi List & Komputasi `build()`)

- [ ] **5. Optimasi animasi compositor di `ImpalBottomNavBar` (Speed Dial)**
  - **Lokasi:** `lib/presentation/common_widgets/impal_bottom_nav_bar.dart` (baris 446–500)
  - **Masalah:** Di dalam `AnimatedBuilder(_fanController)`, posisi item mengubah `Positioned(bottom: animatedBottom)` (memicu re-layout tiap frame), memakai `Opacity` (`saveLayer`), dan me-rebuild seluruh `Material`/`InkWell`/`Row`/`Container` tiap frame.
  - **Optimasi:** Gunakan `Positioned` tetap + `Transform.translate` untuk pergerakan vertikal, ganti `Opacity` ke `FadeTransition`, dan hoist struktur tombol speed dial ke `child:`.

- [ ] **6. Optimasi animasi expand/collapse di `IconExpandSearchToolbar`**
  - **Lokasi:** `lib/presentation/common_widgets/icon_expand_search_toolbar.dart` (baris 223–370)
  - **Masalah:** Memakai 3 `Opacity(...)` (`saveLayer`) sekaligus di dalam `AnimatedBuilder` dan me-rebuild `leadingToolbar`, tombol close, dan `TextField` pada setiap frame transisi.
  - **Optimasi:** Ganti `Opacity` ke `FadeTransition` (dengan `Animation` turunan) dan hoist widget statis (`leadingToolbar`, tombol close, `TextField`) agar tidak di-rebuild tiap frame.

- [ ] **7. Virtualisasi & optimasi opacity carousel jadwal di `ImpalScheduleCard`**
  - **Lokasi:** `lib/presentation/common_widgets/impal_schedule_card.dart` (baris 541–637)
  - **Masalah:** Carousel horizontal memakai `SingleChildScrollView` + `Row` (seluruh kartu di-mount sekaligus) dan tiap kartu memasang `AnimatedBuilder` + `Opacity` (`saveLayer`) pada `_scrollController`.
  - **Optimasi:** Konversi ke `ListView.builder(scrollDirection: Axis.horizontal)` dengan `itemExtent` tetap (jika seragam) dan lewati `Opacity` saat `distance == 0` (kartu fokus penuh).

- [ ] **8. Clamp offset & gabungkan `Transform` di `HomeParallaxScroll`**
  - **Lokasi:** `lib/presentation/features/dashboard/widgets/home_parallax_scroll.dart` (baris 67–105)
  - **Masalah:** Saat pengguna menggulir daftar panjang ke bawah, `AnimatedBuilder` tetap mengeksekusi transform pada setiap piksel scroll (`parallaxY` naik tanpa batas) walau header sudah di luar layar, dan memakai 2 nested `Transform` (`Transform.translate` + `Transform.scale`).
  - **Optimasi:** Clamp `offset` (maksimal ~350–400dp) sehingga tidak ada pembaruan layer saat header offscreen, dan gabungkan translate + scale ke satu `Transform(transform: Matrix4...)`.

- [ ] **9. Virtualisasi list di `TeamListContentView` & `DashboardTeamPage`**
  - **Lokasi:**
    - `lib/presentation/features/team/team_list_page.dart` (baris 304, 463)
    - `lib/presentation/features/team/dashboard_team_page.dart` (baris 767–785, 1243, 1518)
  - **Masalah:** Keduanya masih mengirim `ongoingSection: Column(...)` ke `HomeParallaxScroll` sehingga seluruh kartu tim/tugas tim di-build sekaligus, berbeda dari `HomePage`, `TaskPage`, dan `SchedulePage` yang sudah memakai `ongoingSlivers: [SliverList.builder(...)]`.
  - **Optimasi:** Migrasi keduanya ke `ongoingSlivers` menggunakan `SliverList.builder` dan bungkus tiap item dengan `RepaintBoundary`.

- [ ] **10. Kurangi komputasi berulang di `build()` & perbaiki deduplikasi $O(N^2)$**
  - **Lokasi:**
    - `lib/presentation/features/task/task_page.dart` (baris 482–529)
    - `lib/presentation/features/profile/profile_page.dart` (baris 91–123)
    - `lib/presentation/features/team/models/team_task_repository.dart` (baris 169–193)
    - `lib/presentation/features/team/widgets/pop_up_create_milestone.dart` (baris 396) & `submission_deadline_picker.dart` (baris 52)
  - **Masalah:**
    - `TaskContentView.build()` dan `ProfilePage._withLiveStats()` menjalankan `mergeVisibleTasksForUser` + sorting + beberapa pass `.where()` ulang pada setiap rebuild.
    - `TeamTaskRepository.allMeetings` & `allTasks` melakukan deduplikasi pakai `list.any(...)` di dalam nested loop ($O(N^2)$).
    - `DateFormat('EEE dd MMM yyyy')` diinstansiasi berulang di dalam `build()`/formatter.
  - **Optimasi:** Cache hasil merge/filter/counter saat state repo atau filter berubah (hitung counter dalam 1 pass), gunakan `Set<String>` ($O(N)$) pada `allMeetings` & `allTasks`, dan pindahkan `DateFormat` ke `static final`.

---

## Fase 3 — Network, Caching, Storage & Background Efficiency

- [ ] **11. Tambahkan TTL & `_inFlightFetch` deduplication pada Repository yang belum terlindungi**
  - **Lokasi:**
    - `lib/presentation/features/profile/models/user_profile_model.dart` (baris 690–697, 744–812)
    - `lib/presentation/features/team/models/team_task_repository.dart` (baris 196–726)
    - `lib/presentation/features/team/models/team_repository.dart` (baris 203–420)
  - **Masalah:**
    - `UserProfileRepository.init()` tidak mengecek `_initialized`, tidak punya TTL, dan tidak punya `_inFlightFetch` — tiap membuka `ProfilePage` selalu membaca ulang storage lokal + menembak `GET /api/profile` (+ `/preferences`) + menulis ulang lokal + `notifyListeners()` 2x.
    - `TeamTaskRepository` (`fetchTasksFromApi`, `fetchMilestonesFromApi`, `fetchMeetingsFromApi`) dan `TeamRepository.fetchGroupMembers()` belum memiliki map TTL & in-flight per `teamCode`, sehingga tap Edit di `HomePage`/`TaskPage` atau app resume di `DashboardTeamPage` selalu menembak API ulang.
  - **Optimasi:** Tambahkan `_fetchTtl` (mis. 45 detik) dan `Map<String, Future<...>> _inFlight` per `teamCode` (serta guard pada `UserProfileRepository.init()`/`fetchProfileFromApi()`).

- [ ] **12. Seragamkan akses token/userId lewat `AuthSessionCache`**
  - **Lokasi:**
    - `lib/core/services/reminder_notification_service.dart` (baris 218)
    - `lib/presentation/features/notifikasi/models/notification_repository.dart` (baris 196, 258, 298, 324)
    - `lib/presentation/features/profile/models/user_profile_model.dart` (baris 746, 858, 914)
    - `lib/presentation/features/team/models/team_task_repository.dart` (baris 503)
    - `lib/presentation/features/task/models/tag_repository.dart` (baris 197)
  - **Masalah:** Masih memanggil `SharedPreferences.getInstance()` berulang kali pada jalur rutin (termasuk timer 45 detik di `ReminderNotificationService`) padahal `AuthSessionCache` sudah tersedia.
  - **Optimasi:** Arahkan seluruh pembacaan token/userId ke `AuthSessionCache.instance`.

- [ ] **13. Batch persistensi & indeks $O(1)$ pada `ReminderNotificationService` dan `NotificationRepository`**
  - **Lokasi:**
    - `lib/core/services/reminder_notification_service.dart` (baris 227–267, 509–547)
    - `lib/presentation/features/notifikasi/models/notification_repository.dart` (baris 220–222)
  - **Masalah:** Saat beberapa reminder jatuh tempo sekaligus, `_saveTriggeredKeys()` men-serialize seluruh 250 key JSON ke `SharedPreferences` pada tiap iterasi loop. `NotificationRepository.hasDedupKey()` juga melakukan linear scan `.any()`.
  - **Optimasi:** Simpan `_saveTriggeredKeys()` cukup 1x di akhir `evaluateNow()` jika ada key baru yang ditambahkan, dan pelihara `Set<String>` index untuk `dedupKey` di `NotificationRepository`.

- [ ] **14. Ganti `MediaQuery.of(context)` yang terlalu luas**
  - **Lokasi:**
    - `lib/main.dart` (baris 58–63)
    - `lib/presentation/common_widgets/impal_dropdown_field.dart` (baris 139, 155)
  - **Masalah:** `MediaQuery.of(context)` di root `MaterialApp.builder` berlangganan seluruh perubahan `MediaQuery` (termasuk setiap frame animasi `viewInsets` keyboard).
  - **Optimasi:** Gunakan granular lookup (`MediaQuery.sizeOf`, `paddingOf`, `viewInsetsOf`, `disableAnimationsOf`) di komponen yang hanya butuh properti tertentu, dan evaluasi ulang kebutuhan override `alwaysUse24HourFormat` di root builder (atau pindahkan hanya ke `showTimePicker` / picker kustom).

- [ ] **15. Satukan pembersihan Timer & Cache pada semua jalur Logout Mobile**
  - **Lokasi:**
    - `lib/presentation/features/team/dashboard_team_page.dart` (baris 913–929)
    - `lib/presentation/features/dashboard/widgets/home_header.dart` (baris 70–89)
  - **Masalah:** Jalur logout di standalone `DashboardTeamPage` tidak menghentikan `ReminderNotificationService().stopAndReset()` (timer 45 detik tetap berjalan setelah logout) dan tidak membersihkan `AuthSessionCache`, `UserProfileRepository`, `NotificationRepository`, `ScheduleRepository`, maupun `TaskTagRepository`.
  - **Optimasi:** Buat satu helper terpusat (mis. `SessionLogoutService.logout()`) agar semua jalur logout membersihkan timer, cache memori, dan preferensi secara konsisten.

---

## Fase 4 — Ukuran APK, Dead Code, Android Build & Production Logging

- [ ] **16. Bersihkan skema Isar DB yang tidak terpakai**
  - **Lokasi:** `lib/data/local/isar_service_io.dart` (baris 47–60) & `lib/data/local/collections/*.dart`
  - **Masalah:** `Isar.open()` memuat 7 koleksi (~14.000 baris `.g.dart`), padahal 5 koleksi (`Task`, `Agenda`, `Course`, `TodoItem`, `Group`) memiliki **0 pemanggil** di luar `data/local/`. Hanya `TagCollection` dan `UserCollection.preferencesJson` yang dipakai (dan keduanya sudah punya fallback `SharedPreferences`).
  - **Optimasi:** Hapus 5 koleksi yang tidak digunakan (atau konsolidasi ke satu mekanisme penyimpanan lokal jika Isar belum digunakan untuk offline-first penuh) guna mempercepat startup `Isar.open()`, waktu kompilasi, dan memangkas ukuran APK (`isar_flutter_libs`).

- [ ] **17. Hapus dependency tidak terpakai, aktifkan R8 Shrinking Android, bundle font Inter lokal & guard `debugPrint`**
  - **Dependency:** Hapus `flutter_localizations` di `pubspec.yaml` (baris 13–14) karena memiliki **0 import** di `lib/`.
  - **Android Release Build:** Aktifkan `isMinifyEnabled = true` dan `isShrinkResources = true` pada `buildTypes.release` di `android/app/build.gradle.kts` (baris 32–38).
  - **Local Font:** Daftarkan file font `Inter` (`Regular`, `Medium`, `SemiBold`, `Bold`, `ExtraBold`) di `assets/fonts/` dan `pubspec.yaml` agar render teks di mobile langsung konsisten (0ms, tanpa fallback font sistem).
  - **Logging Produksi:** Bungkus seluruh 69 pemanggilan `debugPrint(...)` di repository (`team_task_repository.dart`, `task_repository.dart`, `team_repository.dart`, `schedule_repository.dart`, `course_rubric_repository.dart`, `user_profile_model.dart`, `notification_repository.dart`, `tag_repository.dart`, `reminder_notification_service.dart`, `isar_service_io.dart`) dengan `if (kDebugMode)` agar interpolasi string tidak berjalan di release build dan tidak membocorkan log.

---

## Kriteria Verifikasi Setelah Implementasi

- [ ] `flutter analyze` → **0 Error, 0 Warning**
- [ ] `flutter test` → seluruh unit & widget test lulus tanpa regresi UI/UX
- [ ] Uji manual pada viewport sempit (`320–360 dp`) dan standar (`390 dp`) → **0 overflow**, animasi 60 FPS halus di mode profile/release
