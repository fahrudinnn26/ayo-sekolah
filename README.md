# Ayo Sekolah v2.1 (Rilis Final UAS • Provinsi Lampung)

**Ayo Sekolah** adalah aplikasi mobile berbasis **Flutter** & **Firebase** untuk membantu orang tua, calon siswa, dan operator sekolah dalam menelusuri **direktori sekolah**, memantau **radar zonasi berbasis GPS & peta interaktif bebas API Key (OSM / Esri / Satelit)**, menganalisis peluang kelulusan lewat **Smart Multi-Pathway Advisor**, melihat **dokumentasi foto gedung & galeri fasilitas**, mengelola **pengaturan tema Light/Dark & akun**, serta berlatih pendaftaran mandiri melalui **PPDB Sandbox** pada skala **15 Kabupaten/Kota di Provinsi Lampung**.

| Metadata Proyek | Keterangan |
| :--- | :--- |
| **Versi Rilis** | `2.1.0+3` (Rilis Final UAS) |
| **Package / Application ID** | `com.ayosekolah.ayo_sekolah` |
| **Minimum Android SDK** | Android 7.0 (`minSdk = 24`) |
| **Cakupan Wilayah** | 15 Kabupaten/Kota Provinsi Lampung (**24 sekolah negeri** dataset awal + CRUD Admin) |
| **Firebase Project** | `ayo-sekolah-908f4` (Auth + Cloud Firestore) |
| **Media Storage** | Cloudinary (`cloud_name: x4dvinpt`, unsigned preset `ayo_sekolah_upload`) |
| **Checkpoint Git** | [`v1.0-uts`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v1.0-uts) · [`v2.0-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.0-uas) · [`v2.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.1-uas) |

> **Catatan Transparansi PPDB Sandbox:** Fitur simulasi pendaftaran (*PPDB Sandbox*) bersifat **edukatif & latihan mandiri** untuk memantau kesiapan berkas, bukan portal pendaftaran resmi pemerintah. Tautan portal resmi PPDB tetap disediakan pada setiap sekolah dan kartu draf.

---

## Fitur Utama v2.1

- **Beranda & Radar Zonasi (Daftar | Peta Bebas API Key):**
  - *Compact location bar* dengan deteksi GPS otomatis (`geolocator`) + deteksi kabupaten terdekat, serta fallback manual **15 Kabupaten/Kota Provinsi Lampung** dan **7 Kecamatan Kota Bandar Lampung**.
  - Filter wilayah hemat kuota Firestore (`.where('kabupaten', isEqualTo: ...).limit(50)` tanpa `.orderBy` agar bebas *Composite Index*), filter jenjang (`SD`, `SMP`, `SMA`, `SMK`), pencarian real-time (nama, kecamatan, NPSN), serta **Pull-to-Refresh** dan **Shimmer Skeleton** (`SchoolCardSkeleton`) adaptif Light/Dark.
  - Toggle **Daftar | Peta** (`SegmentedButton`) berbasis **3 Layer Peta Bebas API Key** (`MapLayerType`: **Peta Jalan OSM**, **Peta Bersih Esri**, & **Satelit Esri**) dengan tombol mengambang **Layers**, label atribusi dinamis, lingkaran radius zonasi **800 m** (*Sangat Aman* — hijau) dan **1.500 m** (*Waspada* — oranye), *auto-pan* kamera saat filter kabupaten berubah, serta *Modal Bottom Sheet* pratinjau sekolah.
- **Tema Deep Emerald & Slate (Light & Dark Mode) + Font Plus Jakarta Sans:**
  - Palet **Deep Emerald & Slate** (`#065F46`/`#F8FAFC` pada Light Mode & `#10B981`/`#0B1120` pada Dark Mode) dengan tipografi **Plus Jakarta Sans** (`google_fonts`) yang diaudit kontrasnya di seluruh layar utama.
