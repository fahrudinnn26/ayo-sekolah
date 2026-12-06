/**
 * Utilitas bersama untuk website pendamping & Portal Web Admin Ayo Sekolah:
 * - Pengelola tema Light / Dark Mode (`localStorage`)
 * - Format tanggal, waktu relatif, ukuran berkas, angka, & jarak (lokal ID)
 * - Normalisasi dokumen Firestore (selaras 100% dengan model Dart)
 * - Sanitasi HTML/URL untuk mencegah XSS
 * - Toast notifikasi & scroll reveal ringan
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
    // Pastikan format YYYY-MM-DD tidak bergeser hari karena zona waktu UTC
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

export function getStageInfo(statusSeleksi) {
  const num = Number(statusSeleksi);
  return PPDB_STAGES.find((s) => s.value === num) || PPDB_STAGES[0];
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

export function normalizeSchool(raw = {}, docId = '') {
  const idSchool = String(raw.idSchool || '').trim() || String(docId || '').trim();
  const kuotaRaw = raw.kuota && typeof raw.kuota === 'object' ? raw.kuota : {};
  const kuota = {};
  for (const jalur of PPDB_JALUR) {
    kuota[jalur] = Math.max(0, parseIntSafe(kuotaRaw[jalur], 0));
  }
  // Pertahankan kunci kuota tambahan jika ada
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

/* =========================================================================
 * Toast Notifikasi
 * ========================================================================= */

function ensureToastRoot() {
  let root = document.getElementById('toast-root');
  if (!root) {
    root = document.createElement('div');
    root.id = 'toast-root';
    root.className = 'toast-root';
    root.setAttribute('aria-live', 'polite');
    root.setAttribute('aria-atomic', 'true');
    document.body.appendChild(root);
  }
  return root;
}

const TOAST_ICONS = Object.freeze({
  success:
    '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"/></svg>',
  error:
    '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="m15 9-6 6"/><path d="m9 9 6 6"/></svg>',
  warning:
    '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><path d="m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3Z"/><path d="M12 9v4"/><path d="M12 17h.01"/></svg>',
  info:
    '<svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="10"/><path d="M12 16v-4"/><path d="M12 8h.01"/></svg>',
});

export function showToast(message, type = 'info', duration = 3800) {
  const root = ensureToastRoot();
  const variant = type in TOAST_ICONS ? type : 'info';
  const toast = document.createElement('div');
  toast.className = `toast toast--${variant}`;
  toast.setAttribute('role', variant === 'error' ? 'alert' : 'status');
  toast.innerHTML = `
    <span class="toast__icon" aria-hidden="true">${TOAST_ICONS[variant]}</span>
    <span class="toast__text">${escapeHtml(message)}</span>
    <button type="button" class="toast__close" aria-label="Tutup notifikasi">&times;</button>
  `;

  const remove = () => {
    if (!toast.isConnected) return;
    toast.classList.add('is-leaving');
    window.setTimeout(() => toast.remove(), 220);
  };

  toast.querySelector('.toast__close')?.addEventListener('click', remove);
  root.appendChild(toast);

  // Trigger transition pada frame berikutnya
  window.requestAnimationFrame(() => toast.classList.add('is-visible'));

  if (duration > 0) {
    window.setTimeout(remove, duration);
  }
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
 * Scroll Reveal Ringan
 * ========================================================================= */

export function initScrollReveal() {
  const elements = Array.from(document.querySelectorAll('[data-reveal]'));
  if (elements.length === 0) return;

  const prefersReduced =
    window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (prefersReduced || typeof IntersectionObserver !== 'function') {
    elements.forEach((el) => el.classList.add('is-revealed'));
    return;
  }

  const observer = new IntersectionObserver(
    (entries) => {
      entries.forEach((entry) => {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-revealed');
          observer.unobserve(entry.target);
        }
      });
    },
    { threshold: 0.08, rootMargin: '0px 0px -32px 0px' },
  );

  elements.forEach((el) => observer.observe(el));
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
