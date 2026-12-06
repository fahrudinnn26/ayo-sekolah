/**
 * Konfigurasi produksi Firebase Web SDK v13.4.0, Cloudinary, peta Leaflet,
 * wilayah Provinsi Lampung, GitHub Releases (anti-404), dan katalog riwayat
 * versi resmi Ayo Sekolah.
 *
 * Seluruh nama koleksi & konstanta diselaraskan 100% dengan aplikasi Flutter
 * (`lib/data/services/firestore_service.dart` & `firestore.rules`).
 */

import { initializeApp } from 'https://www.gstatic.com/firebasejs/13.4.0/firebase-app.js';
import { getAuth } from 'https://www.gstatic.com/firebasejs/13.4.0/firebase-auth.js';
import { getFirestore } from 'https://www.gstatic.com/firebasejs/13.4.0/firebase-firestore.js';

export const firebaseConfig = {
  apiKey: "AIzaSyCUF77fgKQ4pV3YuyEE0qtcfeuq3s_y6g8",
  authDomain: "ayo-sekolah-908f4.firebaseapp.com",
  projectId: "ayo-sekolah-908f4",
  storageBucket: "ayo-sekolah-908f4.firebasestorage.app",
  messagingSenderId: "1001948251469",
  appId: "1:1001948251469:web:bd372456b042c0700c2304",
  measurementId: "G-1Z911LB86W"
};

export const app = initializeApp(firebaseConfig);
export const auth = getAuth(app);
export const db = getFirestore(app);

/** Nama koleksi Cloud Firestore (identik dengan `FirestoreService` & `firestore.rules`). */
export const COLLECTIONS = Object.freeze({
  schools: 'schools',
  users: 'users',
  registrations: 'ppdb_registrations',
  reviews: 'school_reviews',
});

/** Batas query hemat kuota Firestore (menghindari composite index). */
export const QUERY_LIMITS = Object.freeze({
  schools: 100,
  reviews: 500,
});

/** Konfigurasi unggah foto unsigned Cloudinary (identik dengan `CloudinaryConstants`). */
export const CLOUDINARY_CONFIG = Object.freeze({
  cloudName: 'x4dvinpt',
  uploadPreset: 'ayo_sekolah_upload',
  uploadUrl: 'https://api.cloudinary.com/v1_1/x4dvinpt/image/upload',
  schoolsFolder: 'ayo_sekolah/schools',
  facilitiesFolder: 'ayo_sekolah/facilities',
  avatarsFolder: 'ayo_sekolah/avatars',
  verifiedHostPath: 'res.cloudinary.com/x4dvinpt',
  maxImageSizeBytes: 10 * 1024 * 1024, // 10 MB
});

/** Memeriksa apakah URL foto berasal dari akun Cloudinary resmi proyek. */
export function isVerifiedCloudinaryUrl(url) {
  if (typeof url !== 'string') return false;
  const normalized = url.trim().toLowerCase();
  return normalized.length > 0 && normalized.includes(CLOUDINARY_CONFIG.verifiedHostPath);
}

/**
 * Deteksi slug repositori GitHub secara aman:
 * - Remote Git aktif saat ini adalah `fahrudinnn26/ayo-sekolah`.
 * - Jika dipublikasikan atau dipindahkan ke `fahrudinnn26/ayo_sekolah`,
 *   slug otomatis menyesuaikan agar seluruh tautan & API tetap bebas 404.
 */
function detectPreferredRepoSlug() {
  if (typeof window !== 'undefined' && window.location) {
    const host = (window.location.hostname || '').toLowerCase();
    const firstSegment = (window.location.pathname || '')
      .split('/')
      .filter(Boolean)[0];
    if (host.endsWith('.github.io') && firstSegment) {
      if (firstSegment === 'ayo_sekolah' || firstSegment === 'ayo-sekolah') {
        return firstSegment;
      }
    }
  }
  return 'ayo-sekolah';
}

const ACTIVE_REPO_SLUG = detectPreferredRepoSlug();
const FALLBACK_REPO_SLUG = ACTIVE_REPO_SLUG === 'ayo_sekolah' ? 'ayo-sekolah' : 'ayo_sekolah';

