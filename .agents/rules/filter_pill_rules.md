# Filter Pill & Tag Strip Rules
<!-- Lokasi Resmi: .agents/rules/filter_pill_rules.md -->

## 1. Tujuan & Lingkup
Aturan ini menjadi **single source of truth** untuk gaya visual seluruh **Filter Pill** (kategori, prioritas, status, dan tag) di seluruh aplikasi Flutter IMPAL (Mobile & Desktop, termasuk `HomeCategoriesSection`, `TagFilterStrip`, dan sidebar kanan `Team List`), mengacu pada gaya kanonik **Home Page Mobile**.

---

## 2. Spesifikasi Token Desain Filter Pill

### A. Pill Kategori / Prioritas (`All`, `High`, `Medium`, `Low`, dll.)
- **Bentuk:** `BorderRadius.circular(999)` (full pill).
- **Padding:** `EdgeInsets.symmetric(horizontal: 11, vertical: 6)`.
- **State Aktif (`isSelected == true`):**
  - Background: `activeColor.withValues(alpha: 0.16)` (translucent tinted fill, **bukan** solid block pekat).
  - Border: `Border.all(color: activeColor, width: 1)`.
  - Warna Teks: `activeTextColor` (contoh: `AppColors.primaryAccent` untuk `All`/`High`, `#FBBF24` untuk `Medium`, `#6EE7B7` untuk `Low`).
  - Tipografi: `Inter`, `FontWeight.w600`, `12 dp` (atau `context.rFont(12, min: 11, max: 13)`).
- **State Non-Aktif (`isSelected == false`):**
  - Background: `AppColors.bgCard` (`#323846`).
  - Border: `Border.all(color: AppColors.borderSubtle, width: 1)`.
  - Warna Teks: `AppColors.textMuted`.
  - Tipografi: `Inter`, `FontWeight.w600`, `12 dp`.
- **Opsional Count Badge:** Pill kecil di dalam sisi kanan dengan `BorderRadius.circular(999)`, `padding: horizontal 6, vertical 1.5`, `FontFeature.tabularFigures()`.

### B. Pill Tag Kustom (dengan Dot Warna)
- **Bentuk:** `BorderRadius.circular(999)`.
- **Padding:** `EdgeInsets.symmetric(horizontal: 10, vertical: 6)`.
- **Leading Indicator:** Lingkaran warna tag `7×7 dp` + jarak `6 dp` sebelum label.
- **State Aktif:** Background `tagColor.withValues(alpha: 0.24)`, border `tagColor` (`width: 1.5`), teks `Colors.white` `FontWeight.w700`, `11 dp`.
- **State Non-Aktif:** Background `AppColors.bgCard`, border `AppColors.borderSubtle` (`width: 1`), teks `AppColors.textBody` `FontWeight.w500`, `11 dp`.

---

## 3. Tata Letak & Perilaku Scroll
- Susun dalam satu baris horizontal yang bisa di-scroll (`SingleChildScrollView(scrollDirection: Axis.horizontal, physics: BouncingScrollPhysics())`) dengan jarak antar pill **`8 dp`**, agar tidak menumpuk vertikal secara berantakan di area sempit seperti sidebar kanan.
- Bungkus dengan `Material(color: Colors.transparent, child: InkWell(borderRadius: BorderRadius.circular(999), ...))` agar ripple effect rapi mengikuti bentuk pill.

---

## 4. Anti-Patterns
- **DILARANG** memakai background solid pekat (`color: activeColor` opacity 100%) pada filter pill aktif sehingga kontrasnya terlalu keras dibanding Home Page Mobile.
- **DILARANG** membuat pill terlampau pipih (`vertical < 6`) atau radius kotak pada filter pill.
