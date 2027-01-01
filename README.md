# Smart Task Manager — IMPAL ToDoList

> **Aplikasi All-in-One Berbasis Sistem Cerdas untuk Mempermudah Penjadwalan dan Organisir Mahasiswa**

Smart Task Manager membantu mahasiswa mengatur tugas perkuliahan dan pribadi, jadwal kelas tanpa bentrok, kerja tim berbasis rubrik mata kuliah, serta penentuan prioritas tugas otomatis menggunakan metode **Fuzzy Mamdani** yang dilengkapi **Explainable AI (XAI)**.

---

## Tim Pengembang (Kelompok 7 - IMPAL)

1. Valen Jhonatan Miceliano Pasaribu (103072400072) — [@LenPakeL](https://github.com/LenPakeL)
2. Habindra Dzaky Alghifari (103072400095) — [@Habhindra](https://github.com/Habhindra)
3. Muhammad Kafi Rijal (103072400016) — [@Kitsusne](https://github.com/Kitsusne)
4. Yoga Perkasa Didik (103072400106) — [@Pvsudbd](https://github.com/Pvsudbd)
5. Gemini Helium (103072400107) - [@Google-gemini] (https://github.com/google-gemini)

---

## Tujuan Project

1. Menyatukan manajemen tugas akademik, tugas pribadi, jadwal kuliah, jadwal eksternal, dan kolaborasi tim dalam satu platform terintegrasi.
2. Membantu mahasiswa menentukan urutan prioritas tugas secara objektif berdasarkan sisa waktu deadline dan bobot nilai melalui mesin inferensi **Fuzzy Mamdani**, lengkap dengan penjelasan kalkulasi (**Score Explainability / XAI**).
3. Mengurangi risiko jadwal bentrok dan keterlambatan pengumpulan melalui deteksi konflik jadwal, pengingat otomatis, serta ringkasan agenda harian (*Daily Morning Briefing*).
4. Menyediakan pengalaman lintas perangkat (Mobile, Desktop, Web) dengan sinkronisasi API terpusat dan penyimpanan lokal cepat.

---

## Fitur-Fitur Utama

- **Autentikasi, Remember Me & Pemulihan Akun OTP**
  Registrasi dan login berbasis JWT (`AuthSessionCache`), opsi *Remember Me* untuk persistensi sesi, serta fitur lupa kata sandi (*Forgot Password* & *Reset Password*) menggunakan verifikasi kode OTP.
- **Dashboard & Manajemen Tugas (+ Custom Tags)**
  Ringkasan agenda hari ini, statistik produktivitas, pengelolaan tugas kuliah dan pribadi beserta deadline, bobot nilai, custom tag berwarna, dan pelacakan status penyelesaian.
- **AI Smart Priority (Fuzzy Mamdani + XAI) & Rubrik Mata Kuliah**
  Perankingan prioritas tugas otomatis dari input sisa waktu deadline dan bobot rubrik mata kuliah menggunakan `FuzzyMamdaniService`. Pengguna dapat membuka rincian **Score Explainability (XAI)** untuk melihat derajat keanggotaan, rule yang aktif, hingga skor akhir, sekaligus mengelola komponen rubrik penilaian mata kuliah.
- **Manajemen Jadwal & Deteksi Bentrok**
  Pengelolaan jadwal kuliah (`CourseSchedule`) dan jadwal personal/eksternal (`PersonalSchedule`) yang dilengkapi deteksi bentrok waktu otomatis (`findConflicts`).
- **Kolaborasi Tim (Groups)**
  Pembuatan dan penggabungan grup dengan *invite code*, manajemen anggota beserta perannya, penugasan task kelompok (`GroupTask`), penjadwalan rapat grup (`MeetingSchedule`), serta pelacakan progres `TeamMilestoneModel`.
- **Pengingat & Notifikasi**
  Penjadwalan pengingat otomatis untuk deadline tugas, jadwal kuliah/eksternal, tugas & meeting tim, serta **Daily Morning Briefing** dengan pengaturan waktu dan suara/getar. Mendukung feed notifikasi tersinkron (`/api/notifications`), tombol **Send Test Notification**, banner popup in-app, notifikasi lokal native (`flutter_local_notifications`), serta Web Notification pada konteks aman (HTTPS / `localhost`).
- **Profil & Preferensi Pengguna**
  Pengelolaan data profil mahasiswa, ringkasan metrik performa, serta sinkronisasi preferensi pengingat dan AI lintas perangkat.

---

## Bahasa & Teknologi yang Digunakan

| Komponen | Teknologi | Keterangan |
| :--- | :--- | :--- |
| **Bahasa Pemrograman** | **Dart** (`>=3.0.0 <4.0.0`) | Dipakai seragam untuk client Flutter maupun backend API. |
| **Frontend** | **Flutter** (`>=3.10.0`) | Aplikasi klien responsif untuk Mobile (Android/iOS), Desktop, dan Web. |
| **Backend REST API** | **Dart Frog** (`dart_frog ^1.2.6`) | REST API modular dengan JWT authentication & middleware CORS/DB. |
| **Database Utama (Server)** | **PostgreSQL** (`package:postgres ^3.6.0`) | Penyimpanan relasional terpusat (*Single Source of Truth*) dengan connection pooling. |
| **Local Storage (Client)** | **Isar DB** (`isar ^3.1.0+1`) & `shared_preferences` | Embedded NoSQL untuk penyimpanan lokal *offline-first* (preferensi user & custom task tags pada native IO, dengan stub kompatibilitas di Flutter Web) serta cache sesi/preferensi ringan. |

---

## Cara Menyalakan Database, Backend & Flutter

### 1. Menyalakan Database PostgreSQL

1. Pastikan layanan **PostgreSQL** sudah aktif di komputer/server (port default `5432`, misalnya melalui Laragon atau service PostgreSQL Windows).
2. Buat database PostgreSQL sesuai nama yang akan dipakai pada `.env` backend (misalnya `db_manajemen_tugas`).
3. Pastikan tabel dasar sudah tersedia, lalu jalankan skrip migrasi SQL pada folder `backend/database/` secara berurutan mulai dari `001_recommended_indexes.sql` hingga `007_full_fe_be_parity.sql`.

### 2. Menyalakan Backend (Dart Frog)

Masuk ke direktori `backend`, siapkan environment, lalu jalankan server:

```powershell
cd backend
copy .env.example .env
```

Edit file `.env` dan isi nilai konfigurasi PostgreSQL serta JWT:

```env
DB_HOST=*********
DB_PORT=5432
DB_USER=postgres
DB_PASSWORD=your_postgres_password
DB_NAME= tanyakan tim kami
DB_SSL=false
DB_POOL_MAX=10

PORT=3000

JWT_SECRET=your_jwt_secret_here
```

Instal dependensi dan jalankan backend:

```powershell
dart pub get
dart run bin/server.dart
```

Jika berhasil, server berjalan di `http://localhost:3000`. Verifikasi koneksi database dengan membuka `http://localhost:3000/test-db`.

### 3. Menyalakan Frontend (Flutter)

Buka terminal baru, masuk ke direktori `frontend`, lalu instal dependensi:

```powershell
cd frontend
flutter pub get
```

*(Opsional)* Jika ada perubahan pada skema koleksi Isar (`frontend/lib/data/local/collections/`), generate ulang kode Isar terlebih dahulu:

```powershell
dart run build_runner build --delete-conflicting-outputs
```

Jalankan aplikasi Flutter sesuai target perangkat:

- **Menjalankan di Browser (Chrome):**
  ```powershell
  flutter run -d chrome --web-port=8080
  ```
- **Menjalankan Build Release Web (lebih cepat untuk akses LAN / HP):**
  ```powershell
  flutter build web --no-pub
  cd build\web
  python -m http.server 8080 --bind 0.0.0.0
  ```
- **Menjalankan di Emulator / Perangkat Android (memerlukan Android SDK):**
  ```powershell
  flutter run
  ```

> **Catatan:** Pada platform Web, API client mengarah ke host aktif di port `3000`, sedangkan pada Android Emulator secara default mengarah ke `http://10.0.2.2:3000`.

---

## Class Diagram

```mermaid
classDiagram
    direction TB

    class User {
        -String idUser
        -String name
        -String email
        -String? passwordHash
        +findByEmail(String email) User?
        +findById(String id) User?
        +create(idUser, name, email, passwordHash) Void
    }

    class ProfileModel {
        +String idUser
        +String name
        +String email
        +int tasksDoneCount
        +int tasksPendingCount
        +int schedulesCount
        +int coursesCount
        +int groupsCount
        +getProfile(String idUser) ProfileModel?
        +updateProfile(String idUser, name, email) Bool
        +changePassword(String idUser, current, next) Map
    }

    class Course {
        -String courseCode
        -String courseName
        -int credits
        -String lecturer
        +getCourseInfo() String
    }

    class Agenda {
        <<abstract>>
        +String agendaId
        +String title
        +DateTime startTime
        +DateTime endTime
        +String agendaType
        +String location
        +getDurationMinutes() int
        +checkConflict(Agenda other) bool
    }

    class CourseSchedule {
        +String courseCode
        +String day
        +String room
        +getScheduleDetails() String
        +isToday(String dayName) bool
        +findByUser(String idUser) List~CourseSchedule~
    }

    class PersonalSchedule {
        +DateTime date
        +String category
        +String? notes
        +getAgendaDetails() String
        +findByUser(String idUser) List~PersonalSchedule~
    }

    class Task {
        -String taskId
        -String userId
        -String courseCode
        -String taskTitle
        -String description
        -DateTime deadline
        -double gradeWeight
        -double priorityScore
        -String priority
        -bool isFuzzyAuto
        -bool isCompleted
        +calculateRemainingTime() int
        +setCompletionStatus(bool status) void
        +updateFuzzyPriority(double score, String level) void
    }

    class TagModel {
        +String idTag
        +String idUser
        +String label
        +int backgroundColor
        +int textColor
        +bool isDefault
    }

    class ToDoItem {
        -String itemId
        -String userId
        -String activityTitle
        -String notes
        -DateTime date
        -bool isDone
        +toggleStatus() void
        +updateActivity(String title, String notes) void
    }

    class Group {
        -String groupId
        -String leaderId
        -String groupName
        -String description
        -String inviteCode
        -int groupSize
        +createGroupTask(GroupTask task) void
        +createMeetingSchedule(MeetingSchedule meeting) void
        +getMemberList() List~GroupMember~
    }

    class GroupMember {
        -String memberId
        -String groupId
        -String userId
        -String role
        -DateTime joinedAt
        +getRole() String
    }

    class MeetingSchedule {
        -String meetingId
        -String groupId
        -String title
        -String? description
        -DateTime startTime
        -String platformLocation
        +getMeetingDetails() String
    }

    class GroupTask {
        -String groupTaskId
        -String groupId
        -String? assignedToId
        -String taskTitle
        -String description
        -DateTime deadline
        -double gradeWeight
        -String priority
        -bool isFuzzyAuto
        -bool isCompleted
        +assignPIC(User user) void
        +addSubTask(GroupSubTask subTask) void
        +setCompletionStatus(bool status) void
        +calculateRemainingTime() int
        +getTotalSubTaskWeight() double
    }

    class GroupSubTask {
        -String subTaskId
        -String groupTaskId
        -String assignedToId
        -String subTaskTitle
        -String description
        -DateTime deadline
        -double gradeWeight
        -bool isCompleted
        +setCompletionStatus(bool status) void
        +calculateRemainingTime() int
    }

    class TeamMilestoneModel {
        +String id
        +String teamCode
        +String title
        +String description
        +DateTime deadline
        +List~String~ taskIds
        +calculateProgressPercent(List tasks) int
        +completedCount(List tasks) int
    }

    class CourseRubricModel {
        +String id
        +String courseCode
        +String courseName
        +int credits
        +List~RubricComponentModel~ components
        +totalAssignedPercent() int
        +isComplete() bool
    }

    class RubricComponentModel {
        +String id
        +String name
        +int weightPercent
        +String? assignedTeamId
        +String? assignedTeamName
    }

    class FuzzyMamdaniService {
        +evaluate(DateTime deadline, double gradeWeight) FuzzyEvaluationResult
    }

    class SmartPriorityModel {
        +String id
        +int rank
        +String title
        +double score
        +SmartPriorityLevel level
        +FuzzifiedParameter deadlineParam
        +FuzzifiedParameter courseWeightParam
        +String reasonExplanation
    }

    class NotificationModel {
        +String id
        +NotificationCategory category
        +String title
        +String description
        +String timestamp
        +bool isRead
    }

    class ReminderNotificationService {
        +init() Future~void~
        +evaluateNow() Future~void~
        +sendTestNotification() Future~TestNotificationResult~
    }

    class IsarService {
        +init() Future~void~
        +getUserPreferencesMap(String idUser) Future~Map?~
        +saveUserPreferencesMap(String idUser, Map preferences) Future~void~
        +getCustomTagMaps(String idUser) Future~List~
        +saveCustomTagMap(Map tagMap, String idUser) Future~void~
    }

    Agenda <|-- CourseSchedule : extends
    Agenda <|-- PersonalSchedule : extends

    User "1" --> "1" ProfileModel : profile view
    User "1" --> "*" Agenda : owns
    User "1" --> "*" Task : manages
    User "1" --> "*" TagModel : creates
    User "1" --> "*" ToDoItem : creates
    User "1" --> "*" Group : leads
    User "1" --> "*" GroupMember : joins
    Course "1" <-- "*" CourseSchedule : related to
    Course "1" <-- "*" Task : has
    Group "1" *-- "*" GroupMember : has members
    Group "1" *-- "*" MeetingSchedule : schedules
    Group "1" *-- "*" GroupTask : has tasks
    Group "1" *-- "*" TeamMilestoneModel : defines milestones
    GroupTask "1" *-- "*" GroupSubTask : broken into
    CourseRubricModel "1" *-- "*" RubricComponentModel : contains
    FuzzyMamdaniService ..> SmartPriorityModel : computes score
    CourseRubricModel ..> SmartPriorityModel : updates weight
    ReminderNotificationService ..> NotificationModel : emits
    IsarService ..> TagModel : caches locally
```
