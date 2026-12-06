/**
 * Utilitas bersama untuk website pendamping & Portal Web Admin Ayo Sekolah:
 * - Pengelola tema Light / Dark Mode (`localStorage`)
 * - Format tanggal, waktu relatif, ukuran berkas, angka, & jarak (lokal ID)
 * - Normalisasi dokumen Firestore (selaras 100% dengan model Dart v2.3.1)
 * - Perhitungan XP & Level pengguna (selaras `UserLevelHelper` Flutter)
 * - Sanitasi HTML/URL untuk mencegah XSS
 * - Utilitas animasi: `animateCountUp`, `initScrollReveal` (staggered IntersectionObserver)
 * - Ekspor laporan CSV dengan UTF-8 BOM (siap buka di Microsoft Excel)
 * - Toast notifikasi bergaya floating island dengan progress bar durasi
 */

import { isVerifiedCloudinaryUrl, PPDB_JALUR, PPDB_STAGES } from './firebase-config.js';

const THEME_STORAGE_KEY = 'ayo_sekolah_web_theme';

/* =========================================================================
 * Light / Dark Mode
 * ========================================================================= */

export function getStoredTheme() {
  try {
    const saved = window.localStorage.getItem(THEME_STORAGE_KEY);
    if (saved === 'light' || saved === 'dark') return saved;
  } catch {
    // Abaikan jika localStorage diblokir browser (mode privat ketat)
  }
  return null;
}

export function getPreferredTheme() {
  const stored = getStoredTheme();
  if (stored) return stored;
  if (window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches) {
    return 'dark';
  }
  return 'light';
}

export function applyTheme(theme, { persist = false } = {}) {
  const resolved = theme === 'dark' ? 'dark' : 'light';
  document.documentElement.setAttribute('data-theme', resolved);
  document.documentElement.style.colorScheme = resolved;
  const metaTheme = document.querySelector('meta[name="theme-color"]');
  if (metaTheme) {
    metaTheme.setAttribute('content', resolved === 'dark' ? '#000000' : '#059669');
  }

  if (persist) {
    try {
      window.localStorage.setItem(THEME_STORAGE_KEY, resolved);
    } catch {
      // Abaikan error penyimpanan
    }
  }

  document.querySelectorAll('[data-theme-toggle]').forEach((btn) => {
    const isDark = resolved === 'dark';
    btn.setAttribute('aria-pressed', String(isDark));
    btn.setAttribute(
      'aria-label',
      isDark ? 'Ganti ke tampilan terang' : 'Ganti ke tampilan gelap',
    );
    btn.setAttribute(
      'title',
      isDark ? 'Tampilan Terang' : 'Tampilan Gelap',
    );
    const labelEl = btn.querySelector('[data-theme-label]');
    if (labelEl) {
      labelEl.textContent = isDark ? 'Terang' : 'Gelap';
    }
  });

  window.dispatchEvent(new CustomEvent('ayosekolah:themechange', { detail: { theme: resolved } }));
  return resolved;
}

export function initTheme() {
  const current = getPreferredTheme();
  applyTheme(current, { persist: false });

  document.querySelectorAll('[data-theme-toggle]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const now = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
      applyTheme(now, { persist: true });
    });
  });

  if (window.matchMedia) {
    const mq = window.matchMedia('(prefers-color-scheme: dark)');
    const handleChange = (event) => {
      if (!getStoredTheme()) {
        applyTheme(event.matches ? 'dark' : 'light', { persist: false });
      }
    };
    if (typeof mq.addEventListener === 'function') {
      mq.addEventListener('change', handleChange);
    }
  }
}

/* =========================================================================
 * Sanitasi & Keamanan
 * ========================================================================= */

const HTML_ESCAPE_MAP = Object.freeze({
  '&': '&amp;',
  '<': '&lt;',
  '>': '&gt;',
  '"': '&quot;',
  "'": '&#39;',
  '`': '&#96;',
});