- **Menu Pengaturan Fungsional (`SettingsScreen`):**
  - Terdiri dari 4 bagian: **Tampilan & Peta** (Mode Tema *Sistem/Terang/Gelap* real-time + Layer Peta Default tersimpan di `shared_preferences`), **Akun & Keamanan** (Ubah Nama Tampilan & Kirim Email Reset Sandi), **Penyimpanan & Data** (Bersihkan Cache Foto), serta **Bantuan & Informasi** (FAQ 5 *accordion*, Putar Ulang Onboarding, Disclaimer PPDB, & info versi `2.1.0`).
- **Branding Resmi, Splash Screen, Onboarding, & Animasi Halus:**
  - **Logo Resmi Ayo Sekolah** terpasang sebagai Android Launcher Icon (`flutter_launcher_icons`) dan komponen reusable `AppLogoWidget` di seluruh titik branding.
  - **Animated Splash Screen** (`SplashScreen` berbasis `AnimationController` tanpa *pending timer*) & **Onboarding 3 Slide Perdana** (`OnboardingScreen`, tersimpan via `hasSeenOnboarding`).
  - **Animasi & Mikro-Interaksi:** *Hero Photo* dari kartu ke detail sekolah, *Shimmer Skeleton* loading, *Pull-to-Refresh*, transisi halaman halus (`AppPageRoute`), serta **Haptic Feedback** pada aksi penting (bookmark, bandingkan, stepper, layer peta, & navigasi).
- **Detail Profil Sekolah (3 Tab Ringkas & Galeri Full-Screen):**
  - *Hero header* `SliverAppBar` foto gedung (`CachedNetworkImage`), **Strip 3 Metrik Cepat** (*Jarak*, *Passing Grade*, *Total Kuota*), dan **Sticky Bottom Action Bar** (*Simulasi Daftar*, *Chat WA* mode aman, *Portal PPDB*).
  - **3 Segmented Tab**: *Ringkasan & Peta* (mini-map interaktif `175dp`, layar peta penuh, & rute Google Maps), *Kuota Jalur* (grid 2x2 *Zonasi, Prestasi, Afirmasi, Mutasi*), serta *Dokumentasi & Fasilitas* (galeri foto fasilitas + *pinch-to-zoom* `PhotoGalleryViewer`).
- **Komparasi Side-by-Side & Smart Multi-Pathway Advisor:**
  - Bandingkan maksimal **2 sekolah** berdampingan lintas kabupaten dengan penanda visual keunggulan otomatis (akreditasi, jarak Haversine, *passing grade*, kuota 4 jalur, & fasilitas).
  - Evaluasi peluang 4 jalur PPDB berbasis jarak domisili, rata-rata nilai rapor (`0–100`), status **Afirmasi** (`KIP/PKH/DTKS`), dan **Mutasi** (`SK Pindah`), lengkap dengan banner rekomendasi terbaik dan **Expandable Cards** (`ExpansionTile`).
- **PPDB Sandbox (CRUD Terisolasi per Akun):**
  - Simulasi pembuatan draf dengan validasi **NISN 10 digit**, penghitungan jarak otomatis, *stepper* progres interaktif 4 tahap, **Checklist Berkas** lipat (`X/4 siap`), serta kotak **Catatan Operator** terverifikasi.
  - Terisolasi ketat per `userId` (akun terdaftar hanya melihat draf sendiri; Admin memantau & memvalidasi seluruh draf; Tamu mendapat halaman info ajakan masuk).
- **Autentikasi Multi-Role & Profil Bookmark:**
  - Gerbang autentikasi `AuthGate` dengan login/registrasi **Email & Password** (`firebase_auth`) serta **Masuk sebagai Tamu** (*Anonymous Auth*).
  - Tab **Profil & Bookmark** untuk menyimpan **Sekolah Impian** tersinkron ke Firestore (`users/{uid}`).
