# Ayo Sekolah v2.3.1 (Rilis Final UAS • Provinsi Lampung)

**Ayo Sekolah** adalah aplikasi mobile berbasis **Flutter** & **Firebase** untuk membantu orang tua, calon siswa, dan operator sekolah di **15 Kabupaten/Kota Provinsi Lampung** dalam mencari **sekolah terdekat** berbasis GPS, **titik rumah tersimpan**, & peta interaktif bebas API Key (**Peta Jalan OSM / Peta Bersih Esri / Satelit Esri**), menjelajahi **79 foto asli gedung & galeri fasilitas terverifikasi Cloudinary (24/24 sekolah, 0 foto stok)**, membaca & menulis **ulasan serta rating sekolah bergaya Google Maps (+ moderasi Admin)**, mengumpulkan **XP & 4 tingkat lencana avatar**, membuka pratinjau cepat **Long-Press Peek & Pop Blur ala WhatsApp iPhone**, **zoom foto profil layar penuh**, **membandingkan 2 sekolah & cek skor kecocokan** 4 jalur PPDB terkalibrasi, mengelola **profil multi-peran** (*Data Akademik Siswa*, *Multi-Anak Orang Tua*, *Ringkasan Operasional Admin*) dengan ***auto-fill* lintas tab**, berlatih lewat **Simulasi Daftar mandiri**, serta dipandu **tutorial interaktif lintas 4 tab (6 langkah)** khusus akun baru & **sapaan selamat datang adaptif** — kini hadir dalam balutan **Design System 90/10 editorial (anti-template AI), kartu `16:10` ala Airbnb/Traveloka, *parallax* detail, dan animasi cairan (*Fluid Motion*)**.