export const GITHUB_CONFIG = Object.freeze({
  owner: 'fahrudinnn26',
  repo: ACTIVE_REPO_SLUG,
  fallbackRepo: FALLBACK_REPO_SLUG,
  latestTag: 'v2.3.1-uas',
  latestVersion: 'v2.3.1',
  latestApkName: 'AyoSekolah-v2.3.1-UAS.apk',
  profileUrl: 'https://github.com/fahrudinnn26',
  repoUrl: `https://github.com/fahrudinnn26/${ACTIVE_REPO_SLUG}`,
  releasesPageUrl: `https://github.com/fahrudinnn26/${ACTIVE_REPO_SLUG}/releases`,
  releasesApiUrl: `https://api.github.com/repos/fahrudinnn26/${ACTIVE_REPO_SLUG}/releases`,
  fallbackReleasesPageUrl: `https://github.com/fahrudinnn26/${FALLBACK_REPO_SLUG}/releases`,
  fallbackReleasesApiUrl: `https://api.github.com/repos/fahrudinnn26/${FALLBACK_REPO_SLUG}/releases`,
});

/** Membangun URL halaman tag rilis GitHub untuk repositori aktif. */
export function buildGitHubTagUrl(tag, repoSlug = GITHUB_CONFIG.repo) {
  return `https://github.com/${GITHUB_CONFIG.owner}/${repoSlug}/releases/tag/${encodeURIComponent(tag)}`;
}

/** Membangun URL halaman daftar rilis GitHub untuk repositori aktif. */
export function buildGitHubReleasesUrl(repoSlug = GITHUB_CONFIG.repo) {
  return `https://github.com/${GITHUB_CONFIG.owner}/${repoSlug}/releases`;
}

/**
 * Tiga layer ubin peta gratis bebas API Key (identik dengan `MapTileConstants`
 * di aplikasi mobile v2.3.1).
 */
export const MAP_LAYERS = Object.freeze({
  osm: {
    key: 'osm',
    label: 'Peta Jalan',
    description: 'OpenStreetMap dengan detail jalan lokal',
    url: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    attribution: '&copy; <a href="https://www.openstreetmap.org/copyright" target="_blank" rel="noopener">OpenStreetMap</a> contributors',
    maxZoom: 19,
  },
  street: {
    key: 'street',
    label: 'Peta Bersih',
    description: 'Esri World Street Map bergaya rapi',
    url: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
    attribution: '&copy; Esri, HERE, Garmin',
    maxZoom: 19,
  },
  satellite: {
    key: 'satellite',
    label: 'Satelit',
    description: 'Citra satelit Esri World Imagery',
    url: 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    attribution: '&copy; Esri, Maxar, Earthstar',
    maxZoom: 19,
  },
});

/** Pusat default peta Provinsi Lampung. */
export const LAMPUNG_MAP_CENTER = Object.freeze({
  lat: -4.95,
  lng: 104.95,
  zoom: 8,
});

/** Daftar resmi 15 Kabupaten/Kota Provinsi Lampung (identik dengan `LampungRegions`). */
export const LAMPUNG_REGIONS = Object.freeze([
  { nama: 'Kota Bandar Lampung', ibukota: 'Tanjung Karang', lat: -5.4292, lng: 105.2610 },
  { nama: 'Kota Metro', ibukota: 'Metro Pusat', lat: -5.1131, lng: 105.3067 },
  { nama: 'Kabupaten Lampung Selatan', ibukota: 'Kalianda', lat: -5.7366, lng: 105.5955 },
  { nama: 'Kabupaten Lampung Tengah', ibukota: 'Gunung Sugih', lat: -4.9781, lng: 105.2175 },
  { nama: 'Kabupaten Lampung Utara', ibukota: 'Kotabumi', lat: -4.8261, lng: 104.8819 },
  { nama: 'Kabupaten Lampung Timur', ibukota: 'Sukadana', lat: -5.0692, lng: 105.5469 },
  { nama: 'Kabupaten Lampung Barat', ibukota: 'Liwa', lat: -5.0258, lng: 104.0628 },
  { nama: 'Kabupaten Tulang Bawang', ibukota: 'Menggala', lat: -4.4778, lng: 105.2392 },
  { nama: 'Kabupaten Tulang Bawang Barat', ibukota: 'Panaragan Jaya', lat: -4.5764, lng: 105.0558 },
  { nama: 'Kabupaten Tanggamus', ibukota: 'Kota Agung', lat: -5.4892, lng: 104.6242 },
  { nama: 'Kabupaten Way Kanan', ibukota: 'Blambangan Umpu', lat: -4.5189, lng: 104.5306 },
  { nama: 'Kabupaten Pesawaran', ibukota: 'Gedong Tataan', lat: -5.3886, lng: 105.1072 },
  { nama: 'Kabupaten Pringsewu', ibukota: 'Pringsewu', lat: -5.3586, lng: 104.9744 },
  { nama: 'Kabupaten Mesuji', ibukota: 'Wiralaga Mulya', lat: -4.0342, lng: 105.3417 },
  { nama: 'Kabupaten Pesisir Barat', ibukota: 'Krui', lat: -5.1931, lng: 103.9317 },
]);