- **Dashboard Admin / Operator Sekolah:**
  - Proteksi peran `isAdmin` dengan 2 tab: **Kelola Sekolah** (statistik se-Lampung, tombol eksplisit **Sinkronkan 24 Sekolah Lampung**, CRUD sekolah lengkap dengan **Map Coordinate Picker** & upload foto gedung/fasilitas wajib via **Cloudinary**) dan **Validasi Draf PPDB** (filter tahap 1–4 + simpan status & catatan operator).
- **Deteksi Offline Global & Mode Aman WhatsApp:**
  - Pemantauan jaringan real-time (`connectivity_plus` + verifikasi DNS ringan) dengan `OfflineBanner` global & dialog/snackbar `showOfflineWarning` pada seluruh aksi wajib online.
  - Dialog konsultasi WhatsApp aman (`https://wa.me/?text=...` + *Salin Pesan*) tanpa nomor acak apabila `kontakWa` sekolah belum terverifikasi.

---

## Perbandingan v1.0 (Beta UTS) vs v2.0 vs v2.1 (Rilis Final UAS)

| Aspek | v1.0 — Beta UTS (`v1.0-uts`) | v2.0 — UAS (`v2.0-uas`) | v2.1 — Rilis Final UAS (`v2.1-uas`) |
| :--- | :--- | :--- | :--- |
| **Versi Aplikasi** | `1.0.0+1` | `2.0.0+2` | **`2.1.0+3`** |
| **Cakupan Wilayah** | Pilot 1 kota (Bandar Lampung — 10 sekolah) | 15 Kab/Kota Lampung (24 sekolah + CRUD Admin) | **15 Kab/Kota Lampung (24 sekolah + CRUD Admin)** |
| **Autentikasi & Peran** | Tanpa login (1 mode terbuka) | Multi-Role Firebase Auth | **Multi-Role + Ubah Nama & Reset Sandi di Pengaturan** |
| **Navigasi Utama** | 3 Tab | 4 Tab | **Splash → Onboarding 3 Slide → AuthGate → 4 Tab + Pengaturan** |
| **Visualisasi Peta** | Hanya teks jarak Haversine | OpenStreetMap / CartoDB Voyager | **3 Layer Bebas API Key (OSM, Esri Bersih, Esri Satelit) + Layer Switcher** |
| **Tema & Tipografi** | Material 3 standar MVP | Redesign Play-Store Grade (Light) | **Deep Emerald & Slate (Light & Dark Mode) + Plus Jakarta Sans** |
| **Branding & Animasi** | Ikon default Flutter | Kartu & tab ringkas | **Logo Resmi (Launcher + In-App), Hero Photo, Shimmer Skeleton, Transisi Halus, & Haptic** |
| **Pengujian Otomatis** | 1 file (`widget_test.dart`) | 8 suite (64 test cases) | **10 suite (80 test cases)** lulus 100% + `flutter analyze` 0 issue |

---

## Arsitektur Berlapis & Struktur Proyek

Aplikasi menerapkan arsitektur berlapis (*Layered Architecture*) dengan `provider` untuk pemisahan tanggung jawab antara UI, state/logika bisnis, layanan data, dan konstanta/utilitas.

