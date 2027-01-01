# Interactive Control Size Invariance Rules (Button, Pill, & Toggle)
<!-- Lokasi Resmi: .agents/rules/interactive_control_size_rules.md -->

## 1. Tujuan & Lingkup Penggunaan
Aturan ini berlaku untuk seluruh **button, pill, chip, badge interaktif, dan kontrol toggle** di aplikasi Flutter **Impal-02-07** yang memiliki perubahan state (misal: `Mamdani On` ↔ `Mamdani Off`, `Active` ↔ `Inactive`, `Loading` ↔ `Idle`, `Follow` ↔ `Following`).

---

## 2. Hukum Ukuran Tetap (*Zero Layout Shift Law*)
1. **Ukuran Tidak Boleh Berubah Saat State Berubah:** Lebar (`width`) dan tinggi (`height`) sebuah button, pill, atau komponen interaktif **wajib tetap identik** di seluruh state-nya (contoh: ukuran tombol saat `Mamdani On` dan `Mamdani Off` harus persis sama).
2. **Dilarang Mengandalkan Panjang Teks Dinamis Tanpa Pengunci Ukuran:**
   - Apabila teks label berbeda panjang antar-state (misal `'Mamdani On'` vs `'Mamdani Off'`, `'Save'` vs `'Saving...'`), wajib menggunakan salah satu teknik berikut:
     - **`Stack` dengan label terpanjang tersembunyi** (`Opacity(opacity: 0, child: ExcludeSemantics(child: Text(longestLabel)))` + label aktif di atasnya), sehingga dimensi selalu mengikuti state terlebar secara otomatis di semua skala font/DPI.
     - **Penguncian Anchor Teks (`Zero Text Shift`):** Apabila tombol/pill memiliki ikon/dot di sisi kiri atau prefix kata yang sama (misal `Mamdani On` ↔ `Mamdani Off`), `Stack` **wajib** memakai `alignment: AlignmentDirectional.centerStart` (bukan `Alignment.center`) agar posisi awal teks tidak bergeser ke kanan/kiri saat panjang kata berubah.
     - **Atau `SizedBox` / `ConstrainedBox(minWidth: ...)`** dengan lebar tetap yang cukup menampung state terpanjang.
3. **Konsistensi Padding, Border & Font Weight:** Perubahan state tidak boleh mengubah `padding`, `borderWidth`, atau `fontSize` yang memicu pergeseran layout elemen di sebelahnya.

---

## 3. Anti-Patterns Khusus
- **DILARANG** merender teks state secara langsung tanpa penahan lebar sehingga tombol melebar/menyempit (*layout jitter*) ketika diklik.
- **DILARANG** menghilangkan teks label saat loading/state transition jika menyebabkan ukuran tombol menyusut.
