# Ayo Sekolah v2.2.1 (Rilis Final UAS • Provinsi Lampung)

**Ayo Sekolah** adalah aplikasi mobile berbasis **Flutter** & **Firebase** untuk membantu orang tua, calon siswa, dan operator sekolah di **15 Kabupaten/Kota Provinsi Lampung** dalam mencari **sekolah terdekat** berbasis GPS, **titik rumah tersimpan**, & peta interaktif bebas API Key (**Peta Jalan OSM / Peta Bersih Esri / Satelit Esri**), melihat **foto asli gedung & galeri fasilitas terverifikasi Cloudinary**, **membandingkan 2 sekolah & cek skor kecocokan** 4 jalur PPDB terkalibrasi, mengelola **profil berbeda per peran** (*Data Akademik Siswa*, *Multi-Anak Orang Tua*, *Ringkasan Operasional Admin*) dengan ***auto-fill* lintas tab**, berlatih lewat **Simulasi Daftar mandiri**, serta dipandu **tutorial interaktif spotlight per-akun** dan **animasi fluid**.

| Metadata Proyek | Keterangan |
| :--- | :--- |
| **Versi Rilis** | `2.2.1+5` — `Versi 2.2.1 (Rilis Final UAS • Provinsi Lampung)` |
| **Package / Application ID** | `com.ayosekolah.ayo_sekolah` |
| **Minimum Android SDK** | Android 7.0 (`minSdk = 24`) |
| **Cakupan Wilayah** | 15 Kabupaten/Kota Provinsi Lampung (**24 sekolah negeri terverifikasi Dapodik/OSM** + CRUD Admin) |
| **Firebase Project** | `ayo-sekolah-908f4` (Auth + Cloud Firestore) |
| **Media Storage** | Cloudinary (`cloud_name: x4dvinpt`, unsigned preset `ayo_sekolah_upload` — folder `schools` & `avatars`) |
| **Pengembang** | **Muhammad Fahrudin** (NPM `2413025036` • PTI Angkatan 2024, FKIP Universitas Lampung) · [`github.com/fahrudinnn26`](https://github.com/fahrudinnn26) |
| **Checkpoint Git** | [`v1.0-uts`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v1.0-uts) · [`v2.0-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.0-uas) · [`v2.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.1-uas) · [`v2.2-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.2-uas) · [`v2.2.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.2.1-uas) |

> **Catatan Transparansi Simulasi Daftar:** Fitur **Simulasi Daftar** (*PPDB Sandbox*) bersifat **edukatif & latihan mandiri** untuk mengecek kesiapan berkas, bukan portal pendaftaran resmi pemerintah. Tautan portal resmi PPDB tetap tersedia pada setiap sekolah dan kartu draf.

---

## Patch Final v2.2.1 (Batch 9D — Kalibrasi Advisor & Profil Multi-Peran)

- **Kalibrasi Realistis Skor Jalur Afirmasi (~15%) & Mutasi (~5%):**
  - Skor **Afirmasi** tidak lagi tinggi statis saat jarak jauh: `≤ 800 m` (**78%–85%**), `801–1.500 m` (**68%–77%**), `1.501–3.000 m` (**56%–67%**), dan `> 3.000 m` (**45%–55%** dengan penyesuaian kuota `±3%`, maks. **58%**).
  - Skor **Mutasi** selalu lebih konservatif dibanding Afirmasi pada jarak yang sama: `≤ 800 m` (**72%–80%**), `801–1.500 m` (**62%–71%**), `1.501–3.000 m` (**50%–61%**), dan `> 3.000 m` (**40%–49%** dengan penyesuaian kuota `±3%`, maks. **52%**). Jika syarat tidak terpenuhi, skor tetap **0%**.
  - Rincian kartu lipat menampilkan penjelasan jujur keterbatasan kuota & faktor jarak; UI `CompareAdvisorScreen` memperjelas label **"Skor Kecocokan"** disertai catatan *"Skor adalah estimasi kecocokan jalur berdasarkan jarak, nilai, dan kuota kursi."*
- **Diferensiasi Nyata Profil per Peran & Titik Lokasi Rumah:**
  - Model `ChildProfileModel` & perluasan *backward-compatible* `AppUserModel` (`homeLat`, `homeLng`, `homeLabel`, `nisn`, `jenjangTujuan`, `nilaiRapor`, `isAfirmasi`, `isMutasi`, `children`) tersinkron ke Firestore `users/{uid}` (`SetOptions(merge: true)`) dan divalidasi di `firestore.rules`.
  - **Calon Siswa (`siswa`):** Kartu **Data Akademik Saya** (bottom sheet edit NISN, Jenjang, Nilai Rapor, Afirmasi/Mutasi) + kartu **Titik Lokasi Rumah** (pilih pin peta `MapLocationPickerScreen` / GPS).
  - **Orang Tua / Wali (`orang_tua`):** Kartu **Daftar Anak** (multi-anak: tambah, edit, hapus, pilih anak aktif) + kartu **Titik Lokasi Rumah Keluarga**.
  - **Admin / Operator (`admin`):** Kartu **Ringkasan Operasional** (*Total Sekolah*, *Foto Terverifikasi*, *Draf PPDB Masuk*) + **Panel Admin & Operator**, tanpa form nilai rapor maupun daftar anak.
- **Integrasi Auto-Fill Lintas Tab & Patokan Titik Rumah:**
  - `SchoolProvider` (via `ChangeNotifierProxyProvider`) otomatis menjadikan titik rumah tersimpan sebagai acuan jarak di Beranda (**`Rumah Tersimpan • ...`**), sambil tetap dapat beralih ke GPS atau 15 Kab/Kota kapan saja.
  - **Bandingkan (`CompareAdvisorScreen`):** Pemilih chip **Pilih Anak** (`+ Kelola`) bagi `orang_tua` dan *auto-fill* otomatis nilai rapor + toggle Afirmasi/Mutasi bagi `siswa` & `orang_tua` (tetap bisa digeser manual).
  - **Simulasi (`TrackingSandboxScreen`):** Baris chip **Filter / Pilih Anak** (`Semua` / tiap anak / `+ Kelola`) bagi `orang_tua` dan *auto-fill* Nama Siswa, NISN, serta Nilai Rapor saat menekan **`+ Simulasi Baru`**.

---

## Pembaruan Utama v2.2.0 (Batch 9A, 9B, & 9C)

- **Audit Koordinat Presisi 24 Sekolah & Rute Google Maps Akurat (Batch 9A):**
  - Verifikasi status aktif dan koreksi koordinat/alamat **24/24 sekolah negeri** se-Lampung berbasis **Dapodik Kemendikdasmen & OpenStreetMap Nominatim** (termasuk relokasi SMPN 2 Bandar Lampung & koreksi kecamatan SMAN 1 Metro).
  - Rute Google Maps menggunakan query nama sekolah + wilayah dengan *fallback* pin `maps/search`, serta sinkronisasi paksa Admin v2.2 (`forceOverwriteSeedData: true`) untuk memperbarui dokumen Firestore lama.
- **0 Foto Stok / AI & Foto Asli Cloudinary (Batch 9A):**
  - **100% URL foto stok (`images.unsplash.com`) dihapus**. **12 foto asli terverifikasi visual** untuk **7 sekolah** diunggah ke Cloudinary `x4dvinpt` (`ayo_sekolah/schools`, `isPhotoVerified: true`).
  - **17 sekolah** lainnya dikosongkan secara jujur (`fotoUtama: ''`, `galeriFasilitas: []`) dengan *placeholder* adaptif Light/Dark Mode (*"Foto asli belum tersedia"*) dan *empty state* galeri fasilitas yang informatif.
- **Bahasa Manusiawi Ramah Awam & Logo Resmi di Header Beranda (Batch 9B):**
  - Penyederhanaan teks di seluruh layar utama (`Beranda`, `Bandingkan`, `Simulasi`, `Profil`; `Sekolah Terdekat`, `Cek Peluang Masuk`, `Simulasi Daftar`; status jarak `Sangat Dekat` ≤ 800 m, `Cukup Dekat` 801–1.500 m, `Jarak Jauh` > 1.500 m; tanpa jargon teknis `Haversine`/`Cloud`/`Mode Pilot UTS`).
  - Pemasangan logo resmi `AppLogoWidget` (`42dp`, sudut membulat & bayangan halus) di sisi kanan header **Beranda**.
- **Ganti Foto Profil Multi-Role via Cloudinary (Batch 9B):**
  - Field *backward-compatible* `AppUserModel.photoUrl` tersinkron ke Firebase Auth `photoURL` dan Firestore `users/{uid}` dengan validasi `isValidOptionalPhotoUrl` pada `firestore.rules`.
  - Unggah dari **Galeri / Kamera** (`imageQuality: 75`, `maxWidth: 600`) ke Cloudinary `ayo_sekolah/avatars`, opsi **Hapus Foto Profil**, komponen `UserAvatarWidget`, serta proteksi otomatis untuk Mode Tamu & offline.
- **Profil & Pengaturan Modern dengan Ikon Badge Gradien + Tentang Pengembang (Batch 9B):**
  - Widget *squircle* gradien dua nada `PremiumIconBadge` dan tata letak *grouped settings cards* lega adaptif Light/Dark Mode di `ProfileScreen` & `SettingsScreen`.
  - Halaman **Tentang Pengembang** (`DeveloperAboutScreen`): profil **Muhammad Fahrudin** (NPM `2413025036`, PTI Angkatan 2024, FKIP Universitas Lampung, Kotabumi — Lampung Utara), tautan **GitHub** (`github.com/fahrudinnn26`) via `url_launcher`, serta chip teknologi (`Flutter`, `Firebase`, `Cloudinary`, `OpenStreetMap`).
- **Tutorial Interaktif Spotlight Tour Per-Akun & Bantuan Cepat `?` (Batch 9C):**
  - Pelacakan status tutorial **per akun (`uid`)** berbasis `SharedPreferences` (`seen_app_tutorial_uids`): tampil otomatis **1× saat login pertama** (termasuk akun baru & tamu baru), tidak muncul lagi pada login berikutnya untuk `uid` yang sama, dan mendukung reset serta replay.
  - Overlay *spotlight cutout* kustom (`InteractiveTutorialOverlay`) 4 langkah singkat ramah awam (**Pilih Wilayah & Cari Sekolah**, **Lihat Peta Sekolah**, **Bandingkan & Cek Peluang**, **Simulasi Daftar & Berkas**) dengan indikator `1/4`, tombol **Lewati** & **Lanjut / Selesai**, serta *fallback* kartu terpusat.
  - Tombol **"Ulangi Tutorial Aplikasi"** berikon `PremiumIconBadge` di **Profil** & **Pengaturan**, plus ikon bantuan **`?`** (`Icons.help_outline_rounded`) di `AppBar` **Bandingkan** & **Simulasi** yang membuka *bottom sheet* 3 langkah singkat.
- **Animasi Fluid & Interaksi Taktil (Batch 9C):**
  - Komponen reusable `TactileScaleTap` (`scale` `1.0 -> 0.97`, `110 ms`, `Curves.easeOutCubic`), `StaggeredFadeSlide` (*fade* + geser atas `14 px`, maks. 6 item pertama berbasis `Interval` tanpa `Timer`), dan `FluidIndexedStack` (transisi tab *fade-scale* `200 ms` sambil menjaga state tab tetap hidup).
  - Diterapkan halus pada daftar `SchoolCard` di `HomeScreen`, *grouped cards* di `ProfileScreen`/`SettingsScreen`/`DeveloperAboutScreen`, tombol aksi utama, serta transisi `AnimatedSize`/`AnimatedSwitcher` pada hasil filter dan komparasi.

---

## Fitur Inti Lainnya

- **Beranda & Peta Bebas API Key (Daftar | Peta):** Deteksi GPS otomatis (`geolocator`) + fallback manual 15 Kab/Kota Lampung & 7 Kecamatan Bandar Lampung; 3 layer peta gratis (**Peta Jalan OSM**, **Peta Bersih Esri**, **Satelit Esri**) dengan lingkaran radius **800 m** & **1.500 m**, tombol **Layers**, *Pull-to-Refresh*, dan *Shimmer Skeleton*.
- **Tema Deep Emerald & Slate (Light & Dark Mode):** Palet `#065F46`/`#F8FAFC` (Light) & `#10B981`/`#0B1120` (Dark) dengan tipografi **Plus Jakarta Sans** (`google_fonts`).
- **Splash Screen & Onboarding 3 Slide:** `SplashScreen` animasi berbasis `AnimationController` dan `OnboardingScreen` 3 slide perdana tersimpan di `SettingsProvider.hasSeenOnboarding`.
- **Detail Profil Sekolah (3 Tab & Galeri Full-Screen):** `SliverAppBar` *hero header*, strip 3 metrik cepat, 3 tab (*Ringkasan & Peta*, *Kuota Jalur*, *Dokumentasi & Fasilitas*), `PhotoGalleryViewer` (*pinch-to-zoom*), serta *Sticky Bottom Action Bar* (*Simulasi Daftar*, *Chat WA* mode aman, *Portal PPDB*).
- **Bandingkan 2 Sekolah & Cek Peluang Masuk:** Perbandingan *side-by-side* lintas kabupaten dengan sorotan hijau otomatis + analisis peluang 4 jalur (*Zonasi, Prestasi, Afirmasi, Mutasi*) dan *expandable cards*.
- **Simulasi Daftar (CRUD Terisolasi per Akun):** Validasi **NISN 10 digit**, *stepper* 4 tahap interaktif, *checklist* berkas dinamis (`X/4 siap`), dan kotak **Catatan Operator**.
- **Dashboard Admin / Operator Sekolah:** Proteksi `isAdmin` dengan 2 tab (**Kelola Sekolah** termasuk *Map Picker*, upload Cloudinary, & **Sinkronkan 24 Sekolah Lampung**, serta **Validasi Draf PPDB**).
- **Deteksi Offline Global & Mode Aman WhatsApp:** `OfflineBanner` real-time, `showOfflineWarning`, serta dialog WhatsApp aman (`https://wa.me/?text=...` + *Salin Pesan*) bila kontak sekolah belum terverifikasi.

---

## Evolusi Rilis: v1.0 → v2.0 → v2.1 → v2.2

| Aspek | v1.0 (`v1.0-uts`) | v2.0 (`v2.0-uas`) | v2.1 (`v2.1-uas`) | v2.2 — Final UAS (`v2.2-uas`) |
| :--- | :--- | :--- | :--- | :--- |
| **Versi** | `1.0.0+1` | `2.0.0+2` | `2.1.0+3` | **`2.2.1+5`** *(patch dari `2.2.0+4`)* |
| **Data & Media** | 10 sampel Bandar Lampung | 24 sekolah 15 Kab/Kota | 24 sekolah 15 Kab/Kota | **Audit Dapodik/OSM 24/24 + 0 foto stok + 12 foto asli Cloudinary** |
| **Autentikasi & Profil** | Tanpa login | Multi-Role Firebase Auth | + Ubah Nama & Reset Sandi | **+ Avatar Cloudinary, `PremiumIconBadge`, Profil Siswa vs Multi-Anak Orang Tua, Titik Rumah, & Ringkasan Admin** |
| **Peta & Advisor** | Teks jarak, Light | CartoDB Voyager, Light | 3 Layer Gratis, Deep Emerald Light/Dark | **+ Rute Maps akurat, patokan `Rumah Tersimpan`, kalibrasi Afirmasi/Mutasi, & *auto-fill* lintas tab** |
| **Panduan & Animasi** | Standar MVP | Redesign kartu ringkas | Logo, Splash, Onboarding, Hero, Shimmer | **+ Logo Beranda, Spotlight Tour 4 Langkah Per-Akun, Bantuan `?`, & Animasi Fluid** |
| **Pengujian** | 1 suite | 8 suite (64 tes) | 10 suite (80 tes) | **15 suite (125 tes) lulus 100% + `flutter analyze` 0 issue** |

---

## Arsitektur Berlapis & Struktur Proyek

Aplikasi menerapkan arsitektur berlapis (*Layered Architecture*) dengan `provider` untuk memisahkan UI, state/logika bisnis, layanan data, dan konstanta/utilitas.

```text
ayo_sekolah/
├── firestore.rules                       # Aturan keamanan Cloud Firestore produksi (RBAC + validasi profil v2.2.1)
├── pubspec.yaml                          # Metadata proyek & dependensi (v2.2.1+5)
├── PROGRESS.md                           # Catatan lengkap Tahap 1–6, Sprint 5–8, v2.1.0, v2.2.0, & Patch Final v2.2.1
├── assets/images/app_icon.png            # Logo resmi Ayo Sekolah (launcher icon & branding in-app)
├── android/app/src/main/
│   └── AndroidManifest.xml               # Izin jaringan/lokasi, label "Ayo Sekolah", & <queries> API 30+
├── lib/
│   ├── main.dart                         # Entrypoint, inisialisasi Firebase aman, MultiProvider, Splash -> AuthGate
│   ├── core/
│   │   ├── constants/                    # app_theme, cloudinary_constants, lampung_regions, map_tile_constants, ppdb_constants
│   │   └── utils/                        # haversine_calculator, smart_pathway_advisor
│   ├── data/
│   │   ├── models/                       # app_user_model (+ChildProfileModel, home, akademik), facility_doc, registration_draft, school
│   │   ├── seed/                         # lampung_schools_data (24 sekolah negeri terverifikasi se-Lampung)
│   │   └── services/                     # auth, cloudinary, connectivity, external_launcher, firestore, location
│   ├── logic/
│   │   └── providers/                    # auth (+activeChild), connectivity, sandbox, school (+savedHome), settings (+tutorial per-uid)
│   └── presentation/
│       ├── screens/                      # 15 layar (Splash, Onboarding, Auth, MainNav, Home, Detail, Compare, Sandbox, Profile, Settings, DeveloperAbout, Admin, Form, MapPicker, Gallery)
│       └── widgets/                      # 19 komponen reusable (+role_profile_sheets, InteractiveTutorialOverlay, FluidAnimations, PremiumIconBadge, UserAvatarWidget, dll.)
└── test/                                 # 15 suite unit & widget test (125 kasus uji)
```

---

## Tech Stack

| Kategori | Teknologi / Paket | Versi (`pubspec.yaml`) | Peran |
| :--- | :--- | :--- | :--- |
| **Framework & Bahasa** | Flutter / Dart SDK | Dart `^3.14.0` | Antarmuka lintas platform & Material Design 3 (`material_ui: ^1.1.0`) |
| **State Management** | `provider` | `^6.1.5+1` | `ChangeNotifier` & `ChangeNotifierProxyProvider` sinkron lintas tab |
| **Autentikasi** | `firebase_core`, `firebase_auth` | `^5.2.0`, `^7.1.0` | Login/Register Email-Password, Anonymous Guest, & sinkronisasi `photoURL` |
| **Database Cloud** | `cloud_firestore` | `^7.2.0` | Koleksi `users`, `schools`, & `ppdb_registrations` + fallback in-memory |
| **Media & Foto** | Cloudinary (`http`), `image_picker`, `cached_network_image` | `^1.6.0`, `^1.2.4`, `^4.1.1` | Upload foto gedung/fasilitas/avatar (unsigned) & caching gambar |
| **Peta & Geospasial** | `flutter_map`, `latlong2`, `geolocator` | `^8.4.0`, `^0.10.1`, `^14.1.2` | Peta bebas API Key (OSM, Esri Bersih, Esri Satelit), radius zonasi, & GPS |
| **Tema, Preferensi, & Polish** | `google_fonts`, `shared_preferences`, `shimmer`, `flutter_cache_manager` | `^9.0.0`, `^2.5.6`, `^4.0.0`, `^3.5.0` | Plus Jakarta Sans, preferensi tema/peta/onboarding/tutorial per-UID, shimmer, & cache |
| **Konektivitas & Utilitas** | `connectivity_plus`, `url_launcher`, `intl` | `^7.3.1`, `^6.3.3`, `^0.20.3` | Deteksi offline real-time, portal PPDB/WA/Google Maps/GitHub, & format data |

---

## Pembagian 3 Peran Akun

| Fitur / Hak Akses | Tamu (`tamu` / Anonymous) | Orang Tua / Calon Siswa (`orang_tua` / `siswa`) | Admin / Operator Sekolah (`admin`) |
| :--- | :---: | :---: | :---: |
| Jelajah 24 sekolah 15 Kab/Kota & filter jenjang | ✅ | ✅ | ✅ |
| Peta sekolah terdekat (800 m & 1.500 m) + rute Maps | ✅ | ✅ | ✅ |
| Lihat detail sekolah, kuota, & galeri foto asli | ✅ | ✅ | ✅ |
| Bandingkan (maks. 2 sekolah) & Cek Peluang Masuk | ✅ | ✅ | ✅ |
| Tutorial interaktif spotlight 4 langkah & bantuan `?` | ✅ *(1× per sesi)* | ✅ *(1× per `uid` + replay)* | ✅ *(1× per `uid` + replay)* |
| Ganti foto profil (Cloudinary), ubah nama, reset sandi | ❌ *(prompt login)* | ✅ | ✅ |
| Simpan **Sekolah Favorit (Bookmark)** | ❌ *(prompt login)* | ✅ *(milik sendiri)* | ✅ *(milik sendiri)* |
| **Simulasi Daftar** (CRUD draf latihan) | ❌ *(halaman info)* | ✅ *(terisolasi per `userId`)* | ✅ *(pantau semua draf)* |
| **Dashboard Admin**: CRUD sekolah & upload Cloudinary | ❌ *(akses ditolak)* | ❌ *(akses ditolak)* | ✅ |
| **Sinkronkan 24 Sekolah Lampung** (force overwrite v2.2) | ❌ | ❌ | ✅ |
| **Validasi Draf PPDB** (ubah tahap 1–4 + catatan) | ❌ | ❌ | ✅ |

> **Kode Akses Registrasi Operator (Demo Akademik):** Pilih peran **Admin / Operator** pada halaman Daftar Akun lalu masukkan kode **`OPERATOR2026`**.

---

## Ringkasan Keamanan `firestore.rules`

File [`firestore.rules`](./firestore.rules) menerapkan aturan berbasis peran (*Role-Based Access Control*) dan validasi server-side:

- **Helper Functions:** `isSignedIn()`, `isRegisteredUser()` (menolak sesi anonim), `isAdmin()`, serta `isValidOptionalPhotoUrl()` untuk memastikan URL foto profil aman (kosong atau URL HTTPS valid).
- **`users/{userId}`**: `read` hanya pemilik akun atau Admin; `create`/`update` hanya pemilik akun terdaftar dengan `role in ['orang_tua', 'siswa', 'admin']` dan validasi `photoUrl`; `delete` hanya Admin.
- **`schools/{schoolId}`**: `read` publik (`true`); `create`, `update`, `delete` **khusus Admin**.
- **`ppdb_registrations/{draftId}`**: terisolasi per `userId` (atau Admin) dengan validasi server `namaSiswa` non-kosong, `nisn` cocok `^[0-9]{10}$`, `rataRataRapor` `0..100`, dan `statusSeleksi` `1..4`.
- **Default Deny (`/{document=**}`)**: menolak seluruh baca/tulis koleksi lain.

---

## Perintah Build & Pengujian

```powershell
# 1. Unduh seluruh dependensi
flutter pub get

# 2. Analisis statis (target: 0 error, 0 warning)
flutter analyze

# 3. Jalankan seluruh suite pengujian otomatis (15 file, 125 test cases)
flutter test

# 4. Jalankan aplikasi di emulator / perangkat Android
flutter run

# 5. Bangun APK release final
flutter build apk --release
```

### Daftar Suite Pengujian (`test/`)
- `test/widget_test.dart` — Alur end-to-end Beranda, Bandingkan, Cek Peluang, Simulasi CRUD, `CloudStatusBadge`, & Hotfix UTS.
- `test/phase2_services_test.dart` — Deteksi konektivitas offline, `OfflineBanner`, `showOfflineWarning`, & `CloudinaryService`.
- `test/batch_5b_auth_sandbox_test.dart` — Autentikasi multi-role (`OPERATOR2026`), `AuthGate`, profil, bookmark, & isolasi draf per `userId`.
- `test/batch_5c_lampung_gallery_test.dart` — 15 Kab/Kota Lampung, dataset 24 sekolah, `syncLampungSchoolsV2`, query hemat kuota, & galeri foto.
- `test/batch_6a_map_test.dart` — `ZonasiMapWidget` (800 m & 1.500 m), *preview sheet*, *mini-map*, & URI rute Google Maps.
- `test/batch_6b_admin_test.dart` — CRUD sekolah Admin, `MapLocationPickerScreen`, validasi wajib `fotoUtama`, Dashboard 2 tab, & catatan operator.
- `test/batch_7_ui_redesign_test.dart` — 3 tab detail, *expand/collapse* Advisor & Checklist Berkas, target sentuh `>= 48dp`, & bebas overflow `360dp`.
- `test/batch_8_security_release_test.dart` — Verifikasi `firestore.rules`, penanganan `permission-denied`, sync Admin, audit `AndroidManifest.xml`, & versi `2.2.1+5`.
- `test/batch_8a_settings_theme_map_test.dart` — 3 layer peta bebas API Key (OSM/Esri/Satelit), tema Deep Emerald & Slate Light/Dark, `SettingsProvider`, & `SettingsScreen`.
- `test/batch_8b_polish_test.dart` — `AppLogoWidget` + fallback, `SchoolCardSkeleton` Light/Dark, `OnboardingScreen` 3 slide + `hasSeenOnboarding`, & `SplashScreen` tanpa *pending timer*.
- `test/batch_9a_audit_media_test.dart` — Audit koordinat 24 sekolah se-Lampung, 0 URL foto stok Unsplash, 12 foto asli Cloudinary, *placeholder* jujur, & sinkronisasi paksa Admin v2.2.
- `test/batch_9b_ux_profile_test.dart` — Bahasa ramah awam, logo di header Beranda, `photoUrl` & avatar Cloudinary, `PremiumIconBadge`, Profil & Pengaturan Light/Dark (`360dp`), serta `DeveloperAboutScreen`.
- `test/batch_9c_tutorial_fluid_test.dart` — Pelacakan tutorial per `uid`, navigasi 4 langkah & Lewati/Selesai `InteractiveTutorialOverlay`, auto-trigger 1× + replay dari Profil & Pengaturan, tombol bantuan `?`, `TactileScaleTap`, `StaggeredFadeSlide`, `FluidIndexedStack`, & konsistensi versi `2.2.1+5`.
- `test/smart_pathway_advisor_test.dart` — Unit test kalibrasi realistis skor jalur **Afirmasi** & **Mutasi** pada semua zona jarak (`≤800 m`, `801–1.500 m`, `1.501–3.000 m`, `>3.000 m`), penyesuaian kuota `±3%`, serta alasan jujur keterbatasan kursi.
- `test/batch_9d_role_advisor_test.dart` — Uji regresi Patch Final v2.2.1: kalibrasi dekat vs jauh, *backward-compatibility* `AppUserModel` & `ChildProfileModel`, CRUD `AuthProvider` & `SchoolProvider` (`Rumah Tersimpan`), diferensiasi `ProfileScreen` (`siswa` vs `orang_tua` vs `admin`, `360dp` Light/Dark), serta *auto-fill* & pemilih multi-anak pada `CompareAdvisorScreen` & `TrackingSandboxScreen`.

---

## Checkpoint Rilis & Arsip APK

| Rilis | Git Tag | Commit Acuan | Versi | Berkas APK Arsip (Luar Repo) |
| :--- | :--- | :---: | :---: | :--- |
| **Beta UTS** | [`v1.0-uts`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v1.0-uts) | `46e3d55` | `1.0.0+1` | `C:\src\AyoSekolah_Releases\v1.0-uts\AyoSekolah-Beta-UTS.apk` (`52.520.318` bytes) |
| **Rilis UAS v2.0** | [`v2.0-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.0-uas) | `21717f7` | `2.0.0+2` | `C:\src\AyoSekolah_Releases\v2.0-uas\AyoSekolah-v2.0-UAS.apk` (`60.036.844` bytes / `57,3 MB`) |
| **Rilis UAS v2.1** | [`v2.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.1-uas) | `71c8aff` | `2.1.0+3` | `C:\src\AyoSekolah_Releases\v2.1-uas\AyoSekolah-v2.1-UAS.apk` (`64.477.100` bytes / `61,5 MB`) |
| **Rilis UAS v2.2** | [`v2.2-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.2-uas) | `829923e` | `2.2.0+4` | `C:\src\AyoSekolah_Releases\v2.2-uas\AyoSekolah-v2.2-UAS.apk` (`64.806.372` bytes / `61,8 MB`) |
| **Patch Final UAS v2.2.1** | [`v2.2.1-uas`](https://github.com/fahrudinnn26/ayo-sekolah/tree/v2.2.1-uas) | `HEAD` *(tag `v2.2.1-uas`)* | `2.2.1+5` | `C:\src\AyoSekolah_Releases\v2.2.1-uas\AyoSekolah-v2.2.1-UAS.apk` (`65.413.176` bytes / `62,38 MB`) |

> **Verifikasi Integritas SHA-256 Arsip APK:**
> - `AyoSekolah-Beta-UTS.apk` (`v1.0-uts`): `57D66F0ACE769E99EF9B749F47EFD95232450D4229916B66E4F91BBB36DE4627` *(utuh, tidak disentuh)*
> - `AyoSekolah-v2.0-UAS.apk` (`v2.0-uas`): `27575FA35A7586693C088E47F26054D8E2C1DF3F397733DF12365768C4ABC2A0` *(utuh, tidak disentuh)*
> - `AyoSekolah-v2.1-UAS.apk` (`v2.1-uas`): `A9B2A2BD52EC18C99C814FB21323F3E51E646ADBFA026004D79EAA8D50BD7147` *(utuh, tidak disentuh)*
> - `AyoSekolah-v2.2-UAS.apk` (`v2.2-uas`): `E9948BC0BBE8DA40E85D130DEF3EAAECFA7470F5894F3AD29CC1438FD30DB8BE` *(utuh, tidak disentuh)*
> - `AyoSekolah-v2.2.1-UAS.apk` (`v2.2.1-uas`): `E10FEB732A508072AB0F128D7EBA72DD857590C8446E4E931FCAB9E6950E9EF2` *(jalur fallback `C:\src\` karena drive `D:\` tidak tersedia)*

Lihat riwayat rinci setiap tahap dan commit atomik pada [`PROGRESS.md`](./PROGRESS.md).