```text
ayo_sekolah/
├── firestore.rules                       # Aturan keamanan Cloud Firestore produksi (RBAC)
├── pubspec.yaml                          # Metadata proyek & dependensi (v2.1.0+3)
├── PROGRESS.md                           # Catatan perkembangan lengkap Tahap 1–6, Sprint 5–8, & Revisi v2.1.0
├── assets/images/app_icon.png            # Logo resmi Ayo Sekolah (launcher icon & branding in-app)
├── android/app/src/main/
│   └── AndroidManifest.xml               # Izin jaringan/lokasi, label "Ayo Sekolah", & <queries> API 30+
├── lib/
│   ├── main.dart                         # Entrypoint, inisialisasi aman Firebase, MultiProvider, Splash -> Onboarding -> AuthGate
│   ├── core/
│   │   ├── constants/                    # app_theme, cloudinary_constants, lampung_regions, map_tile_constants, ppdb_constants
│   │   └── utils/                        # haversine_calculator, smart_pathway_advisor
│   ├── data/
│   │   ├── models/                       # app_user_model, facility_doc_model, registration_draft_model, school_model
│   │   ├── seed/                         # lampung_schools_data (24 sekolah negeri se-Lampung)
│   │   └── services/                     # auth, cloudinary, connectivity, external_launcher, firestore, location
│   ├── logic/
│   │   └── providers/                    # auth_provider, connectivity_provider, sandbox_provider, school_provider, settings_provider
│   └── presentation/
│       ├── screens/                      # 14 layar (Splash, Onboarding, Auth, MainNav, Home, Detail, Compare, Sandbox, Profile, Settings, Admin, Form, MapPicker, Gallery)
│       └── widgets/                      # 13 komponen reusable (AppLogo, AppPageRoute, SchoolCard, SchoolCardSkeleton, ZonasiMap, OfflineBanner, Stepper, CloudinaryPicker, dll.)
└── test/                                 # 10 suite unit & widget test (80 kasus uji)
```

---

## Tech Stack

| Kategori | Teknologi / Paket | Versi (`pubspec.yaml`) | Peran |
| :--- | :--- | :--- | :--- |
| **Framework & Bahasa** | Flutter / Dart SDK | Dart `^3.14.0` | Antarmuka lintas platform & Material Design 3 (`material_ui: ^1.1.0`) |
| **State Management** | `provider` | `^6.1.5+1` | `ChangeNotifier` & `ChangeNotifierProxyProvider` sinkron lintas tab |
| **Autentikasi** | `firebase_core`, `firebase_auth` | `^5.2.0`, `^7.1.0` | Login/Register Email-Password & Anonymous Guest |
| **Database Cloud** | `cloud_firestore` | `^7.2.0` | Koleksi `users`, `schools`, & `ppdb_registrations` + fallback in-memory |
| **Media & Foto** | Cloudinary (`http`), `image_picker`, `cached_network_image` | `^1.6.0`, `^1.2.4`, `^4.1.1` | Upload foto gedung/fasilitas multipart (unsigned) & caching gambar |
| **Peta & Geospasial** | `flutter_map`, `latlong2`, `geolocator` | `^8.4.0`, `^0.10.1`, `^14.1.2` | Peta bebas API Key (OSM, Esri Bersih, Esri Satelit), radius zonasi, & GPS perangkat |
| **Tema, Preferensi, & Polish** | `google_fonts`, `shared_preferences`, `shimmer`, `flutter_cache_manager` | `^8.0.2`, `^2.5.4`, `^3.0.0`, `^3.4.1` | Plus Jakarta Sans, preferensi tema/peta/onboarding, shimmer skeleton, & manajemen cache foto |
| **Konektivitas & Utilitas** | `connectivity_plus`, `url_launcher`, `intl` | `^7.3.1`, `^6.3.3`, `^0.20.3` | Deteksi online/offline real-time, portal PPDB/WA/Google Maps, & format data |

---

## Pembagian 3 Peran Akun

| Fitur / Hak Akses | Tamu (`tamu` / Anonymous) | Orang Tua / Calon Siswa (`orang_tua` / `siswa`) | Admin / Operator Sekolah (`admin`) |
| :--- | :---: | :---: | :---: |
| Jelajah direktori 15 Kab/Kota & filter jenjang | ✅ | ✅ | ✅ |
| Peta radar zonasi 800 m & 1.500 m + rute Maps | ✅ | ✅ | ✅ |
| Lihat detail sekolah, kuota, & galeri foto | ✅ | ✅ | ✅ |
| Komparasi (maks. 2 sekolah) & Smart Advisor | ✅ | ✅ | ✅ |
| Simpan **Sekolah Impian (Bookmark)** | ❌ *(prompt login)* | ✅ *(milik sendiri)* | ✅ *(milik sendiri)* |
| **PPDB Sandbox** (CRUD draf simulasi) | ❌ *(halaman info)* | ✅ *(terisolasi per `userId`)* | ✅ *(pantau semua draf)* |
| **Dashboard Admin**: CRUD sekolah & upload Cloudinary | ❌ *(akses ditolak)* | ❌ *(akses ditolak)* | ✅ |
| **Sinkronkan 24 Sekolah Lampung** ke Firestore | ❌ | ❌ | ✅ |
| **Validasi Draf PPDB** (ubah tahap 1–4 + catatan) | ❌ | ❌ | ✅ |