export function escapeHtml(value) {
  if (value === null || value === undefined) return '';
  return String(value).replace(/[&<>"'`]/g, (ch) => HTML_ESCAPE_MAP[ch] || ch);
}

export function safeUrl(value) {
  if (typeof value !== 'string') return '';
  const trimmed = value.trim();
  if (!trimmed) return '';
  try {
    const parsed = new URL(trimmed);
    if (parsed.protocol === 'https:' || parsed.protocol === 'http:') {
      return parsed.href;
    }
  } catch {
    return '';
  }
  return '';
}

/* =========================================================================
 * Helper Format Tanggal, Ukuran, Angka, & Wilayah
 * ========================================================================= */

export function toDateSafe(value) {
  if (!value) return null;
  if (value instanceof Date) {
    return Number.isNaN(value.getTime()) ? null : value;
  }
  if (typeof value === 'object' && typeof value.toDate === 'function') {
    const d = value.toDate();
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (typeof value === 'object' && typeof value.seconds === 'number') {
    const d = new Date(value.seconds * 1000);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (typeof value === 'number') {
    const d = new Date(value);
    return Number.isNaN(d.getTime()) ? null : d;
  }
  if (typeof value === 'string') {
    const trimmed = value.trim();
    if (!trimmed) return null;
    if (/^\d{4}-\d{2}-\d{2}$/.test(trimmed)) {
      const [y, m, d] = trimmed.split('-').map(Number);
      return new Date(y, m - 1, d);
    }
    const parsed = new Date(trimmed);
    return Number.isNaN(parsed.getTime()) ? null : parsed;
  }
  return null;
}

const DATE_ID_FORMATTER = new Intl.DateTimeFormat('id-ID', {
  day: 'numeric',
  month: 'short',
  year: 'numeric',
});

const DATE_LONG_ID_FORMATTER = new Intl.DateTimeFormat('id-ID', {
  day: 'numeric',
  month: 'long',
  year: 'numeric',
});

const DATETIME_ID_FORMATTER = new Intl.DateTimeFormat('id-ID', {
  day: 'numeric',
  month: 'short',
  year: 'numeric',
  hour: '2-digit',
  minute: '2-digit',
});

const NUMBER_ID_FORMATTER = new Intl.NumberFormat('id-ID');

export function formatDateId(value, { long = false } = {}) {
  const date = toDateSafe(value);
  if (!date) return '—';
  return (long ? DATE_LONG_ID_FORMATTER : DATE_ID_FORMATTER).format(date);
}

export function formatDateTimeId(value) {
  const date = toDateSafe(value);
  if (!date) return '—';
  return DATETIME_ID_FORMATTER.format(date);
}

export function formatRelativeTimeId(value) {
  const date = toDateSafe(value);
  if (!date) return 'Baru saja';
  const diffSec = Math.floor((Date.now() - date.getTime()) / 1000);
  if (diffSec < 0) return formatDateId(date);
  if (diffSec < 60) return 'Baru saja';
  const diffMin = Math.floor(diffSec / 60);
  if (diffMin < 60) return `${diffMin} menit lalu`;
  const diffHour = Math.floor(diffMin / 60);
  if (diffHour < 24) return `${diffHour} jam lalu`;
  const diffDay = Math.floor(diffHour / 24);
  if (diffDay < 7) return `${diffDay} hari lalu`;
  const diffWeek = Math.floor(diffDay / 7);
  if (diffWeek < 5) return `${diffWeek} minggu lalu`;
  return formatDateId(date);
}

export function formatFileSize(bytes, fallbackLabel = '—') {
  const num = Number(bytes);
  if (!Number.isFinite(num) || num <= 0) return fallbackLabel;
  if (num < 1024) return `${Math.round(num)} B`;
  const kb = num / 1024;
  if (kb < 1024) return `${kb.toFixed(1).replace('.', ',')} KB`;
  const mb = kb / 1024;
  if (mb < 1024) return `${mb.toFixed(2).replace('.', ',')} MB`;
  const gb = mb / 1024;
  return `${gb.toFixed(2).replace('.', ',')} GB`;
}

export function formatNumberId(value) {
  const num = Number(value);
  if (!Number.isFinite(num)) return '0';
  return NUMBER_ID_FORMATTER.format(num);
}

export function formatDecimalId(value, digits = 1) {
  const num = Number(value);
  if (!Number.isFinite(num)) return (0).toFixed(digits).replace('.', ',');
  return num.toFixed(digits).replace('.', ',');
}

export function formatDistanceMeters(meters) {
  const num = Number(meters);
  if (!Number.isFinite(num) || num <= 0) return '—';
  if (num < 1000) return `${Math.round(num)} m`;
  return `${(num / 1000).toFixed(2).replace('.', ',')} km`;
}

export function shortKabupaten(name) {
  const trimmed = String(name || '').trim();
  if (!trimmed) return 'Kota Bandar Lampung';
  if (trimmed.startsWith('Kabupaten ')) {
    return `Kab. ${trimmed.slice('Kabupaten '.length)}`;
  }
  return trimmed;
}

export function getInitials(name) {
  const parts = String(name || '')
    .trim()
    .split(/\s+/)
    .filter(Boolean);
  if (parts.length === 0) return 'U';
  if (parts.length === 1) return parts[0].slice(0, 1).toUpperCase();
  return `${parts[0].slice(0, 1)}${parts[1].slice(0, 1)}`.toUpperCase();
}

export function labelForRole(role) {
  switch (String(role || '').trim().toLowerCase()) {
    case 'siswa':
      return 'Calon Siswa';
    case 'orang_tua':
      return 'Orang Tua / Wali';
    case 'tamu':
      return 'Pengunjung Tamu';
    case 'admin':
      return 'Admin / Operator';
    default:
      return 'Pengguna';
  }
}

export function getStageInfo(statusSeleksi) {
  const num = Number(statusSeleksi);
  return PPDB_STAGES.find((s) => s.value === num) || PPDB_STAGES[0];
}

export function jenjangPillClass(jenjang) {
  switch (String(jenjang || '').trim().toUpperCase()) {
    case 'SD':
      return 'pill pill--jenjang-sd';
    case 'SMP':
      return 'pill pill--jenjang-smp';
    case 'SMA':
      return 'pill pill--jenjang-sma';
    case 'SMK':
      return 'pill pill--jenjang-smk';
    default:
      return 'pill';
  }
}

export function buildGoogleMapsDirectionsUrl(school) {
  const lat = Number(school.latitude);
  const lng = Number(school.longitude);
  const hasCoords = Number.isFinite(lat) && Number.isFinite(lng) && (lat !== 0 || lng !== 0);
  const queryParts = [school.namaSekolah, school.kabupaten, 'Lampung']
    .map((v) => String(v || '').trim())
    .filter(Boolean);

  if (hasCoords) {
    return `https://www.google.com/maps/dir/?api=1&destination=${encodeURIComponent(`${lat},${lng}`)}&travelmode=driving`;
  }
  return `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(queryParts.join(', '))}`;
}

export function buildGoogleMapsPlaceUrl(school) {
  const lat = Number(school.latitude);
  const lng = Number(school.longitude);
  const name = String(school.namaSekolah || '').trim();
  const kab = String(school.kabupaten || '').trim();
  if (name && kab) {
    return `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(`${name}, ${kab}, Lampung`)}`;
  }
  if (Number.isFinite(lat) && Number.isFinite(lng)) {
    return `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(`${lat},${lng}`)}`;
  }
  return 'https://www.google.com/maps';
}

/* =========================================================================
 * Normalisasi Model Data Firestore (100% kompatibel dengan model Dart)
 * ========================================================================= */

function parseIntSafe(val, fallback = 0) {
  if (typeof val === 'number' && Number.isFinite(val)) return Math.trunc(val);
  if (typeof val === 'string') {
    const parsed = Number.parseInt(val.trim(), 10);
    return Number.isFinite(parsed) ? parsed : fallback;
  }
  return fallback;
}

function parseFloatSafe(val, fallback = 0) {
  if (typeof val === 'number' && Number.isFinite(val)) return val;
  if (typeof val === 'string') {
    const parsed = Number.parseFloat(val.trim().replace(',', '.'));
    return Number.isFinite(parsed) ? parsed : fallback;
  }
  return fallback;
}

function parseOptionalFloat(val) {
  if (val === null || val === undefined || val === '') return null;
  if (typeof val === 'number') return Number.isFinite(val) ? val : null;
  if (typeof val === 'string') {
    const parsed = Number.parseFloat(val.trim().replace(',', '.'));
    return Number.isFinite(parsed) ? parsed : null;
  }
  return null;
}

export function normalizeSchool(raw = {}, docId = '') {
  const idSchool = String(raw.idSchool || '').trim() || String(docId || '').trim();
  const kuotaRaw = raw.kuota && typeof raw.kuota === 'object' ? raw.kuota : {};
  const kuota = {};
  for (const jalur of PPDB_JALUR) {
    kuota[jalur] = Math.max(0, parseIntSafe(kuotaRaw[jalur], 0));
  }
  for (const [k, v] of Object.entries(kuotaRaw)) {
    if (!(k in kuota)) kuota[k] = Math.max(0, parseIntSafe(v, 0));
  }
  const totalKuota = Object.values(kuota).reduce((sum, n) => sum + n, 0);

  const fasilitas = Array.isArray(raw.fasilitas)
    ? raw.fasilitas.map((item) => String(item || '').trim()).filter(Boolean)
    : [];

  const galeriFasilitas = Array.isArray(raw.galeriFasilitas)
    ? raw.galeriFasilitas
        .filter((item) => item && typeof item === 'object')
        .map((item) => ({
          nama: String(item.nama || '').trim(),
          fotoUrl: String(item.fotoUrl || '').trim(),
          keterangan: String(item.keterangan || '').trim(),
        }))
        .filter((item) => item.fotoUrl.length > 0)
    : [];

  const fotoUtama = String(raw.fotoUtama || '').trim();
  const isPhotoVerified =
    typeof raw.isPhotoVerified === 'boolean'
      ? raw.isPhotoVerified
      : isVerifiedCloudinaryUrl(fotoUtama);

  return {
    idSchool,
    namaSekolah: String(raw.namaSekolah || '').trim(),
    jenjang: String(raw.jenjang || '').trim() || 'SMA',
    status: String(raw.status || '').trim() || 'Negeri',
    akreditasi: String(raw.akreditasi || '').trim() || 'A',
    kabupaten: String(raw.kabupaten || '').trim() || 'Kota Bandar Lampung',
    kecamatan: String(raw.kecamatan || '').trim(),
    npsn: String(raw.npsn || '').trim(),
    latitude: parseFloatSafe(raw.latitude, 0),
    longitude: parseFloatSafe(raw.longitude, 0),
    kontakWa: String(raw.kontakWa || '').trim(),
    kuota,
    totalKuota,
    passingGrade: parseFloatSafe(raw.passingGrade, 0),
    fasilitas,
    urlPortalPpdb: String(raw.urlPortalPpdb || '').trim(),
    websiteResmi: String(raw.websiteResmi || '').trim(),
    alamatPosko: String(raw.alamatPosko || '').trim(),
    fotoUtama,
    galeriFasilitas,
    isPhotoVerified,
  };
}

export function normalizeReview(raw = {}, docId = '') {
  const idSchool = String(raw.idSchool || '').trim();
  const userId = String(raw.userId || '').trim();
  const idReview =
    String(raw.idReview || '').trim() ||
    String(docId || '').trim() ||
    `${idSchool}_${userId}`;
  const createdAt = toDateSafe(raw.createdAt) || new Date();
  const updatedAt = toDateSafe(raw.updatedAt) || createdAt;
  const rating = Math.min(5, Math.max(1, Math.round(parseFloatSafe(raw.rating, 5))));
  const authorLevel = Math.min(5, Math.max(0, parseIntSafe(raw.authorLevel, 1)));

  return {
    idReview,
    idSchool,
    userId,
    authorName: String(raw.authorName || '').trim() || 'Pengguna',
    authorPhotoUrl: String(raw.authorPhotoUrl || '').trim(),
    authorRole: String(raw.authorRole || 'siswa').trim().toLowerCase(),
    reviewerStatus: String(raw.reviewerStatus || '').trim() || 'Calon Siswa',
    authorLevel,
    authorBadgeTitle: String(raw.authorBadgeTitle || '').trim() || 'Penjelajah Baru',
    rating,
    komentar: String(raw.komentar || '').trim(),
    createdAt,
    updatedAt,
    isEdited: updatedAt.getTime() - createdAt.getTime() >= 5000,
  };
}

export function normalizeDraft(raw = {}, docId = '') {
  const idRegistrasi =
    String(raw.idRegistrasi || '').trim() || String(docId || '').trim();
  const statusSeleksi = Math.min(4, Math.max(1, parseIntSafe(raw.statusSeleksi, 1)));

  return {
    idRegistrasi,
    idSchool: String(raw.idSchool || '').trim(),
    namaSekolah: String(raw.namaSekolah || '').trim(),
    namaSiswa: String(raw.namaSiswa || '').trim(),
    nisn: String(raw.nisn || '').trim(),
    jalurPilihan: String(raw.jalurPilihan || '').trim() || 'Zonasi',
    rataRataRapor: parseFloatSafe(raw.rataRataRapor, 0),
    jarakMeter: parseFloatSafe(raw.jarakMeter, 0),
    statusSeleksi,
    createdAt: toDateSafe(raw.createdAt) || new Date(),
    userId: String(raw.userId || '').trim() || null,
    catatanOperator: String(raw.catatanOperator || '').trim() || '',
    validatedBy: String(raw.validatedBy || '').trim() || '',
  };
}

const VALID_JENJANG = new Set(['SD', 'SMP', 'SMA', 'SMK']);
const VALID_ROLES = new Set(['tamu', 'orang_tua', 'siswa', 'admin']);

export function normalizeUser(raw = {}, docId = '') {
  const uid = String(raw.uid || '').trim() || String(docId || '').trim();
  const rawRole = String(raw.role || '').trim().toLowerCase();
  const role = VALID_ROLES.has(rawRole) ? rawRole : 'siswa';
  const rawNama = String(raw.nama || '').trim();
  const nama = rawNama || (role === 'tamu' ? 'Tamu' : 'Pengguna');

  const homeLat = parseOptionalFloat(raw.homeLat);
  const homeLng = parseOptionalFloat(raw.homeLng);
  const hasHomeLocation =
    homeLat !== null &&
    homeLng !== null &&
    homeLat >= -90 &&
    homeLat <= 90 &&
    homeLng >= -180 &&
    homeLng <= 180;

  const rawJenjang = String(raw.jenjangTujuan || '').trim().toUpperCase();
  const jenjangTujuan = VALID_JENJANG.has(rawJenjang) ? rawJenjang : 'SMA';

  const rawRapor = parseOptionalFloat(raw.nilaiRapor);
  const nilaiRapor = rawRapor !== null ? Math.min(100, Math.max(0, rawRapor)) : null;

  const bookmarks = [];
  if (Array.isArray(raw.bookmarks)) {
    for (const item of raw.bookmarks) {
      const id = String(item || '').trim();
      if (id && !bookmarks.includes(id)) bookmarks.push(id);
    }
  }

  const children = [];
  if (Array.isArray(raw.children)) {
    const seen = new Set();
    raw.children.forEach((item, idx) => {
      if (!item || typeof item !== 'object') return;
      const id = String(item.id || '').trim() || `child_${idx + 1}`;
      if (seen.has(id)) return;
      seen.add(id);
      const cj = String(item.jenjangTujuan || '').trim().toUpperCase();
      const cr = parseOptionalFloat(item.nilaiRapor);
      children.push({
        id,
        nama: String(item.nama || '').trim() || `Anak ${idx + 1}`,
        nisn: String(item.nisn || '').trim(),
        jenjangTujuan: VALID_JENJANG.has(cj) ? cj : 'SMA',
        nilaiRapor: cr !== null ? Math.min(100, Math.max(0, cr)) : 85.0,
        isAfirmasi: item.isAfirmasi === true,
        isMutasi: item.isMutasi === true,
      });
    });
  }

  const nisn = String(raw.nisn || '').trim();
  const isAfirmasi = raw.isAfirmasi === true;
  const isMutasi = raw.isMutasi === true;

  return {
    uid,
    nama,
    email: String(raw.email || '').trim(),
    role,
    photoUrl: String(raw.photoUrl || '').trim(),
    bookmarks,
    homeLat: hasHomeLocation ? homeLat : null,
    homeLng: hasHomeLocation ? homeLng : null,
    homeLabel: String(raw.homeLabel || '').trim(),
    hasHomeLocation,
    nisn,
    jenjangTujuan,
    nilaiRapor,
    isAfirmasi,
    isMutasi,
    hasStudentAcademicProfile:
      nilaiRapor !== null || nisn.length > 0 || isAfirmasi || isMutasi,
    children,
    createdAt: toDateSafe(raw.createdAt),
  };
}

/**
 * Menghitung level & XP aktivitas nyata pengguna, identik dengan `UserLevelHelper`
 * di aplikasi mobile Flutter v2.3.1.
 */
export function computeUserLevelInfo(user, { reviewCount = 0, draftCount = 0 } = {}) {
  if (!user || user.role === 'tamu') {
    return {
      level: 0,
      title: 'Pengunjung Tamu',
      xp: 0,
      nextLevelXp: null,
      progress: 0,
      ringClass: 'avatar-ring--guest',
      pillClass: 'pill',
      isAdmin: false,
    };
  }
  if (user.role === 'admin') {
    return {
      level: 5,
      title: 'Operator Terverifikasi',
      xp: 500,
      nextLevelXp: null,
      progress: 100,
      ringClass: 'avatar-ring--admin',
      pillClass: 'pill pill--accent',
      isAdmin: true,
    };
  }

  const profileDone = user.role === 'orang_tua'
    ? user.children.length > 0
    : user.hasStudentAcademicProfile;

  const xp =
    (profileDone ? 30 : 0) +
    (user.hasHomeLocation ? 20 : 0) +
    Math.max(0, reviewCount) * 30 +
    Math.min(4, Math.max(0, draftCount)) * 25 +
    Math.min(5, user.bookmarks.length) * 10;

  if (xp >= 220) {
    return {
      level: 4,
      title: 'Kontributor Teladan',
      xp,
      nextLevelXp: null,
      progress: 100,
      ringClass: 'avatar-ring--lv4',
      pillClass: 'pill pill--amber',
      isAdmin: false,
    };
  }
  if (xp >= 120) {
    return {
      level: 3,
      title: 'Pejuang PPDB',
      xp,
      nextLevelXp: 220,
      progress: Math.round(((xp - 120) / 100) * 100),
      ringClass: 'avatar-ring--lv3',
      pillClass: 'pill pill--violet',
      isAdmin: false,
    };
  }
  if (xp >= 50) {
    return {
      level: 2,
      title: 'Pencari Cermat',
      xp,
      nextLevelXp: 120,
      progress: Math.round(((xp - 50) / 70) * 100),
      ringClass: 'avatar-ring--lv2',
      pillClass: 'pill pill--sky',
      isAdmin: false,
    };
  }
  return {
    level: 1,
    title: 'Penjelajah Baru',
    xp,
    nextLevelXp: 50,
    progress: Math.round((xp / 50) * 100),
    ringClass: 'avatar-ring--lv1',
    pillClass: 'pill pill--accent',
    isAdmin: false,
  };
}

const ADMIN_SHIELD_SVG =
  '<svg width="9" height="9" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 2 4 5v6.09c0 5.05 3.41 9.76 8 10.91 4.59-1.15 8-5.86 8-10.91V5l-8-3zm-1 14-3.5-3.5 1.41-1.41L11 13.17l4.59-4.58L17 10l-6 6z"/></svg>';

export function renderAvatarHtml({
  name = 'Pengguna',
  photoUrl = '',
  level = 1,
  isAdmin = false,
  sizeClass = 'avatar-sm',
  showRing = true,
} = {}) {
  const safePhoto = safeUrl(photoUrl);
  const inner = `<div class="${escapeHtml(sizeClass)}">${
    safePhoto
      ? `<img src="${escapeHtml(safePhoto)}" alt="${escapeHtml(name)}" loading="lazy">`
      : escapeHtml(getInitials(name))
  }</div>`;

  if (!showRing) return inner;

  const ringMod = isAdmin
    ? 'avatar-ring--admin'
    : level >= 4
      ? 'avatar-ring--lv4'
      : level === 3
        ? 'avatar-ring--lv3'
        : level === 2
          ? 'avatar-ring--lv2'
          : level === 1
            ? 'avatar-ring--lv1'
            : 'avatar-ring--guest';

  return `
    <span class="avatar-ring ${ringMod}">
      ${inner}
      ${isAdmin ? `<span class="avatar-shield" title="Operator Terverifikasi">${ADMIN_SHIELD_SVG}</span>` : ''}
    </span>
  `;
}

/* =========================================================================
 * Utilitas Animasi: Count-Up Halus (`requestAnimationFrame`)
 * ========================================================================= */

const countUpFrameMap = new WeakMap();
const countUpValueMap = new WeakMap();

/**
 * Menganimasikan angka KPI dari nilai sebelumnya (atau `from`) ke `targetNumber`.
 * Mendukung angka bulat maupun desimal (mis. rating `4,8` atau `4.8`).
 *
 * @param {HTMLElement|null} element
 * @param {number} targetNumber
 * @param {Object} [options]
 * @param {number} [options.duration=820]
 * @param {number} [options.decimals=0]
 * @param {string} [options.prefix='']
 * @param {string} [options.suffix='']
 * @param {number} [options.from]
 * @param {string} [options.decimalSeparator=',']
 */
export function animateCountUp(element, targetNumber, options = {}) {
  if (!element) return;
  const target = Number(targetNumber);
  if (!Number.isFinite(target)) return;

  const {
    duration = 820,
    decimals = Number.isInteger(target) ? 0 : 1,
    prefix = '',
    suffix = '',
    from,
    decimalSeparator = ',',
  } = options;

  const formatVal = (val) => {
    if (decimals > 0) {
      const fixed = val.toFixed(decimals);
      const formatted = decimalSeparator === '.' ? fixed : fixed.replace('.', decimalSeparator);
      return `${prefix}${formatted}${suffix}`;
    }
    return `${prefix}${NUMBER_ID_FORMATTER.format(Math.round(val))}${suffix}`;
  };

  // Batalkan animasi sebelumnya pada elemen yang sama
  const prevRaf = countUpFrameMap.get(element);
  if (prevRaf) window.cancelAnimationFrame(prevRaf);

  const prefersReduced =
    window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  const startVal = typeof from === 'number' && Number.isFinite(from)
    ? from
    : (countUpValueMap.has(element) ? countUpValueMap.get(element) : 0);

  if (prefersReduced || duration <= 0 || Math.abs(target - startVal) < 0.0001) {
    countUpValueMap.set(element, target);
    element.textContent = formatVal(target);
    return;
  }

  const startTime = performance.now();
  const delta = target - startVal;

  const step = (now) => {
    const elapsed = now - startTime;
    const t = Math.min(1, Math.max(0, elapsed / duration));
    // Cubic / quintic ease-out selaras dengan kurva `cubic-bezier(0.22, 1, 0.36, 1)`
    const eased = 1 - Math.pow(1 - t, 3.4);
    const current = startVal + delta * eased;
    element.textContent = formatVal(current);

    if (t < 1) {
      const rafId = window.requestAnimationFrame(step);
      countUpFrameMap.set(element, rafId);
    } else {
      countUpFrameMap.delete(element);
      countUpValueMap.set(element, target);
      element.textContent = formatVal(target);
    }
  };

  const rafId = window.requestAnimationFrame(step);
  countUpFrameMap.set(element, rafId);
}

/* =========================================================================
 * Ekspor Data ke CSV (UTF-8 BOM — rapi saat dibuka di Microsoft Excel)
 * ========================================================================= */

function escapeCsvCell(value, delimiter = ',') {
  if (value === null || value === undefined) return '';
  let str = String(value);
  // Cegah formula injection Excel tanpa merusak koordinat negatif (mis. -5.426328)
  if (/^[=+@]/.test(str) || (/^-/.test(str) && !/^-\d+(\.\d+)?$/.test(str.trim()))) {
    str = `'${str}`;
  }
  const needsQuotes =
    str.includes('"') ||
    str.includes('\n') ||
    str.includes('\r') ||
    str.includes(delimiter);
  if (needsQuotes) {
    return `"${str.replace(/"/g, '""')}"`;
  }
  return str;
}

/**
 * Mengunduh tabel data sebagai berkas `.csv` ber-UTF-8 BOM.
 *
 * @param {string} filename Nama berkas (ekstensi `.csv` otomatis ditambahkan jika belum ada)
 * @param {string[]} headers Baris judul kolom
 * @param {Array<Array<unknown>>} rows Baris data
 * @param {{ delimiter?: string }} [options]
 */
export function exportToCsv(filename, headers = [], rows = [], { delimiter = ',' } = {}) {
  const safeName = String(filename || 'export-ayo-sekolah')
    .trim()
    .replace(/[^a-zA-Z0-9._-]+/g, '-');
  const finalName = safeName.toLowerCase().endsWith('.csv') ? safeName : `${safeName}.csv`;

  const lines = [];
  if (Array.isArray(headers) && headers.length > 0) {
    lines.push(headers.map((h) => escapeCsvCell(h, delimiter)).join(delimiter));
  }
  for (const row of rows) {
    const cells = Array.isArray(row) ? row : [row];
    lines.push(cells.map((c) => escapeCsvCell(c, delimiter)).join(delimiter));
  }

  // UTF-8 BOM (\uFEFF) + CRLF agar langsung terbaca rapi di Microsoft Excel Windows
  const csvContent = `\uFEFF${lines.join('\r\n')}`;
  const blob = new Blob([csvContent], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);

  const link = document.createElement('a');
  link.href = url;
  link.setAttribute('download', finalName);
  link.style.display = 'none';
  document.body.appendChild(link);
  link.click();
  link.remove();

  window.setTimeout(() => URL.revokeObjectURL(url), 1500);
  return finalName;
}

/* =========================================================================
 * Toast Notifikasi Floating Island (Ikon + Progress Bar + Pause on Hover)
 * ========================================================================= */

const MAX_TOASTS = 4;

function ensureToastRoot() {
  let root = document.getElementById('toast-root');
  if (!root) {
    root = document.createElement('div');
    root.id = 'toast-root';
    root.className = 'toast-root';
    root.setAttribute('aria-live', 'polite');
    root.setAttribute('aria-atomic', 'false');
    document.body.appendChild(root);
  }
  return root;
}

const TOAST_ICONS = Object.freeze({
  success:
    '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"/></svg>',
  error:
    '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="m15 9-6 6"/><path d="m9 9 6 6"/></svg>',
  warning:
    '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"><path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z"/><path d="M12 9v4"/><path d="M12 17h.01"/></svg>',
  info:
    '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="M12 16v-4"/><path d="M12 8h.01"/></svg>',
});

export function showToast(message, type = 'info', duration = 3800) {
  const root = ensureToastRoot();
  while (root.children.length >= MAX_TOASTS) {
    root.firstElementChild?.remove();
  }

  const variant = type in TOAST_ICONS ? type : 'info';
  const toast = document.createElement('div');
  toast.className = `toast toast--${variant}`;
  toast.setAttribute('role', variant === 'error' ? 'alert' : 'status');
  if (duration > 0) {
    toast.style.setProperty('--toast-duration', `${duration}ms`);
  }

  toast.innerHTML = `
    <span class="toast__icon" aria-hidden="true">${TOAST_ICONS[variant]}</span>
    <span class="toast__text">${escapeHtml(message)}</span>
    <button type="button" class="toast__close" aria-label="Tutup notifikasi">&times;</button>
    ${duration > 0 ? '<span class="toast__progress" aria-hidden="true"></span>' : ''}
  `;

  let timerId = null;
  let remaining = duration;
  let startedAt = Date.now();
  let removed = false;

  const remove = () => {
    if (removed || !toast.isConnected) return;
    removed = true;
    if (timerId) window.clearTimeout(timerId);
    toast.classList.add('is-leaving');
    toast.classList.remove('is-visible');
    window.setTimeout(() => toast.remove(), 240);
  };

  const startTimer = () => {
    if (duration <= 0 || remaining <= 0) return;
    startedAt = Date.now();
    timerId = window.setTimeout(remove, remaining);
  };

  const pauseTimer = () => {
    if (!timerId) return;
    window.clearTimeout(timerId);
    timerId = null;
    remaining = Math.max(250, remaining - (Date.now() - startedAt));
  };

  toast.querySelector('.toast__close')?.addEventListener('click', remove);
  toast.addEventListener('mouseenter', pauseTimer);
  toast.addEventListener('mouseleave', startTimer);

  root.appendChild(toast);
  window.requestAnimationFrame(() => {
    window.requestAnimationFrame(() => toast.classList.add('is-visible'));
  });

  startTimer();
  return remove;
}

export async function copyToClipboard(text, successMessage = 'Berhasil disalin ke papan klip.') {
  try {
    if (navigator.clipboard && window.isSecureContext) {
      await navigator.clipboard.writeText(text);
    } else {
      const textarea = document.createElement('textarea');
      textarea.value = text;
      textarea.setAttribute('readonly', '');
      textarea.style.position = 'fixed';
      textarea.style.opacity = '0';
      document.body.appendChild(textarea);
      textarea.select();
      document.execCommand('copy');
      textarea.remove();
    }
    showToast(successMessage, 'success', 2600);
    return true;
  } catch {
    showToast('Tidak dapat menyalin teks pada browser ini.', 'error');
    return false;
  }
}

/* =========================================================================
 * Scroll Reveal Staggered (`IntersectionObserver`)
 * ========================================================================= */

let sharedRevealObserver = null;

export function initScrollReveal(root = document) {
  const elements = Array.from(root.querySelectorAll('[data-reveal]:not(.is-revealed)'));
  if (elements.length === 0) return;

  const prefersReduced =
    window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (prefersReduced || typeof IntersectionObserver !== 'function') {
    elements.forEach((el) => el.classList.add('is-revealed'));
    return;
  }

  if (!sharedRevealObserver) {
    document.documentElement.classList.add('js-reveal');
    sharedRevealObserver = new IntersectionObserver(
      (entries) => {
        entries.forEach((entry) => {
          if (entry.isIntersecting) {
            entry.target.classList.add('is-revealed');
            sharedRevealObserver.unobserve(entry.target);
          }
        });
      },
      { threshold: 0.08, rootMargin: '0px 0px -28px 0px' },
    );
  }

  elements.forEach((el) => {
    const rect = el.getBoundingClientRect();
    if (rect.top < window.innerHeight * 0.96 && rect.bottom > 0) {
      window.requestAnimationFrame(() => el.classList.add('is-revealed'));
    } else {
      sharedRevealObserver.observe(el);
    }
  });
}

/* =========================================================================
 * Render Bintang Rating (SVG)
 * ========================================================================= */

export function renderStarsHtml(rating, size = 14) {
  const rounded = Math.round(Number(rating) || 0);
  let html = '';
  for (let i = 1; i <= 5; i += 1) {
    const filled = i <= rounded;
    html += `<svg class="star-icon ${filled ? 'is-filled' : ''}" width="${size}" height="${size}" viewBox="0 0 24 24" fill="${filled ? 'currentColor' : 'none'}" stroke="currentColor" stroke-width="1.8" aria-hidden="true"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/></svg>`;
  }
  return `<span class="stars-row" aria-label="${escapeHtml(rating)} dari 5 bintang">${html}</span>`;
}