| Metadata Proyek | Keterangan |
| :--- | :--- |
| **Versi Rilis** | `2.3.1+7` — `Versi 2.3.1 (Rilis Final UAS • Provinsi Lampung)` |
| **Package / Application ID** | `com.ayosekolah.ayo_sekolah` |
| **Minimum Android SDK** | Android 7.0 (`minSdk = 24`) |
| **Cakupan Wilayah** | 15 Kabupaten/Kota Provinsi Lampung (**24 sekolah negeri terverifikasi Dapodik/OSM** + CRUD Admin) |
| **Dokumentasi Foto Asli** | **79 foto asli terverifikasi visual** (`24/24` sekolah = **100%**, min. 3 foto/sekolah, **0 URL Unsplash**) |
| **Firebase Project** | `ayo-sekolah-908f4` (Auth + Cloud Firestore: `users`, `schools`, `ppdb_registrations`, `school_reviews`) |
| **Media Storage** | Cloudinary (`cloud_name: x4dvinpt`, unsigned preset `ayo_sekolah_upload` — folder `schools`, `facilities`, & `avatars`) |
| **Website & Web Admin** | Folder [`docs/`](./docs) siap **GitHub Pages**: [`https://fahrudinnn26.github.io/ayo-sekolah/`](https://fahrudinnn26.github.io/ayo-sekolah/) (Landing Page + Peta Live + Unduh APK + [`admin.html`](./docs/admin.html)) |
| **Pengembang** | **Muhammad Fahrudin** (NPM `2413025036` • PTI Angkatan 2024, FKIP Universitas Lampung) · [`github.com/fahrudinnn26`](https://github.com/fahrudinnn26) |
| **Checkpoint Git** | [`v1.0-uts`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v1.0-uts) · [`v2.0-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.0-uas) · [`v2.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.1-uas) · [`v2.2-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.2-uas) · [`v2.2.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.2.1-uas) · [`v2.3-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.3-uas) · [`v2.3.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.3.1-uas) |

> **Catatan Transparansi Simulasi Daftar:** Fitur **Simulasi Daftar** (*PPDB Sandbox*) bersifat **edukatif & latihan mandiri** untuk mengecek kesiapan berkas, bukan portal pendaftaran resmi pemerintah. Tautan portal resmi PPDB tetap tersedia pada setiap sekolah dan kartu draf.

---

## Polesan Terakhir v2.3.1 (Batch 11 — Design Craft & Fluid Motion)

- **Design System 90/10, Tipografi Presisi, Bottom Nav Ramping, & Ikon Minimalis (`284ea38`):**
  - Palet **90% kanvas netral bersih + 10% aksen Emerald disiplin**: Light `#F7F8FA` / `#FFFFFF` / border *hairline* `#E6E8EC` (`elevation: 0`, bayangan super lembut `<= 0.04` opacity) dan Dark `#0A0E17` / `#131A26` / elevated `#1B2434` / border `#232E42` / primary `#10B981`.
  - Tipografi **Plus Jakarta Sans** dengan *tight letter spacing* (`-0.4` s.d. `-0.6`) pada judul besar + `AppTheme.tabularFigures` (`FontFeature.tabularFigures()`) untuk angka jarak, rating, kuota, dan skor persentase.
  - Transisi halaman horizontal mulus (`CupertinoPageTransitionsBuilder` lintas Android & iOS via `ThemeData.pageTransitionsTheme` & `AppPageRoute`).
  - Bottom navigation bar ramping (`height: 62`, tanpa kapsul tebal M3, batas atas `1px` hairline, ikon *Filled* vs *Outlined*, label `11px` `w600`, serta animasi skala halus pada ikon terpilih).
  - `PremiumIconBadge` dirombak menjadi **squircle soft-tinted minimalis** (`11–14%` opacity tanpa gradien mencolok & tanpa drop shadow berat).
- **De-Clutter Beranda, Kartu Editorial Airbnb/Traveloka, & Parallax Detail (`9b30cc1`):**
  - Header `HomeScreen` menyatu bersih dengan kanvas (`scaffoldBackgroundColor`), indikator wilayah interaktif yang bisa diketuk, `AppLogoWidget` rapi di kanan, *search bar* `14px` berborder `1px`, filter horizontal lega, dan **Sliding Segmented Pill** **Daftar | Peta** (`AnimatedAlign` + `Curves.easeOutCubic`, `240 ms`, bebas *pending timer*).
  - `SchoolCard` & `ZonasiBadge` (`frosted: true`): foto besar **`16:10`** sudut `18px`, maksimal **1 pil kaca transparan (*frosted pill*)** status jarak di pojok kiri atas + **Bookmark** bulat transparan di kanan atas, dan **3 baris editorial lega** (nama + rating bersih `★ 4.8 (N)`, 1 baris metadata dipisah titik tengah, serta jarak & total kuota *tabular* + tombol **Bandingkan** ringkas + panah halus).
  - `SchoolDetailScreen` dilengkapi `SliverAppBar(stretch: true)` + `FlexibleSpaceBar(collapseMode: CollapseMode.parallax, stretchModes: [StretchMode.zoomBackground])` dan tombol lingkaran *frosted glass*.
  - Perapian *double borders*, *canvas-merged AppBar*, `1px` *hairline dividers*, dan ruang napas `16–20px` pada `CompareAdvisorScreen`, `TrackingSandboxScreen`, `ProfileScreen`, & `SettingsScreen`.
- **Animasi Cair (*Fluid Motion*) & Verifikasi Regresi Total (Commit #3):**
  - Penambahan `FluidAnimatedNumber` (`TweenAnimationBuilder<double>`, `550 ms`, `Curves.easeOutCubic`, *tabular figures*), `FluidProgressBar` (*solid* & *gradient* kapsul halus, `550 ms`), `kFluidScrollPhysics` (`BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics())`), dan penghalusan `TactileScaleTap` (`scale: 0.975`, tekan `100 ms` & lepas `180 ms` dengan `Curves.easeOutBack`) — seluruhnya **bebas `Timer` / 0 *pending timers***.
  - Terpasang pada `CompareAdvisorScreen` (banner skor + 4 jalur), `SchoolDetailScreen` tab Kuota, `SchoolReviewsTab` (rata-rata & distribusi `5★–1★`), dan kartu Level XP `ProfileScreen`.
  - Penambahan suite `test/batch_11_final_polish_test.dart` — total **18 suite / 165 test cases** lulus **100%** + `flutter analyze` **0 issue**.

---

## Upgrade Final v2.3.0 (Batch 10A, 10B, & 10C)

- **79 Foto Asli Gedung & Galeri Fasilitas 24/24 Sekolah di Cloudinary (Media v2.2.1 + Batch 10A):**
  - Melengkapi dokumentasi visual asli **100% sekolah (`24/24`)** di 15 Kabupaten/Kota Provinsi Lampung (sumber Sekolah Kita Kemendikdasmen, kanal resmi sekolah, & media lokal terpercaya) dengan validasi visual & SHA-256 non-duplikat.
  - Penambahan **+24 foto fasilitas asli** ke `ayo_sekolah/facilities` (total **79 foto asli terverifikasi**, **0 foto stok/AI/Unsplash**), sehingga seluruh **24/24 sekolah** memiliki **3–5 foto** pada `galeriFasilitas`.
- **Ulasan & Rating Sekolah Gaya Google Maps + Moderasi Admin (Batch 10B):**
  - Koleksi Firestore `school_reviews` dengan ID dokumen deterministik `'${idSchool}_$userId'` (maks. 1 ulasan/akun/sekolah, dapat diedit tanpa spam), *sorting* sisi Dart bebas *composite index*, dan validasi ketat pada `firestore.rules` (rating `1–5`, komentar `3–500` karakter, hapus khusus pemilik atau Admin).
  - *Pill rating* mini (`★ X.X (N)`) bebas overflow `360dp` pada `SchoolCard`, ringkasan rating interaktif pada header, dan **4 tab detail sekolah** (`Ringkasan`, `Kuota`, `Fasilitas`, `Ulasan`) dengan distribusi batang `5★–1★`, form pemilih bintang + `HapticFeedback`, waktu relatif, proteksi Tamu & offline, edit/hapus pemilik, serta tombol moderasi **Hapus Ulasan** bagi Admin.
- **Sistem Level & Lencana Avatar 4 Tingkat Berbasis XP Nyata (Batch 10B):**
  - `UserLevelHelper` menghitung XP otomatis dari aktivitas nyata: profil akademik/anak (`+30`), lokasi rumah (`+20`), ulasan (`+30`/ulasan), draf simulasi (`+25`/draf, maks. 4 = `+100`), dan bookmark (`+10`/sekolah, maks. 5 = `+50`).
  - 4 tingkat progresif (**Lv. 1 Penjelajah Baru**, **Lv. 2 Pencari Cermat**, **Lv. 3 Pejuang PPDB**, **Lv. 4 Kontributor Teladan**), status **Pengunjung Tamu** (`Lv. 0`), serta lencana khusus Admin **Operator Terverifikasi** (`Lv. 5` + perisai mini).
  - Widget `UserLevelBadge` adaptif Light/Dark, cincin gradasi tipis pada `UserAvatarWidget`, serta kartu **"Lencana & Level Saya"** + *bottom sheet* **"Cara Naik Level"** di `ProfileScreen`.
- **Long-Press Peek & Pop Blur ala WhatsApp iPhone (Batch 10C):**
  - Widget `SchoolPeekOverlay` (`showSchoolPeekOverlay`) dipicu via `onLongPress` pada `SchoolCard` di `HomeScreen` disertai `HapticFeedback.mediumImpact()`.
  - Transisi `showGeneralDialog` (`~240 ms`) dengan latar `BackdropFilter(ImageFilter.blur(sigmaX: 12, sigmaY: 12))`, kartu pratinjau elastis (`Curves.easeOutBack`) berisi foto gedung, nama, badge jenjang/akreditasi/kabupaten, jarak & `ZonasiBadge`, rating bintang, total kuota, serta 1 baris alamat ringkas.
  - Menu aksi mengambang modern berisi **5 aksi cepat**: **Lihat Detail Sekolah**, **Bandingkan Sekolah**, **Simpan / Hapus Favorit** *(cek Tamu)*, **Rute Google Maps** *(cek offline)*, dan **Simulasi Daftar**.
- **Zoom Foto Profil Layar Penuh (Batch 10C):**
  - Layar `ProfilePhotoViewerScreen` berlatar hitam elegan (`#090D16`), transisi **`Hero`**, **`InteractiveViewer`** (*pinch zoom* `1.0x–4.0x` + *double-tap* zoom cepat `2.6x`), fallback avatar inisial besar berbingkai level saat `photoUrl` kosong, `AppBar` transparan (nama + `UserLevelBadge`), serta tombol **"Ubah Foto"** khusus akun terdaftar.
  - Interaksi sentuh terpisah rapi pada `UserAvatarWidget` & `ProfileScreen`: ketuk area utama foto membuka pratinjau zoom layar penuh, sedangkan ketuk ikon kamera kecil di pojok kanan bawah langsung membuka modal ganti foto Cloudinary.
- **Tutorial Interaktif Lintas 4 Tab (6 Langkah) & Sapaan Selamat Datang Adaptif (Batch 10C):**
  - `AuthProvider` membedakan alasan sesi masuk lewat `enum AuthEntryReason { appLaunch, freshRegister, returningLogin }`.
  - `InteractiveTutorialOverlay` & `MainNavigationScreen` ditingkatkan menjadi **6 langkah lintas 4 tab** yang otomatis memindahkan tab saat menekan **Lanjut / Kembali** (**Beranda** `1–3` → **Bandingkan** `4` → **Simulasi** `5` → **Profil** `6`, lalu kembali ke **Beranda** & menandai `markTutorialSeenForUser`).
  - `WelcomeGreetingBanner` (*floating pill card* berbasis `AnimationController` terbatas **tanpa `Timer`**, bisa digeser/ketuk tutup, bebas *pending timer* di test):
    - **Akun Baru (`freshRegister`):** otomatis memutar Tutorial Lintas 4 Tab (6 langkah) 1×.
    - **Akun Lama Login Ulang (`returningLogin`):** tanpa auto-tutorial; menampilkan *"Halo, selamat datang kembali, [Nama]!"* + tombol mungil **"Panduan"**.
    - **Buka Aplikasi (`appLaunch`):** sapaan ramah sesuai jam lokal (*Selamat pagi / siang / sore / malam, [Nama]!* — Tamu: *Selamat datang di Ayo Sekolah!*).
  - Tombol **"Ulangi Tutorial Aplikasi"** di `ProfileScreen` & `SettingsScreen` selalu memutar ulang 6 langkah penuh dari langkah 1.

---

## Ringkasan Fitur Utama Lainnya (v2.0 – v2.2.1)

- **Kalibrasi Realistis Skor Jalur & Profil Multi-Peran (v2.2.1 — Batch 9D):**
  - Rumus peluang **Afirmasi (~15%)** (`≤800 m` 78%–85%, `>3 km` 45%–55% `±3%` maks. 58%) & **Mutasi (~5%)** (`≤800 m` 72%–80%, `>3 km` 40%–49% `±3%` maks. 52%, selalu lebih konservatif dari Afirmasi).
  - Diferensiasi profil: **Calon Siswa** (*Data Akademik Saya* + *Titik Lokasi Rumah*), **Orang Tua** (*Daftar Anak* multi-anak + *Titik Lokasi Rumah Keluarga*), dan **Admin** (*Ringkasan Operasional* + *Panel Admin*).
  - Sinkronisasi **`Rumah Tersimpan • ...`** ke `SchoolProvider` serta ***auto-fill* lintas tab** & chip pemilih anak (`+ Kelola`) di `CompareAdvisorScreen` & `TrackingSandboxScreen`.
- **Beranda & Peta Bebas API Key (Daftar | Peta):** Deteksi GPS otomatis (`geolocator`) + fallback manual 15 Kab/Kota Lampung & 7 Kecamatan Bandar Lampung; 3 layer peta gratis (**Peta Jalan OSM**, **Peta Bersih Esri**, **Satelit Esri**) dengan lingkaran radius **800 m** & **1.500 m**, tombol **Layers**, *Pull-to-Refresh*, dan *Shimmer Skeleton*.
- **Tema Deep Emerald & Slate (Light & Dark Mode):** Palet `#065F46`/`#F8FAFC` (Light) & `#10B981`/`#0B1120` (Dark) dengan tipografi **Plus Jakarta Sans** (`google_fonts`), `AppLogoWidget`, `SplashScreen` animasi, `OnboardingScreen` 3 slide, `PremiumIconBadge`, dan halaman `DeveloperAboutScreen`.
- **Animasi Fluid & Taktil:** `TactileScaleTap` (`1.0 → 0.97`, `110 ms`), `StaggeredFadeSlide` (maks. 6 item, tanpa `Timer`), dan `FluidIndexedStack` (`200 ms` fade-scale stateful).
- **Simulasi Daftar (CRUD Terisolasi per Akun):** Validasi **NISN 10 digit**, *stepper* 4 tahap interaktif, *checklist* berkas dinamis (`X/4 siap`), dan kotak **Catatan Operator**.
- **Dashboard Admin / Operator Sekolah:** Proteksi `isAdmin` dengan 2 tab (**Kelola Sekolah** termasuk *Map Picker*, upload Cloudinary, & **Sinkronkan 24 Sekolah Lampung** *force overwrite*, serta **Validasi Draf PPDB**).
- **Deteksi Offline Global & Mode Aman WhatsApp:** `OfflineBanner` real-time, `showOfflineWarning`, serta dialog WhatsApp aman (`https://wa.me/?text=...` + *Salin Pesan*).

---

## Evolusi Rilis: v1.0 → v2.0 → v2.1 → v2.2.1 → v2.3.0

| Aspek | v1.0 (`v1.0-uts`) | v2.0 (`v2.0-uas`) | v2.1 (`v2.1-uas`) | v2.2 / v2.2.1 (`v2.2.1-uas`) | v2.3.0 — Final UAS (`v2.3-uas`) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Versi** | `1.0.0+1` | `2.0.0+2` | `2.1.0+3` | `2.2.0+4` → `2.2.1+5` | **`2.3.0+6` → `2.3.1+7`** |
| **Data & Media** | 10 sampel BDL | 24 sekolah 15 Kab/Kota | 24 sekolah 15 Kab/Kota | Audit Dapodik/OSM + 0 stok + 55 foto asli | **79 foto asli terverifikasi (24/24 sekolah, min. 3 foto/sekolah)** |
| **Komunitas & Profil** | Tanpa login | Multi-Role Firebase Auth | + Ubah Nama & Reset Sandi | Avatar Cloudinary, Multi-Anak, Titik Rumah, Auto-Fill | **+ Ulasan & Rating (4 tab + moderasi Admin), XP & Lencana 4 Level, Zoom Avatar** |
| **Interaksi & Panduan** | Standar MVP | Redesign kartu ringkas | Logo, Splash, Onboarding, Hero, Shimmer | Spotlight Tour 4 langkah, `?`, Animasi Fluid | **+ Peek & Pop Blur, Tur 6 Langkah, Design 90/10 Editorial `16:10`, Parallax, Fluid Motion** |
| **Pengujian** | 1 suite | 8 suite (64 tes) | 10 suite (80 tes) | 15 suite (125 tes) | **18 suite (165 tes) lulus 100% + `flutter analyze` 0 issue** |

---

## Website Pendamping & Portal Web Admin (`docs/` — GitHub Pages)

Folder [`docs/`](./docs) berisi website statis pendamping berbasis **HTML5, CSS3 (Design System 90/10 Light/Dark Mode), & ES Module JavaScript** yang siap dipublikasikan langsung melalui **GitHub Pages** (*Settings → Pages → Branch `main` / `/docs`*) pada alamat **[`https://fahrudinnn26.github.io/ayo-sekolah/`](https://fahrudinnn26.github.io/ayo-sekolah/)** *(mendukung deteksi otomatis jika slug repo diubah ke `ayo_sekolah`)* tanpa mengubah kode Flutter di `lib/` maupun `test/`.

- **Halaman Publik ([`docs/index.html`](./docs/index.html) & [`docs/js/landing.js`](./docs/js/landing.js)):**
  - Navbar sticky minimalis (logo resmi, navigasi bagian, toggle Light/Dark Mode tersimpan di `localStorage`, dan tautan **Portal Admin**).
  - Hero editorial dengan **QR Code siap pindai** (`qrcodejs`) ke rilis terbaru `v2.3.1-uas` serta statistik langsung dari Cloud Firestore (`24` sekolah, `15` Kab/Kota, `79` foto asli, total ulasan).
  - Sorotan 4 fitur utama serta **Jelajah & Peta Interaktif Leaflet.js** (3 layer gratis tanpa API Key: *OpenStreetMap*, *Esri World Street Map*, & *Esri Satelit*) tersinkron real-time dengan Firestore (`schools` & `school_reviews`) beserta fallback otomatis ke [`docs/data/schools-fallback.json`](./docs/data/schools-fallback.json).
  - Filter 15 Kabupaten/Kota, jenjang (`SD/SMP/SMA/SMK`), pencarian nama/kecamatan/NPSN, *sliding toggle* `Peta | Daftar` di mobile, dan modal detail sekolah (galeri foto Cloudinary, kuota 4 jalur, distribusi ulasan `5★–1★`, serta tombol **Rute Google Maps**).
  - **Pusat Unduh Android & Riwayat Versi (`v2.3.1` s.d. `v1.0.0`):** Kartu sorotan `v2.3.1` (`v2.3.1-uas`, panduan pasang 3 langkah, salin SHA-256) + accordion changelog lengkap terintegrasi **GitHub Releases API** secara dinamis & **anti-404** (otomatis memakai `browser_download_url` jika aset `.apk` tersedia, atau mengarahkan aman ke halaman tag rilis GitHub jika APK belum diunggah).
  - Kartu profil pengembang (**Muhammad Fahrudin / M. Fahrudin**, NPM `2413025036`, PTI 2024 FKIP Universitas Lampung, Kotabumi — Lampung Utara).
- **Portal Web Admin Khusus Operator ([`docs/admin.html`](./docs/admin.html) & [`docs/js/admin.js`](./docs/js/admin.js)):**
  - Terhubung langsung ke **Firebase Web SDK v13.4.0** (project `ayo-sekolah-908f4`) dengan **proteksi akses ketat `role == 'admin'`** pada koleksi `users/{uid}` — akun non-admin (`siswa`, `orang_tua`, atau anonim) otomatis dikeluarkan (`signOut`) disertai pemberitahuan ramah.
  - Baris ringkasan KPI (*Total Sekolah*, *Foto Terverifikasi*, *Draf Simulasi Masuk*, & *Ulasan & Rating*).
  - **Tab Kelola Sekolah (`schools`):** CRUD penuh, filter 15 Kab/Kota & jenjang, **Peta Picker Leaflet** (klik/seret pin pada mode OSM/Bersih/Satelit), dan **upload foto Cloudinary langsung** (`x4dvinpt` / `ayo_sekolah_upload` ke `ayo_sekolah/schools` & `ayo_sekolah/facilities`).
  - **Tab Validasi Draf PPDB (`ppdb_registrations`):** Filter tahap `1–4`, pencarian, dan modal verifikasi untuk mengubah `statusSeleksi`, `catatanOperator` (`deleteField()` saat dikosongkan), serta `validatedBy` secara real-time.
  - **Tab Moderasi Ulasan (`school_reviews`):** Filter per sekolah & rating bintang serta hapus ulasan dengan dialog konfirmasi.

---

## Arsitektur Berlapis & Struktur Proyek

Aplikasi menerapkan arsitektur berlapis (*Layered Architecture*) dengan `provider` untuk memisahkan UI, state/logika bisnis, layanan data, dan konstanta/utilitas.

```text
ayo_sekolah/
├── firestore.rules                       # Aturan keamanan Cloud Firestore produksi (RBAC + validasi profil & school_reviews)
├── pubspec.yaml                          # Metadata proyek & dependensi (v2.3.1+7)
├── PROGRESS.md                           # Catatan lengkap Tahap 1–6, Sprint 5–8, v2.1.0–v2.3.1
├── assets/images/app_icon.png            # Logo resmi Ayo Sekolah (launcher icon & branding in-app)
├── docs/                                 # Website Pendamping & Portal Web Admin (GitHub Pages)
│   ├── index.html                        # Landing page publik, peta live Leaflet, pusat unduh APK & QR Code
│   ├── admin.html                        # Portal Web Admin khusus operator (role == 'admin')
│   ├── assets/app_icon.png               # Salinan logo resmi untuk navbar, hero, footer, & favicon
│   ├── css/style.css                     # Design system 90/10 Light/Dark Mode (Plus Jakarta Sans)
│   ├── data/schools-fallback.json        # Cadangan statis 24 sekolah & 79 foto asli Cloudinary
│   └── js/                               # firebase-config.js (SDK v13.4.0), theme.js, landing.js, admin.js
├── android/app/src/main/
│   └── AndroidManifest.xml               # Izin jaringan/lokasi, label "Ayo Sekolah", & <queries> API 30+
├── lib/
│   ├── main.dart                         # Entrypoint, inisialisasi Firebase aman, MultiProvider (+ReviewProvider), Splash -> AuthGate
│   ├── core/
│   │   ├── constants/                    # app_theme, cloudinary_constants, lampung_regions, map_tile_constants, ppdb_constants
│   │   └── utils/                        # haversine_calculator, smart_pathway_advisor, user_level_helper
│   ├── data/
│   │   ├── models/                       # app_user_model, facility_doc, registration_draft, school, school_review_model
│   │   ├── seed/                         # lampung_schools_data (24 sekolah negeri & 79 foto asli Cloudinary)
│   │   └── services/                     # auth, cloudinary, connectivity, external_launcher, firestore, location
│   ├── logic/
│   │   └── providers/                    # auth (+AuthEntryReason, activeChild), connectivity, review, sandbox, school, settings
│   └── presentation/
│       ├── screens/                      # 16 layar (+ProfilePhotoViewerScreen)
│       └── widgets/                      # 23 komponen reusable (+SchoolPeekOverlay, WelcomeGreetingBanner, SchoolReviewsTab, UserLevelBadge)
└── test/                                 # 18 suite unit & widget test (165 kasus uji)
```

---

## Tech Stack

| Kategori | Teknologi / Paket | Versi (`pubspec.yaml`) | Peran |
| :--- | :--- | :--- | :--- |
| **Framework & Bahasa** | Flutter / Dart SDK | Dart `^3.14.0` | Antarmuka lintas platform & Material Design 3 (`material_ui: ^1.1.0`) |
| **State Management** | `provider` | `^6.1.5+1` | `ChangeNotifier` & `ChangeNotifierProxyProvider` sinkron lintas tab |
| **Autentikasi** | `firebase_core`, `firebase_auth` | `^5.2.0`, `^7.1.0` | Login/Register Email-Password, Anonymous Guest, & sinkronisasi `photoURL` |
| **Database Cloud** | `cloud_firestore` | `^7.2.0` | Koleksi `users`, `schools`, `ppdb_registrations`, & `school_reviews` + fallback in-memory |
| **Media & Foto** | Cloudinary (`http`), `image_picker`, `cached_network_image` | `^1.6.0`, `^1.2.4`, `^4.1.1` | Upload foto gedung/fasilitas/avatar (unsigned) & caching gambar |
| **Peta & Geospasial** | `flutter_map`, `latlong2`, `geolocator` | `^8.4.0`, `^0.10.1`, `^14.1.2` | Peta bebas API Key (OSM, Esri Bersih, Esri Satelit), radius zonasi, & GPS |
| **Tema, Preferensi, & Polish** | `google_fonts`, `shared_preferences`, `shimmer`, `flutter_cache_manager` | `^9.0.0`, `^2.5.6`, `^4.0.0`, `^3.5.0` | Plus Jakarta Sans, preferensi tema/peta/onboarding/tutorial per-UID, shimmer, & cache |
| **Konektivitas & Utilitas** | `connectivity_plus`, `url_launcher`, `intl` | `^7.3.1`, `^6.3.3`, `^0.20.3` | Deteksi offline real-time, portal PPDB/WA/Google Maps/GitHub, & format data |

---

## Pembagian 3 Peran Akun

| Fitur / Hak Akses | Tamu (`tamu` / Anonymous) | Orang Tua / Calon Siswa (`orang_tua` / `siswa`) | Admin / Operator Sekolah (`admin`) |
| :--- | :---: | :---: | :---: |
| Jelajah 24 sekolah 15 Kab/Kota, filter, & Long-Press Peek Blur | ✅ | ✅ | ✅ |
| Peta sekolah terdekat (800 m & 1.500 m) + rute Maps | ✅ | ✅ | ✅ |
| Lihat detail 4 tab, kuota, 79 foto asli, & baca ulasan | ✅ | ✅ | ✅ |
| Bandingkan (maks. 2 sekolah) & Cek Peluang Masuk | ✅ | ✅ | ✅ |
| Tulis / edit / hapus ulasan sendiri & kumpulkan XP/Lencana | ❌ *(prompt login)* | ✅ *(Lv. 1–4)* | ✅ *(Operator Terverifikasi Lv. 5)* |
| Tutorial lintas 4 tab (6 langkah) & sapaan adaptif | ✅ *(sapaan + replay)* | ✅ *(auto 1× akun baru + sapaan + replay)* | ✅ *(auto 1× akun baru + sapaan + replay)* |
| Zoom foto profil (`InteractiveViewer`) & ganti foto Cloudinary | Zoom ✅ / Ganti ❌ | ✅ | ✅ |
| Simpan **Sekolah Favorit (Bookmark)** | ❌ *(prompt login)* | ✅ *(milik sendiri)* | ✅ *(milik sendiri)* |
| **Simulasi Daftar** (CRUD draf latihan) | ❌ *(halaman info)* | ✅ *(terisolasi per `userId`)* | ✅ *(pantau semua draf)* |
| **Dashboard Admin**: CRUD sekolah, sync 24 sekolah, & validasi draf | ❌ | ❌ | ✅ |
| **Moderasi Ulasan**: hapus ulasan pengguna lain | ❌ | ❌ | ✅ |

> **Kode Akses Registrasi Operator (Demo Akademik):** Pilih peran **Admin / Operator** pada halaman Daftar Akun lalu masukkan kode **`OPERATOR2026`**.

---

## Ringkasan Keamanan `firestore.rules`

File [`firestore.rules`](./firestore.rules) menerapkan aturan berbasis peran (*Role-Based Access Control*) dan validasi server-side:

- **Helper Functions:** `isSignedIn()`, `isRegisteredUser()` (menolak sesi anonim), `isAdmin()`, `isValidOptionalPhotoUrl()`, `isValidOptionalHomeLocation()`, `isValidOptionalAcademicProfile()`, dan `isValidOptionalChildren()`.
- **`users/{userId}`**: `read` hanya pemilik akun atau Admin; `create`/`update` hanya pemilik akun terdaftar dengan `role in ['orang_tua', 'siswa', 'admin']`; `delete` hanya Admin.
- **`schools/{schoolId}`**: `read` publik (`true`); `create`, `update`, `delete` **khusus Admin**.
- **`ppdb_registrations/{draftId}`**: terisolasi per `userId` (atau Admin) dengan validasi server `namaSiswa`, `nisn` (`^[0-9]{10}$`), `rataRataRapor` (`0..100`), dan `statusSeleksi` (`1..4`).
- **`school_reviews/{reviewId}`**: `read` publik (`true`); `create`/`update` hanya akun terdaftar pemilik ID deterministik `'${idSchool}_$uid'` dengan validasi rating `1..5` dan komentar `3..500` karakter; `delete` pemilik atau Admin (moderasi).
- **Default Deny (`/{document=**}`)**: menolak seluruh baca/tulis koleksi lain.

---

## Perintah Build & Pengujian

```powershell
# 1. Unduh seluruh dependensi
flutter pub get

# 2. Analisis statis (target: 0 error, 0 warning)
flutter analyze

# 3. Jalankan seluruh suite pengujian otomatis (18 file, 165 test cases)
flutter test

# 4. Jalankan aplikasi di emulator / perangkat Android
flutter run

# 5. Bangun APK release final
flutter build apk --release
```

### Daftar Suite Pengujian (`test/` — 18 Suite / 165 Test Cases)
- `test/widget_test.dart` — Alur end-to-end Beranda, Bandingkan, Cek Peluang, Simulasi CRUD, `CloudStatusBadge`, & Hotfix UTS.
- `test/phase2_services_test.dart` — Deteksi konektivitas offline, `OfflineBanner`, `showOfflineWarning`, & `CloudinaryService`.
- `test/batch_5b_auth_sandbox_test.dart` — Autentikasi multi-role (`OPERATOR2026`), `AuthGate`, profil, bookmark, & isolasi draf per `userId`.
- `test/batch_5c_lampung_gallery_test.dart` — 15 Kab/Kota Lampung, dataset 24 sekolah, `syncLampungSchoolsV2`, query hemat kuota, & galeri foto.
- `test/batch_6a_map_test.dart` — `ZonasiMapWidget` (800 m & 1.500 m), *preview sheet*, *mini-map*, & URI rute Google Maps.
- `test/batch_6b_admin_test.dart` — CRUD sekolah Admin, `MapLocationPickerScreen`, validasi wajib `fotoUtama`, Dashboard 2 tab, & catatan operator.
- `test/batch_7_ui_redesign_test.dart` — Tab detail, *expand/collapse* Advisor & Checklist Berkas, target sentuh `>= 48dp`, & bebas overflow `360dp`.
- `test/batch_8_security_release_test.dart` — Verifikasi `firestore.rules`, penanganan `permission-denied`, sync Admin, audit `AndroidManifest.xml`, & versi `2.3.0+6`.
- `test/batch_8a_settings_theme_map_test.dart` — 3 layer peta bebas API Key (OSM/Esri/Satelit), tema Deep Emerald & Slate Light/Dark, `SettingsProvider`, & `SettingsScreen`.
- `test/batch_8b_polish_test.dart` — `AppLogoWidget` + fallback, `SchoolCardSkeleton` Light/Dark, `OnboardingScreen` 3 slide + `hasSeenOnboarding`, & `SplashScreen` tanpa *pending timer*.
- `test/batch_9a_audit_media_test.dart` — Audit koordinat 24 sekolah se-Lampung, 0 URL foto stok Unsplash, 100% foto asli Cloudinary, *placeholder* jujur, & sinkronisasi paksa Admin.
- `test/batch_9b_ux_profile_test.dart` — Bahasa ramah awam, logo di header Beranda, `photoUrl` & avatar Cloudinary, `PremiumIconBadge`, Profil & Pengaturan Light/Dark (`360dp`), serta `DeveloperAboutScreen`.
- `test/batch_9c_tutorial_fluid_test.dart` — Pelacakan tutorial per `uid`, navigasi 6 langkah & Lewati/Mulai Jelajah `InteractiveTutorialOverlay`, auto-trigger 1× akun baru + replay dari Profil & Pengaturan, tombol bantuan `?`, `TactileScaleTap`, `StaggeredFadeSlide`, `FluidIndexedStack`, & konsistensi versi `2.3.0+6`.
- `test/smart_pathway_advisor_test.dart` — Unit test kalibrasi realistis skor jalur **Afirmasi** & **Mutasi** pada seluruh zona jarak & penyesuaian kuota `±3%`.
- `test/batch_9d_role_advisor_test.dart` — Uji regresi Patch v2.2.1: kalibrasi dekat vs jauh, *backward-compatibility* `AppUserModel` & `ChildProfileModel`, CRUD `AuthProvider` & `SchoolProvider` (`Rumah Tersimpan`), diferensiasi `ProfileScreen`, & *auto-fill* multi-anak lintas tab.
- `test/batch_10b_reviews_badges_test.dart` — Perhitungan XP & 4 tingkat lencana + lencana Admin (`UserLevelHelper`), CRUD/edit anti-duplikat & distribusi 5★–1★ (`ReviewProvider`), aturan `school_reviews` di `firestore.rules`, tab **Ulasan** (+ moderasi Admin, Tamu, offline), *pill rating* `SchoolCard`, & kartu **Lencana & Level Saya** `ProfileScreen`.
- `test/batch_10c_peek_zoom_tutorial_test.dart` — Long-press `SchoolPeekOverlay` blur + 5 aksi cepat (Detail, Bandingkan, Favorit + cek Tamu, Rute Maps + cek offline, Simulasi), zoom foto profil `ProfilePhotoViewerScreen` (`InteractiveViewer` 1.0x–4.0x, double-tap, tombol Ubah Foto vs Tamu, pemisahan tap ikon kamera), tutorial lintas 4 tab (6 langkah + Kembali + reset ke Beranda), sapaan adaptif (`freshRegister` vs `returningLogin` vs `appLaunch` pagi/siang/sore/malam & Tamu tanpa *pending timer*), serta konsistensi versi `2.3.1+7`.
- `test/batch_11_final_polish_test.dart` — Verifikasi Design System 90/10 Light & Dark (`#F7F8FA`/`#0A0E17`, *hairline border*, *tight letter spacing*, *tabular figures*, transisi horizontal, `NavigationBar` tanpa kapsul tebal), `PremiumIconBadge` *soft-tinted* datar, `FluidAnimatedNumber`, `FluidProgressBar` (*solid* & *gradient*), `TactileScaleTap` (`0.975`, `100 ms`/`180 ms` `easeOutBack`), *sliding segmented pill* **Daftar | Peta** (`AnimatedAlign`, `240 ms`) tanpa *pending timers*, serta render bebas overflow `360×800` Light & Dark untuk `HomeScreen` baru, `SchoolCard` editorial `16:10`, `SchoolDetailScreen` *parallax* (tab Kuota & Ulasan), `CompareAdvisorScreen`, `ProfileScreen`, `SettingsScreen`, dan konsistensi versi `2.3.1+7`.

---

## Checkpoint Rilis & Arsip APK

| Rilis | Git Tag | Commit Acuan | Versi | Berkas APK Arsip (Luar Repo) |
| :--- | :--- | :---: | :---: | :--- |
| **Beta UTS** | [`v1.0-uts`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v1.0-uts) | `46e3d55` | `1.0.0+1` | `C:\src\AyoSekolah_Releases\v1.0-uts\AyoSekolah-Beta-UTS.apk` (`52.520.318` bytes) |
| **Rilis UAS v2.0** | [`v2.0-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.0-uas) | `21717f7` | `2.0.0+2` | `C:\src\AyoSekolah_Releases\v2.0-uas\AyoSekolah-v2.0-UAS.apk` (`60.036.844` bytes / `57,3 MB`) |
| **Rilis UAS v2.1** | [`v2.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.1-uas) | `71c8aff` | `2.1.0+3` | `C:\src\AyoSekolah_Releases\v2.1-uas\AyoSekolah-v2.1-UAS.apk` (`64.477.100` bytes / `61,5 MB`) |
| **Rilis UAS v2.2** | [`v2.2-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.2-uas) | `829923e` | `2.2.0+4` | `C:\src\AyoSekolah_Releases\v2.2-uas\AyoSekolah-v2.2-UAS.apk` (`64.806.372` bytes / `61,8 MB`) |
| **Patch UAS v2.2.1** | [`v2.2.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.2.1-uas) | `4a12e81` | `2.2.1+5` | `C:\src\AyoSekolah_Releases\v2.2.1-uas\AyoSekolah-v2.2.1-UAS.apk` (`65.413.176` bytes / `62,38 MB`) |
| **Rilis UAS v2.3.0** | [`v2.3-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.3-uas) | `6f4d2d1` | `2.3.0+6` | `C:\src\AyoSekolah_Releases\v2.3-uas\AyoSekolah-v2.3-UAS.apk` (`66.004.532` bytes / `62,95 MB`) |
| **Rilis Final UAS v2.3.1** | [`v2.3.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.3.1-uas) | `HEAD` *(tag `v2.3.1-uas`)* | **`2.3.1+7`** | **`C:\src\AyoSekolah_Releases\v2.3.1-uas\AyoSekolah-v2.3.1-UAS.apk` (`65.939.040` bytes / `62,88 MB`)** |

> **Verifikasi Integritas SHA-256 Arsip APK:**
> - `AyoSekolah-Beta-UTS.apk` (`v1.0-uts`): `57D66F0ACE769E99EF9B749F47EFD95232450D4229916B66E4F91BBB36DE4627` *(utuh, tidak disentuh)*
> - `AyoSekolah-v2.0-UAS.apk` (`v2.0-uas`): `27575FA35A7586693C088E47F26054D8E2C1DF3F397733DF12365768C4ABC2A0` *(utuh, tidak disentuh)*
> - `AyoSekolah-v2.1-UAS.apk` (`v2.1-uas`): `A9B2A2BD52EC18C99C814FB21323F3E51E646ADBFA026004D79EAA8D50BD7147` *(utuh, tidak disentuh)*
> - `AyoSekolah-v2.2-UAS.apk` (`v2.2-uas`): `E9948BC0BBE8DA40E85D130DEF3EAAECFA7470F5894F3AD29CC1438FD30DB8BE` *(utuh, tidak disentuh)*
> - `AyoSekolah-v2.2.1-UAS.apk` (`v2.2.1-uas`): `E10FEB732A508072AB0F128D7EBA72DD857590C8446E4E931FCAB9E6950E9EF2` *(utuh, tidak disentuh)*
> - `AyoSekolah-v2.3-UAS.apk` (`v2.3-uas`): `ABD0C372DDA64165A74BD836F640FF28C3E5B604BA351919E0BE9EA772A19488` *(utuh, tidak disentuh)*
> - `AyoSekolah-v2.3.1-UAS.apk` (`v2.3.1-uas`): `25378F735E309DEE0A050DCDBB85CFC997E88EE1349634749C47C2325A291A2B` *(jalur fallback `C:\src\` karena drive `D:\` tidak tersedia)*

Lihat riwayat rinci setiap tahap dan commit atomik pada [`PROGRESS.md`](./PROGRESS.md).