> **Kode Akses Registrasi Operator (Demo Akademik):** Pilih peran **Admin / Operator** pada halaman Daftar Akun lalu masukkan kode **`OPERATOR2026`**.

---

## Ringkasan Keamanan `firestore.rules`

File [`firestore.rules`](./firestore.rules) menggantikan *Test Mode* dengan aturan berbasis peran (*Role-Based Access Control*) dan validasi server-side:

- **Helper Functions:**
  - `isSignedIn()`: memastikan `request.auth != null`.
  - `isRegisteredUser()`: memastikan user login **bukan** sesi anonim (`sign_in_provider != 'anonymous'`).
  - `isAdmin()`: memverifikasi `isRegisteredUser()` serta `role == 'admin'` pada dokumen `users/$(request.auth.uid)`.
- **Aturan per Koleksi:**
  - **`users/{userId}`**: `read` hanya pemilik akun atau Admin; `create`/`update` hanya pemilik akun terdaftar dengan `role in ['orang_tua', 'siswa', 'admin']`; `delete` hanya Admin.
  - **`schools/{schoolId}`**: `read` terbuka untuk publik (`true`); `create`, `update`, `delete` **khusus Admin**. *(Saat non-Admin membuka aplikasi, penolakan `permission-denied` pada auto-sync tertangkap bersih tanpa crash/error banner; Admin dapat menekan tombol **Sinkronkan 24 Sekolah Lampung** pada Dashboard.)*
  - **`ppdb_registrations/{draftId}`**:
    - `read` & `delete`: Admin atau pemilik dokumen (`resource.data.userId == request.auth.uid`).
    - `create`: akun terdaftar dengan `request.resource.data.userId == request.auth.uid` + validasi server: `namaSiswa` string non-kosong, `nisn` cocok `^[0-9]{10}$`, `rataRataRapor` bertipe `number` (`0..100`), dan `statusSeleksi` bertipe `int` (`1..4`).
    - `update`: Admin, atau pemilik dokumen terdaftar dengan `userId` tidak berubah serta validasi payload yang sama.
  - **Default Deny (`/{document=**}`)**: menolak seluruh baca/tulis pada koleksi lain yang tidak didefinisikan.

**Cara Menerapkan di Firebase Console:**
1. Buka **Firebase Console** → proyek **`ayo-sekolah-908f4`** → **Firestore Database** → tab **Rules**.
2. Salin seluruh isi [`firestore.rules`](./firestore.rules), tempel ke editor, lalu klik **Publish**.
3. Login sebagai akun **Admin / Operator** di aplikasi → buka **Profil → Panel Admin → Sinkronkan 24 Sekolah Lampung** untuk memastikan seluruh 24 dokumen sekolah v2 termigrasi di Firestore.

---

## Perintah Build & Pengujian

```powershell
# 1. Unduh seluruh dependensi
flutter pub get

# 2. Analisis statis (target: 0 error, 0 warning)
flutter analyze

# 3. Jalankan seluruh suite pengujian otomatis (10 file, 80 test cases)
flutter test

# 4. Jalankan aplikasi di emulator / perangkat Android
flutter run

# 5. Bangun APK release final
flutter build apk --release
```