export const JENJANG_OPTIONS = Object.freeze(['SD', 'SMP', 'SMA', 'SMK']);
export const STATUS_OPTIONS = Object.freeze(['Negeri', 'Swasta']);
export const AKREDITASI_OPTIONS = Object.freeze(['A', 'B', 'C']);
export const PPDB_JALUR = Object.freeze(['Zonasi', 'Prestasi', 'Afirmasi', 'Mutasi']);

/** Tahapan status seleksi draf PPDB (1–4, identik dengan `PpdbConstants` & `AdminDashboardScreen`). */
export const PPDB_STAGES = Object.freeze([
  {
    value: 1,
    label: 'Draf Tersimpan',
    operatorLabel: 'Draf Tersimpan',
    description: 'Data awal simulasi baru disimpan oleh pendaftar.',
  },
  {
    value: 2,
    label: 'Kelengkapan Berkas',
    operatorLabel: 'Kelengkapan Berkas',
    description: 'Pendaftar sedang menyiapkan dan memeriksa dokumen.',
  },
  {
    value: 3,
    label: 'Siap Verifikasi',
    operatorLabel: 'Siap Verifikasi',
    description: 'Berkas latihan siap diperiksa oleh operator sekolah.',
  },
  {
    value: 4,
    label: 'Terkirim Simulasi',
    operatorLabel: 'Terverifikasi / Selesai',
    description: 'Simulasi telah selesai diverifikasi pada tahap akhir.',
  },
]);

export const DEFAULT_PORTAL_URLS = Object.freeze({
  smaSmk: 'https://lampung.siap-ppdb.com',
  sdSmpBandarLampung: 'https://bandarlampung.siap-ppdb.com',
});

