# 📋 Daftar Fitur & Endpoint yang Belum Ada di Backend (`Impal-02-07/backend`)

Dokumen ini merangkum hasil audit perbandingan antara implementasi **Frontend** (`frontend/lib/`) dan **Backend Dart Frog** (`backend/lib/routes/`).

---

## 1. Join Team — Lookup Preview 4-Karakter Kode Undangan
- **Status di Backend:** ✅ **Sudah Diimplementasikan (`GET /api/groups/lookup?code=<4_CHAR_CODE>`)**
- **Implementasi:**
  - Backend: [group_routes.dart](../backend/lib/routes/kelompok/group_routes.dart) & [group_controller.dart](../backend/lib/controllers/kelompok/group_controller.dart) (`GroupController.lookupGroup`).
  - Frontend: `TeamRepository().lookupTeamByCodeApi(code)` di [team_repository.dart](../frontend/lib/presentation/features/team/models/team_repository.dart) dan pemanggilan langsung di [pop_up_join_team.dart](../frontend/lib/presentation/features/team/pop_up_join_team.dart) untuk menampilkan status `TEAM FOUND`, `ALREADY JOINED`, atau `TEAM NOT FOUND` dari PostgreSQL.

---

## 2. Offline-First Task Sync (`POST /api/tasks/sync`)
- **Status di Backend:** ❌ **Belum Ada**
- **Kondisi Saat Ini:**
  - Frontend ([offline_sync_manager.dart](../frontend/lib/core/services/offline_sync_manager.dart#L80)) memanggil `POST /api/tasks/sync` untuk menyinkronkan antrean perubahan task saat offline kembali online.
  - Pada [task_routes.dart](../backend/lib/routes/task/task_routes.dart), endpoint yang tersedia baru `GET /`, `GET /<idTask>`, `POST /`, `PUT /<idTask>`, `PATCH /<idTask>/complete`, `PUT /<idTask>/toggle`, dan `DELETE /<idTask>`.
- **Yang Perlu Ditambahkan di Backend:**
  - Endpoint `POST /api/tasks/sync` di `TaskRoutes` & `TaskController` untuk menerima batch array task/mutasi offline dan menyimpannya dalam satu transaksi PostgreSQL (`Database.transaction`).

---

## 3. Auth — Reset Password & Logout / Invalidasi Sesi
- **Status di Backend:** ❌ **Belum Ada**
- **Kondisi Saat Ini:**
  - [auth_routes.dart](../backend/lib/routes/auth/auth_routes.dart) saat ini hanya menyediakan `POST /api/auth/register`, `POST /api/auth/login`, dan `GET /api/auth/me`.
- **Yang Perlu Ditambahkan di Backend:**
  - `POST /api/auth/logout` (opsional: blacklist/revoke JWT atau refresh token).
  - `POST /api/auth/forgot-password` dan `POST /api/auth/reset-password` (beserta invalidasi sesi token lama setelah password diubah).

---

## 4. Profile — Upload Foto Profil Nyata (`Avatar`)
- **Status di Backend:** ❌ **Belum Ada**
- **Kondisi Saat Ini:**
  - [profile_routes.dart](../backend/lib/routes/profile/profile_routes.dart) hanya menyediakan `GET`/`PUT` data profil teks dan preferensi alert/fuzzy.
- **Yang Perlu Ditambahkan di Backend:**
  - Endpoint `POST /api/profile/avatar` (atau field upload gambar multipart/base64) untuk menyimpan foto profil pengguna dan mengembalikan `avatar_url`.

---

## 5. Integrasi Penuh Smart Priority (Frontend ↔ Backend)
- **Status di Backend:** ✅ Endpoint dasar tersedia di [smart_priority_routes.dart](../backend/lib/routes/smart_priority/smart_priority_routes.dart), ⚠️ **Belum tersambung dari Frontend**.
- **Kondisi Saat Ini:**
  - `SmartPriorityRepository` di frontend masih menggunakan data statis `_initDefaultData()` dan sinkronisasi bobot lokal dari `CourseRubricRepository`, belum memanggil `GET /api/smart-priority` atau `POST /api/smart-priority/calculate`.

---

## 6. Push Notification Scheduler (Background / FCM)
- **Status di Backend:** ❌ **Belum Ada**
- **Kondisi Saat Ini:**
  - [notification_routes.dart](../backend/lib/routes/notifications/notification_routes.dart) baru mengelola daftar notifikasi in-app (`GET /`, `POST /`, `POST /sync`, `PATCH /read-all`, `PATCH /<id>/read`).
- **Yang Perlu Ditambahkan di Backend:**
  - Penyimpanan device FCM token (`POST /api/profile/fcm-token`) dan scheduler/worker pengiriman push notification menjelang deadline tugas atau jadwal.