### Daftar Suite Pengujian (`test/`)
- `test/widget_test.dart` — Alur end-to-end Beranda, Komparasi, Smart Advisor, Sandbox CRUD, `CloudStatusBadge`, & Hotfix UTS.
- `test/phase2_services_test.dart` — Deteksi konektivitas offline, `OfflineBanner`, `showOfflineWarning`, & `CloudinaryService`.
- `test/batch_5b_auth_sandbox_test.dart` — Autentikasi multi-role (`OPERATOR2026`), `AuthGate`, profil, bookmark, & isolasi draf per `userId`.
- `test/batch_5c_lampung_gallery_test.dart` — 15 Kab/Kota Lampung, dataset 24 sekolah, `syncLampungSchoolsV2`, query hemat kuota, & galeri foto.
- `test/batch_6a_map_test.dart` — `ZonasiMapWidget` (800 m & 1.500 m), *preview sheet*, *mini-map*, & URI rute Google Maps.
- `test/batch_6b_admin_test.dart` — CRUD sekolah Admin, `MapLocationPickerScreen`, validasi wajib `fotoUtama`, Dashboard 2 tab, & catatan operator.
- `test/batch_7_ui_redesign_test.dart` — 3 tab detail, *expand/collapse* Advisor & Checklist Berkas, target sentuh `>= 48dp`, & bebas overflow `360dp`.
- `test/batch_8_security_release_test.dart` — Verifikasi `firestore.rules`, penanganan `permission-denied`, tombol sync Admin, audit `AndroidManifest.xml`, & versi `2.1.0+3`.
- `test/batch_8a_settings_theme_map_test.dart` — 3 layer peta bebas API Key (OSM/Esri/Satelit), tema Deep Emerald & Slate Light/Dark, `SettingsProvider`, & `SettingsScreen`.
- `test/batch_8b_polish_test.dart` — `AppLogoWidget` + fallback, `SchoolCardSkeleton` Light/Dark, `OnboardingScreen` 3 slide + `hasSeenOnboarding`, & `SplashScreen` tanpa *pending timer*.

---

## Checkpoint Rilis & Arsip APK

| Rilis | Git Tag | Commit Acuan | Versi | Berkas APK Arsip (Luar Repo) |
| :--- | :--- | :---: | :---: | :--- |
| **Beta UTS** | [`v1.0-uts`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v1.0-uts) | `46e3d55` | `1.0.0+1` | `C:\src\AyoSekolah_Releases\v1.0-uts\AyoSekolah-Beta-UTS.apk` (`52.520.318` bytes) |
| **Rilis UAS v2.0** | [`v2.0-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.0-uas) | `cb8ef6d` | `2.0.0+2` | `C:\src\AyoSekolah_Releases\v2.0-uas\AyoSekolah-v2.0-UAS.apk` (`60.036.844` bytes / `57,3 MB`) |
| **Rilis Final UAS v2.1** | [`v2.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.1-uas) | `HEAD` *(tag `v2.1-uas`)* | `2.1.0+3` | `C:\src\AyoSekolah_Releases\v2.1-uas\AyoSekolah-v2.1-UAS.apk` (`64.477.100` bytes / `61,5 MB`) |

> **Verifikasi Integritas SHA-256 Arsip APK:**
> - `AyoSekolah-Beta-UTS.apk` (`v1.0-uts`): `57D66F0ACE769E99EF9B749F47EFD95232450D4229916B66E4F91BBB36DE4627` *(utuh, tidak berubah)*
> - `AyoSekolah-v2.0-UAS.apk` (`v2.0-uas`): `27575FA35A7586693C088E47F26054D8E2C1DF3F397733DF12365768C4ABC2A0` *(utuh, tidak berubah)*
> - `AyoSekolah-v2.1-UAS.apk` (`v2.1-uas`): `A9B2A2BD52EC18C99C814FB21323F3E51E646ADBFA026004D79EAA8D50BD7147`

Lihat riwayat rinci setiap tahap dan commit atomik pada [`PROGRESS.md`](./PROGRESS.md).