/** Katalog statis riwayat versi resmi Ayo Sekolah (`v2.3.1` s.d. `v1.0.0`). */
export const RELEASE_CATALOG = Object.freeze([
  {
    version: 'v2.3.1',
    versionCode: '2.3.1+7',
    tag: 'v2.3.1-uas',
    badge: 'Versi Terbaru',
    isLatest: true,
    isArchive: false,
    releaseDate: '2026-12-06',
    apkName: 'AyoSekolah-v2.3.1-UAS.apk',
    estimatedSizeBytes: 65939040,
    estimatedSizeLabel: '~62,9 MB',
    sha256: '25378F735E309DEE0A050DCDBB85CFC997E88EE1349634749C47C2325A291A2B',
    headline: 'Polesan desain editorial 90/10, bottom bar ramping, parallax detail, dan animasi cairan.',
    highlights: [
      'Penataan ulang antarmuka dengan prinsip 90% kanvas netral bersih dan 10% aksen Deep Emerald yang tenang di Light & Dark Mode.',
      'Bottom navigation bar lebih ramping tanpa kapsul tebal, dipadukan tipografi Plus Jakarta Sans dan angka tabular presisi.',
      'Kartu sekolah editorial berasio 16:10 dengan satu pil kaca transparan serta header parallax pada halaman detail sekolah.',
      'Animasi cairan (FluidAnimatedNumber & FluidProgressBar) untuk skor peluang, kuota jalur, distribusi ulasan, dan XP.',
      'Lulus 18 suite / 165 test cases otomatis dengan 0 error & 0 warning pada flutter analyze.',
    ],
  },
  {
    version: 'v2.3.0',
    versionCode: '2.3.0+6',
    tag: 'v2.3-uas',
    badge: 'Rilis Mayor UAS',
    isLatest: false,
    isArchive: false,
    releaseDate: '2026-12-06',
    apkName: 'AyoSekolah-v2.3-UAS.apk',
    estimatedSizeBytes: 66004532,
    estimatedSizeLabel: '~63,0 MB',
    sha256: 'ABD0C372DDA64165A74BD836F640FF28C3E5B604BA351919E0BE9EA772A19488',
    headline: '79+ foto asli fasilitas 24/24 sekolah, ulasan gaya Google Maps, level lencana, dan Peek & Pop blur.',
    highlights: [
      'Penambahan +24 foto fasilitas asli ke Cloudinary hingga total 79 foto terverifikasi (minimal 3 foto per sekolah untuk seluruh 24 sekolah).',
      'Fitur Ulasan & Rating sekolah (1 ulasan per akun per sekolah, dapat diedit) lengkap dengan distribusi 5★–1★ dan moderasi hapus oleh Admin.',
      'Sistem Level & Lencana Avatar 4 tingkat berbasis XP aktivitas nyata, ditambah lencana khusus Operator Terverifikasi.',
      'Pratinjau cepat Long-Press Peek & Pop Blur ala WhatsApp iPhone dengan 5 aksi langsung pada kartu sekolah.',
      'Zoom foto profil layar penuh serta tutorial interaktif lintas 4 tab (6 langkah) dan sapaan selamat datang adaptif.',
    ],
  },
  {
    version: 'v2.2.1',
    versionCode: '2.2.1+5',
    tag: 'v2.2.1-uas',
    badge: 'Patch',
    isLatest: false,
    isArchive: false,
    releaseDate: '2026-12-06',
    apkName: 'AyoSekolah-v2.2.1-UAS.apk',
    estimatedSizeBytes: 65413176,
    estimatedSizeLabel: '~62,4 MB',
    sha256: 'E10FEB732A508072AB0F128D7EBA72DD857590C8446E4E931FCAB9E6950E9EF2',
    headline: 'Kalibrasi realistis skor Afirmasi/Mutasi, profil akademik siswa, dan profil multi-anak.',
    highlights: [
      'Kalibrasi ulang perhitungan skor kecocokan jalur Afirmasi (~15%) dan Mutasi (~5%) agar lebih realistis terhadap batas kuota dan jarak.',
      'Profil khusus Calon Siswa untuk menyimpan data akademik pribadi (NISN, jenjang tujuan, nilai rapor, dan status syarat).',
      'Profil Multi-Anak untuk Orang Tua/Wali lengkap dengan penyimpanan titik lokasi rumah keluarga dan auto-fill lintas tab.',
    ],
  },
  {
    version: 'v2.2.0',
    versionCode: '2.2.0+4',
    tag: 'v2.2-uas',
    badge: 'Pembaruan Data',
    isLatest: false,
    isArchive: false,
    releaseDate: '2026-12-06',
    apkName: 'AyoSekolah-v2.2-UAS.apk',
    estimatedSizeBytes: 64806372,
    estimatedSizeLabel: '~61,8 MB',
    sha256: 'E9948BC0BBE8DA40E85D130DEF3EAAECFA7470F5894F3AD29CC1438FD30DB8BE',
    headline: 'Audit koordinat presisi 24 sekolah Dapodik/OSM, nol foto stok, ganti avatar, dan bahasa ramah awam.',
    highlights: [
      'Audit koordinat aktif 24 sekolah negeri se-Lampung berbasis Dapodik Kemendikdasmen & OpenStreetMap untuk rute Google Maps yang tepat.',
      'Penghapusan 100% foto stok/Unsplash dan penggantian bertahap dengan foto asli sekolah terverifikasi di Cloudinary.',
      'Dukungan unggah dan ganti foto profil multi-peran via Cloudinary (`ayo_sekolah/avatars`).',
      'Penyederhanaan istilah teknis menjadi bahasa sehari-hari serta penambahan halaman Tentang Pengembang dan Spotlight Tour.',
    ],
  },
  {
    version: 'v2.1.0',
    versionCode: '2.1.0+3',
    tag: 'v2.1-uas',
    badge: 'Rilis Minor',
    isLatest: false,
    isArchive: false,
    releaseDate: '2026-12-06',
    apkName: 'AyoSekolah-v2.1-UAS.apk',
    estimatedSizeBytes: 64477100,
    estimatedSizeLabel: '~61,5 MB',
    sha256: 'A9B2A2BD52EC18C99C814FB21323F3E51E646ADBFA026004D79EAA8D50BD7147',
    headline: 'Peta OSM & Satelit bebas API Key, tema Deep Emerald Light/Dark, pengaturan, logo resmi, dan onboarding.',
    highlights: [
      'Migrasi penuh ubin peta ke 3 layer gratis tanpa API Key: OpenStreetMap, Esri World Street Map, dan Esri Satelit.',
      'Penerapan palet Deep Emerald & Slate (Light & Dark Mode) bersama font Plus Jakarta Sans.',
      'Halaman Pengaturan lengkap (tampilan, layer peta bawaan, reset sandi, bersihkan cache foto, FAQ).',
      'Pemasangan logo resmi Ayo Sekolah, Splash Screen animasi, Onboarding 3 slide, shimmer skeleton, dan haptic feedback.',
    ],
  },
  {
    version: 'v2.0.0',
    versionCode: '2.0.0+2',
    tag: 'v2.0-uas',
    badge: 'Rilis Mayor',
    isLatest: false,
    isArchive: false,
    releaseDate: '2026-12-05',
    apkName: 'AyoSekolah-v2.0-UAS.apk',
    estimatedSizeBytes: 60036844,
    estimatedSizeLabel: '~57,3 MB',
    sha256: '27575FA35A7586693C088E47F26054D8E2C1DF3F397733DF12365768C4ABC2A0',
    headline: 'Ekspansi 15 Kabupaten/Kota Lampung, autentikasi multi-peran, peta interaktif, dan Dashboard Admin.',
    highlights: [
      'Perluasan cakupan dari Kota Bandar Lampung menjadi 24 sekolah negeri di seluruh 15 Kabupaten/Kota Provinsi Lampung.',
      'Autentikasi multi-role Firebase Auth (Tamu, Calon Siswa, Orang Tua/Wali, dan Admin/Operator) dengan isolasi draf per akun.',
      'Peta interaktif dengan lingkaran radius zonasi 800 m & 1.500 m serta navigasi rute Google Maps.',
      'Dashboard Admin untuk CRUD sekolah, pemilih koordinat peta, unggah foto Cloudinary, validasi draf PPDB, dan deteksi offline global.',
    ],
  },
  {
    version: 'v1.0.0',
    versionCode: '1.0.0+1',
    tag: 'v1.0-uts',
    badge: 'Arsip Rilis Beta UTS',
    isLatest: false,
    isArchive: true,
    releaseDate: '2026-12-05',
    apkName: 'AyoSekolah-Beta-UTS.apk',
    estimatedSizeBytes: 52520318,
    estimatedSizeLabel: '~50,1 MB',
    sha256: '57D66F0ACE769E99EF9B749F47EFD95232450D4229916B66E4F91BBB36DE4627',
    headline: 'Fondasi awal Radar Zonasi Bandar Lampung, komparasi sekolah, Smart Advisor, dan Simulasi PPDB Sandbox.',
    highlights: [
      'Direktori pilot 10 sekolah negeri (SD, SMP, SMA, SMK) di Kota Bandar Lampung dengan perhitungan jarak Haversine.',
      'Fitur bandingkan 2 sekolah dan rekomendasi awal 4 jalur PPDB (Zonasi, Prestasi, Afirmasi, Mutasi).',
      'Simulasi pendaftaran PPDB Sandbox (CRUD draf & stepper 4 tahap) terhubung ke Cloud Firestore.',
    ],
  },
]);

export const DEVELOPER_INFO = Object.freeze({
  fullName: 'Muhammad Fahrudin',
  shortName: 'M. Fahrudin',
  npm: '2413025036',
  program: 'Pendidikan Teknologi Informasi (Angkatan 2024)',
  institution: 'FKIP Universitas Lampung',
  origin: 'Kotabumi, Lampung Utara',
  githubUrl: 'https://github.com/fahrudinnn26',
  githubLabel: 'github.com/fahrudinnn26',
});
