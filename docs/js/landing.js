/**
 * Logika halaman publik Ayo Sekolah (`docs/index.html` — v2.3.1 Upgrade):
 * - Navbar scroll-state + active scroll-spy antar seksi
 * - Mockup interaktif ponsel Android (3 layar: Beranda Zonasi, Cek Peluang 4 Jalur, Detail & Ulasan)
 * - QR Code siap pindai + Modal QR Presentasi layar penuh untuk proyektor
 * - Pita statistik dengan animasi count-up (`animateCountUp` + `IntersectionObserver`)
 * - Sinkronisasi real-time Firestore `schools` & `school_reviews` dengan fallback aman JSON
 * - Peta interaktif Leaflet 3 layer (OSM, Esri Street, Esri Satelit) dengan pin warna per jenjang
 * - Slide-Over Drawer detail sekolah + Lightbox galeri foto asli (navigasi klik & keyboard)
 * - Pusat unduh Android & timeline accordion riwayat versi via GitHub Releases API (anti-404)
 */

import {
  collection,
  getDocs,
  limit,
  onSnapshot,
  query,
} from 'https://www.gstatic.com/firebasejs/13.4.0/firebase-firestore.js';

import {
  buildGitHubReleasesUrl,
  buildGitHubTagUrl,
  COLLECTIONS,
  db,
  GITHUB_CONFIG,
  LAMPUNG_MAP_CENTER,
  LAMPUNG_REGIONS,
  MAP_LAYERS,
  PPDB_JALUR,
  QUERY_LIMITS,
  RELEASE_CATALOG,
} from './firebase-config.js';

import {
  animateCountUp,
  applyTheme,
  buildGoogleMapsDirectionsUrl,
  copyToClipboard,
  escapeHtml,
  formatDateId,
  formatDecimalId,
  formatFileSize,
  formatNumberId,
  formatRelativeTimeId,
  initScrollReveal,
  initTheme,
  jenjangPillClass,
  normalizeReview,
  normalizeSchool,
  renderAvatarHtml,
  renderStarsHtml,
  safeUrl,
  shortKabupaten,
  showToast,
} from './theme.js';

import {
  DEFAULT_HOME_FALLBACK,
  ZONASI_LIMITS,
  evaluasiPeluang4Jalur,
  evaluasiStatusZonasi,
  formatJarak,
  hitungJarakMeter,
} from './advisor.js';

/* =========================================================================
 * State Aplikasi Publik
 * ========================================================================= */

const DEFAULT_HERO_PHOTOS = Object.freeze({
  sman2: 'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496580/ayo_sekolah/schools/jpmvqfufjtncliqwjnfy.webp',
  sman9: 'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521952/ayo_sekolah/schools/rgpymsh02whzzd0octsq.jpg',
  smpn1: 'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496582/ayo_sekolah/schools/bzcpu0iistpzqngfxd8s.webp',
});

const state = {
  schools: [],
  reviews: [],
  reviewsBySchool: new Map(),
  reviewStatsBySchool: new Map(),
  dataSource: 'loading', // 'firestore' | 'fallback'
  statsVisible: false,
  filters: {
    search: '',
    kabupaten: '',
    jenjang: '',
  },
  mobileView: 'map',
  activeLayerKey: 'osm',
  activeSchoolId: null,
  activeGalleryIndex: 0,
  lightboxItems: [],
  lightboxIndex: 0,
  activePhoneTab: 'home', // 'home' | 'advisor' | 'detail'
  currentQrUrl: '',
  currentQrCaption: '',
  currentQrPill: 'Tag v2.3.1-uas · 62,9 MB',
  resolvedRepoSlug: GITHUB_CONFIG.repo,
  githubReleasesByTag: new Map(),
  githubFetchStatus: 'loading', // 'live' | 'empty' | 'error'
  openAccordionTag: GITHUB_CONFIG.latestTag,
  homeLocation: null, // { lat, lng, label, source: 'gps' | 'map' }
  distanceBySchoolId: new Map(),
  advisor: {
    schoolId: 'sch_sman2_bdl',
    userPickedSchool: false,
    rataRataRapor: 88.5,
    isAfirmasi: false,
    isMutasi: false,
  },
};

let mapInstance = null;
let tileLayers = {};
let activeTileLayer = null;
let markersLayer = null;
let homeRadarLayer = null;
let homeMarker = null;
let homeCircleInner = null;
let homeCircleOuter = null;
const markerBySchoolId = new Map();
let openShowreelCinemaFn = null;
let openQrModalFn = null;

/* =========================================================================
 * Inisialisasi
 * ========================================================================= */

document.addEventListener('DOMContentLoaded', () => {
  initTheme();
  initCleanNavigation();
  initScrollReveal();
  initNavbarEffects();
  initMobileNavigation();
  initPhoneShowcase();
  initShowreel();
  initQrPresentationModal();
  initStatRibbonObserver();
  populateKabupatenSelect();
  initExplorerControls();
  initDetailDrawer();
  initLightbox();
  initPublicMap();
  initRadarControls();
  initLiveAdvisor();
  initCommandPalette();

  // Render QR Code & katalog rilis statis seketika (anti-blank)
  const initialLatestTagUrl = buildGitHubTagUrl(GITHUB_CONFIG.latestTag, state.resolvedRepoSlug);
  state.currentQrUrl = initialLatestTagUrl;
  renderHeroQr(initialLatestTagUrl);
  renderReleaseSection();
  bindShaCopyButton();

  // Muat data live secara paralel
  loadInitialData();
  fetchGitHubReleases();
  registerServiceWorker();
  document.documentElement.setAttribute('data-landing-ready', 'true');
});

function registerServiceWorker() {
  if (
    typeof window === 'undefined' ||
    !('serviceWorker' in navigator) ||
    (window.location.protocol !== 'https:' &&
      window.location.hostname !== 'localhost' &&
      window.location.hostname !== '127.0.0.1')
  ) {
    return;
  }
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('./sw.js', { scope: './' }).catch(() => {
      // Abaikan jika browser/mode privat membatasi Service Worker
    });
  });
}

function syncBodyScrollLock() {
  const anyOpen = document.querySelector(
    '.drawer-backdrop.is-open, .modal-backdrop.is-open, .lightbox-backdrop.is-open, .cinema-backdrop.is-open, .cmd-backdrop.is-open',
  );
  document.body.classList.toggle('modal-open', Boolean(anyOpen));
}

/* =========================================================================
 * Pembersihan URL Browser & Gulir Halus Tanpa Hash (#...) / index.html
 * ========================================================================= */

function cleanBrowserUrl() {
  if (
    typeof window === 'undefined' ||
    !window.history ||
    typeof window.history.replaceState !== 'function'
  ) {
    return;
  }
  const { protocol, pathname, search, hash, href } = window.location;
  if (protocol !== 'http:' && protocol !== 'https:') return;

  const hasIndexHtml = /\/index\.html$/i.test(pathname);
  const hasHash = Boolean(hash) || href.includes('#');
  if (!hasIndexHtml && !hasHash) return;

  const cleanPath = hasIndexHtml ? pathname.replace(/\/index\.html$/i, '/') : pathname;
  try {
    window.history.replaceState(null, '', `${cleanPath}${search}`);
  } catch {
    // Abaikan jika browser membatasi replaceState pada origin tertentu
  }
}

function decodeHashTargetId(rawHash) {
  const trimmed = String(rawHash || '').replace(/^#/, '').trim();
  if (!trimmed) return '';
  try {
    return decodeURIComponent(trimmed);
  } catch {
    return trimmed;
  }
}

function scrollToSectionId(sectionId) {
  if (!sectionId) {
    window.scrollTo({ top: 0, behavior: 'smooth' });
    return true;
  }
  const target = document.getElementById(sectionId);
  if (!target) return false;
  target.scrollIntoView({ behavior: 'smooth', block: 'start' });
  return true;
}

function initCleanNavigation() {
  const initialTargetId = decodeHashTargetId(window.location.hash);
  if (initialTargetId) {
    scrollToSectionId(initialTargetId);
  }
  cleanBrowserUrl();

  document.addEventListener('click', (event) => {
    if (event.defaultPrevented) return;
    if (event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) {
      return;
    }

    const anchor = event.target.closest('a[href^="#"]');
    if (!anchor || anchor.getAttribute('target') === '_blank') return;

    const rawHref = anchor.getAttribute('href') || '';
    if (!rawHref.startsWith('#')) return;

    const targetId = decodeHashTargetId(rawHref);
    if (!targetId) {
      event.preventDefault();
      scrollToSectionId('');
      cleanBrowserUrl();
      return;
    }

    if (scrollToSectionId(targetId)) {
      event.preventDefault();
      cleanBrowserUrl();
    }
  });

  window.addEventListener('hashchange', () => {
    const targetId = decodeHashTargetId(window.location.hash);
    if (targetId) scrollToSectionId(targetId);
    cleanBrowserUrl();
  });
}

/* =========================================================================
 * Navbar Scroll Shadow & Scroll-Spy Seksi Aktif
 * ========================================================================= */

function initNavbarEffects() {
  const navbar = document.getElementById('main-navbar');
  const navLinks = Array.from(document.querySelectorAll('.nav-links a[data-nav-section]'));
  const sections = navLinks
    .map((a) => document.getElementById(a.getAttribute('data-nav-section') || ''))
    .filter(Boolean);

  const onScroll = () => {
    if (navbar) {
      navbar.classList.toggle('is-scrolled', window.scrollY > 12);
    }
    const scrollPos = window.scrollY + 140;
    let activeId = '';
    for (const sec of sections) {
      if (sec.offsetTop <= scrollPos) activeId = sec.id;
    }
    navLinks.forEach((a) => {
      a.classList.toggle('is-active', a.getAttribute('data-nav-section') === activeId);
    });
  };

  window.addEventListener('scroll', onScroll, { passive: true });
  onScroll();
}

function initMobileNavigation() {
  const menuBtn = document.getElementById('mobile-menu-btn');
  const drawer = document.getElementById('mobile-drawer');
  if (!menuBtn || !drawer) return;

  const setOpen = (open) => {
    drawer.classList.toggle('is-open', open);
    menuBtn.setAttribute('aria-expanded', String(open));
    menuBtn.setAttribute('aria-label', open ? 'Tutup menu navigasi' : 'Buka menu navigasi');
  };

  menuBtn.addEventListener('click', () => {
    setOpen(!drawer.classList.contains('is-open'));
  });

  drawer.querySelectorAll('[data-drawer-link]').forEach((link) => {
    link.addEventListener('click', () => setOpen(false));
  });

  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && drawer.classList.contains('is-open')) {
      setOpen(false);
    }
  });
}

/* =========================================================================
 * Mockup Interaktif Layar Ponsel Android (3 Tampilan)
 * ========================================================================= */

function initPhoneShowcase() {
  const handlePick = (event) => {
    const btn = event.target.closest('[data-phone-tab]');
    if (!btn) return;
    const tab = btn.getAttribute('data-phone-tab');
    if (tab !== 'home' && tab !== 'advisor' && tab !== 'detail') return;
    if (tab === state.activePhoneTab) return;
    state.activePhoneTab = tab;
    renderPhoneScreen();
  };

  document.getElementById('phone-switcher')?.addEventListener('click', handlePick);
  document.getElementById('phone-bottomnav')?.addEventListener('click', handlePick);
  renderPhoneScreen();
}

function renderPhoneScreen() {
  const body = document.getElementById('phone-screen-body');
  if (!body) return;

  document.querySelectorAll('[data-phone-tab]').forEach((b) => {
    const isActive = b.getAttribute('data-phone-tab') === state.activePhoneTab;
    b.classList.toggle('is-active', isActive);
    if (b.getAttribute('role') === 'tab') {
      b.setAttribute('aria-selected', String(isActive));
    }
  });

  // Ambil data nyata dari Firestore/fallback jika sudah termuat
  const primarySchool = state.schools.find((s) => s.idSchool === 'sch_sman2_bdl') || state.schools[0];
  const secondarySchool = state.schools.find((s) => s.idSchool === 'sch_sman9_bdl') || state.schools[1];
  const tertiarySchool = state.schools.find((s) => s.idSchool === 'sch_smpn1_bdl') || state.schools[2];

  const photo1 = safeUrl(primarySchool?.fotoUtama) || DEFAULT_HERO_PHOTOS.sman2;
  const photo2 = safeUrl(secondarySchool?.fotoUtama) || DEFAULT_HERO_PHOTOS.sman9;
  const photo3 = safeUrl(tertiarySchool?.fotoUtama) || DEFAULT_HERO_PHOTOS.smpn1;
  const name1 = primarySchool?.namaSekolah || 'SMAN 2 Bandar Lampung';
  const name2 = secondarySchool?.namaSekolah || 'SMAN 9 Bandar Lampung';
  const name3 = tertiarySchool?.namaSekolah || 'SMPN 1 Bandar Lampung';
  const kuota1 = primarySchool?.totalKuota || 324;
  const kuota2 = secondarySchool?.totalKuota || 300;
  const kuota3 = tertiarySchool?.totalKuota || 288;
  const pg1 = primarySchool?.passingGrade ? formatDecimalId(primarySchool.passingGrade, 1) : '89,5';
  const stat1 = primarySchool ? state.reviewStatsBySchool.get(primarySchool.idSchool) : null;
  const rating1 = stat1 && stat1.count > 0 ? formatDecimalId(stat1.average, 1) : '4,9';
  const revCount1 = stat1 && stat1.count > 0 ? stat1.count : 12;

  // Replay animasi transisi layar ponsel
  body.style.animation = 'none';
  void body.offsetWidth;
  body.style.animation = '';

  if (state.activePhoneTab === 'home') {
    body.innerHTML = `
      <div class="phone-header">
        <div style="min-width:0;">
          <div class="phone-header__loc">
            <span style="width:5.5px;height:5.5px;border-radius:50%;background:var(--accent-bright);flex-shrink:0;"></span>
            Rumah &bull; Bandar Lampung
          </div>
          <div class="phone-header__title">Sekolah Terdekat</div>
        </div>
        <img src="assets/app_icon.png" alt="" class="phone-header__logo">
      </div>

      <div class="phone-search-pill">
        <svg width="10" height="10" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" style="flex-shrink:0;"><circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/></svg>
        <span style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">Cari sekolah negeri Lampung…</span>
      </div>

      <div class="phone-chips-row">
        <span class="phone-chip phone-chip--active">Semua (24)</span>
        <span class="phone-chip">SMA</span>
        <span class="phone-chip">SMP</span>
        <span class="phone-chip">SMK</span>
      </div>

      <div class="phone-school-card">
        <div class="phone-school-card__media">
          <img src="${escapeHtml(photo1)}" alt="${escapeHtml(name1)}">
          <span class="phone-school-card__badge tabular">520 m &middot; Sangat Dekat</span>
        </div>
        <div class="phone-school-card__info">
          <div class="phone-school-card__name">${escapeHtml(name1)}</div>
          <div class="phone-school-card__meta tabular">
            <span style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">SMA &middot; Akred. A &middot; ${formatNumberId(kuota1)} kursi</span>
            <span style="color:var(--amber-star);font-weight:800;flex-shrink:0;">★ ${escapeHtml(rating1)}</span>
          </div>
        </div>
      </div>

      <div class="phone-mini-row">
        <img src="${escapeHtml(photo2)}" alt="${escapeHtml(name2)}">
        <div style="min-width:0;flex:1;">
          <div class="phone-school-card__name" style="font-size:9.2px;">${escapeHtml(name2)}</div>
          <div class="phone-mini-row__sub tabular">1,12 km &middot; Cukup Dekat &middot; ${formatNumberId(kuota2)} kursi</div>
        </div>
      </div>

      <div class="phone-mini-row phone-mini-row--extra">
        <img src="${escapeHtml(photo3)}" alt="${escapeHtml(name3)}">
        <div style="min-width:0;flex:1;">
          <div class="phone-school-card__name" style="font-size:9.2px;">${escapeHtml(name3)}</div>
          <div class="phone-mini-row__sub tabular">1,45 km &middot; Zona Inti &middot; ${formatNumberId(kuota3)} kursi</div>
        </div>
      </div>
    `;
  } else if (state.activePhoneTab === 'advisor') {
    body.innerHTML = `
      <div class="phone-header">
        <div style="min-width:0;flex:1;">
          <div class="phone-header__loc">Cek Peluang Masuk</div>
          <div class="phone-header__title" style="white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${escapeHtml(name1)}</div>
        </div>
        <span class="phone-chip" style="background:var(--sky-soft);border-color:var(--sky-border);color:var(--sky);flex-shrink:0;">Rapor 89,8</span>
      </div>

      <div class="phone-advisor-hero tabular">
        <div style="min-width:0;">
          <div style="font-size:7.6px;font-weight:750;text-transform:uppercase;color:var(--accent-ink);">Paling Cocok</div>
          <div style="font-size:12.5px;font-weight:800;color:var(--text);margin-top:1px;">Jalur Zonasi</div>
          <div style="font-size:8px;color:var(--text-secondary);margin-top:1px;">Jarak 520 m &bull; Peluang Tinggi</div>
        </div>
        <div class="phone-advisor-pct">91%</div>
      </div>

      <div style="font-size:8.5px;font-weight:750;color:var(--text-muted);margin-top:2px;">Perkiraan 4 Jalur</div>

      <div class="phone-pathway-card tabular">
        <div class="phone-pathway-top"><span>Zonasi (50%)</span><span style="color:var(--accent-ink);">91%</span></div>
        <div class="phone-track"><div class="phone-fill" style="width:91%;"></div></div>
      </div>

      <div class="phone-pathway-card tabular">
        <div class="phone-pathway-top"><span>Prestasi (30%)</span><span style="color:var(--sky);">86%</span></div>
        <div class="phone-track"><div class="phone-fill" style="width:86%;background:linear-gradient(90deg,#0284C7,#38BDF8);"></div></div>
      </div>

      <div class="phone-pathway-card tabular">
        <div class="phone-pathway-top"><span>Afirmasi (~15%)</span><span style="color:var(--amber);">79%</span></div>
        <div class="phone-track"><div class="phone-fill" style="width:79%;background:linear-gradient(90deg,#D97706,#FBBF24);"></div></div>
      </div>

      <div class="phone-pathway-card tabular">
        <div class="phone-pathway-top"><span>Mutasi (~5%)</span><span style="color:var(--violet);">73%</span></div>
        <div class="phone-track"><div class="phone-fill" style="width:73%;background:linear-gradient(90deg,#7C3AED,#A78BFA);"></div></div>
      </div>

      <div style="font-size:7.4px;color:var(--text-muted);text-align:center;margin-top:auto;">
        Perkiraan latihan &bull; Bukan hasil resmi
      </div>
    `;
  } else {
    const latestRev = state.reviews[0];
    const revAuthor = latestRev?.authorName || 'Alya Putri';
    const revStatus = latestRev?.reviewerStatus || 'Alumni / Siswa';
    const revBadge = latestRev
      ? (latestRev.authorRole === 'admin' ? 'Operator Terverifikasi' : `Lv. ${latestRev.authorLevel} · ${latestRev.authorBadgeTitle}`)
      : 'Lv. 3 · Pejuang PPDB';
    const revText = latestRev?.komentar || 'Gedung terawat, lab lengkap, dan info posko PPDB jelas.';
    const revStars = latestRev?.rating || 5;

    body.innerHTML = `
      <div class="phone-school-card">
        <div class="phone-school-card__media" style="aspect-ratio:16/8.6;">
          <img src="${escapeHtml(photo1)}" alt="${escapeHtml(name1)}">
          <span class="phone-school-card__badge">Foto Asli Terverifikasi</span>
        </div>
        <div class="phone-school-card__info">
          <div class="phone-school-card__name">${escapeHtml(name1)}</div>
          <div class="phone-mini-row__sub">NPSN ${escapeHtml(primarySchool?.npsn || '10807063')} &middot; Bandar Lampung</div>
        </div>
      </div>

      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:5px;text-align:center;" class="tabular">
        <div class="phone-pathway-card" style="padding:5px 3px;">
          <span style="font-size:6.8px;color:var(--text-muted);">AKRED.</span>
          <strong style="font-size:11px;">${escapeHtml(primarySchool?.akreditasi || 'A')}</strong>
        </div>
        <div class="phone-pathway-card" style="padding:5px 3px;">
          <span style="font-size:6.8px;color:var(--text-muted);">P. GRADE</span>
          <strong style="font-size:11px;">${escapeHtml(pg1)}</strong>
        </div>
        <div class="phone-pathway-card" style="padding:5px 3px;">
          <span style="font-size:6.8px;color:var(--text-muted);">KUOTA</span>
          <strong style="font-size:11px;">${formatNumberId(kuota1)}</strong>
        </div>
      </div>

      <div class="phone-pathway-card tabular" style="flex-direction:row;align-items:center;gap:8px;padding:7px 9px;">
        <div style="text-align:center;min-width:38px;">
          <div style="font-size:16px;font-weight:800;line-height:1;">${escapeHtml(rating1)}</div>
          <div style="font-size:7px;color:var(--amber-star);">★★★★★</div>
          <div style="font-size:6.6px;color:var(--text-muted);">${formatNumberId(revCount1)} ulasan</div>
        </div>
        <div style="flex:1;display:flex;flex-direction:column;gap:3px;">
          <div class="phone-track"><div class="phone-fill" style="width:82%;background:#F59E0B;"></div></div>
          <div class="phone-track"><div class="phone-fill" style="width:14%;background:#F59E0B;"></div></div>
          <div class="phone-track"><div class="phone-fill" style="width:4%;background:#F59E0B;"></div></div>
        </div>
      </div>

      <div class="phone-pathway-card" style="padding:7px 9px;">
        <div style="display:flex;align-items:center;justify-content:space-between;gap:5px;">
          <span style="font-size:8.6px;font-weight:800;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${escapeHtml(revAuthor)}</span>
          <span style="font-size:7.6px;color:var(--amber-star);flex-shrink:0;">${'★'.repeat(revStars)}</span>
        </div>
        <div style="font-size:7px;color:var(--accent-ink);font-weight:700;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${escapeHtml(revStatus)} &middot; ${escapeHtml(revBadge)}</div>
        <p style="margin:2px 0 0;font-size:7.8px;line-height:1.38;color:var(--text-secondary);display:-webkit-box;-webkit-line-clamp:3;-webkit-box-orient:vertical;overflow:hidden;">
          "${escapeHtml(revText)}"
        </p>
      </div>
    `;
  }
}

/* =========================================================================
 * Video Showreel (Auto-play Bisu via IntersectionObserver + Cinema Modal)
 * ========================================================================= */

function initShowreel() {
  const stage = document.getElementById('showreel-stage');
  const previewVideo = document.getElementById('showreel-preview-video');
  const previewStateLabel = document.getElementById('showreel-preview-state');
  const heroWatchBtn = document.getElementById('hero-watch-video-btn');
  const openBtn = document.getElementById('open-cinema-modal-btn');
  const modal = document.getElementById('video-cinema-modal');
  const cinemaVideo = document.getElementById('showreel-cinema-video');
  const closeBtn = document.getElementById('close-cinema-modal-btn');

  if (!modal || !cinemaVideo) return;

  const prefersReduced = () =>
    Boolean(window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches);

  let previewInView = false;
  let cinemaOpen = false;
  let lastTriggerEl = null;

  const syncPreviewPlayback = () => {
    if (!previewVideo) return;
    if (previewInView && !cinemaOpen && !document.hidden && !prefersReduced()) {
      previewVideo.muted = true;
      const playPromise = previewVideo.play();
      if (playPromise && typeof playPromise.then === 'function') {
        playPromise
          .then(() => {
            if (previewStateLabel) previewStateLabel.textContent = 'Pratinjau bisu';
          })
          .catch(() => {
            if (previewStateLabel) previewStateLabel.textContent = 'Siap diputar';
          });
      }
    } else if (!previewVideo.paused) {
      previewVideo.pause();
    }
  };

  if (previewVideo && typeof IntersectionObserver === 'function') {
    const observer = new IntersectionObserver(
      (entries) => {
        previewInView = entries.some((entry) => entry.isIntersecting);
        syncPreviewPlayback();
      },
      { threshold: 0.35 },
    );
    observer.observe(previewVideo);
  }

  document.addEventListener('visibilitychange', () => {
    if (document.hidden && previewVideo && !previewVideo.paused) {
      previewVideo.pause();
    } else {
      syncPreviewPlayback();
    }
  });

  const openCinema = (triggerEl = null) => {
    if (cinemaOpen) return;
    cinemaOpen = true;
    lastTriggerEl = triggerEl || document.activeElement;

    if (previewVideo && !previewVideo.paused) {
      previewVideo.pause();
    }

    modal.hidden = false;
    window.requestAnimationFrame(() => {
      modal.classList.add('is-open');
      syncBodyScrollLock();
      closeBtn?.focus({ preventScroll: true });
    });

    try {
      cinemaVideo.muted = false;
      cinemaVideo.volume = 1;
      if (cinemaVideo.ended) cinemaVideo.currentTime = 0;
      const playPromise = cinemaVideo.play();
      if (playPromise && typeof playPromise.catch === 'function') {
        playPromise.catch(() => {
          // Jika kebijakan autoplay bersuara diblokir, pengguna dapat klik play di kontrol video
        });
      }
    } catch {
      // Abaikan error media non-fatal
    }
  };

  const closeCinema = () => {
    if (!cinemaOpen && modal.hidden) return;
    cinemaOpen = false;

    // Hentikan & bisukan video seketika agar audio tidak pernah bocor
    try {
      cinemaVideo.pause();
      cinemaVideo.muted = true;
    } catch {
      // Abaikan
    }

    modal.classList.remove('is-open');
    syncBodyScrollLock();

    window.setTimeout(() => {
      if (!cinemaOpen && !modal.classList.contains('is-open')) {
        modal.hidden = true;
      }
    }, 230);

    if (lastTriggerEl && typeof lastTriggerEl.focus === 'function') {
      lastTriggerEl.focus({ preventScroll: true });
    }
    lastTriggerEl = null;

    syncPreviewPlayback();
  };

  openShowreelCinemaFn = openCinema;
  heroWatchBtn?.addEventListener('click', () => openCinema(heroWatchBtn));
  openBtn?.addEventListener('click', (event) => {
    event.stopPropagation();
    openCinema(openBtn);
  });

  stage?.addEventListener('click', () => openCinema(stage));
  stage?.addEventListener('keydown', (event) => {
    if (event.key === 'Enter' || event.key === ' ') {
      event.preventDefault();
      openCinema(stage);
    }
  });

  modal.addEventListener('click', (event) => {
    if (event.target === modal || event.target.closest('[data-close-cinema-modal]')) {
      closeCinema();
    }
  });

  document.addEventListener('keydown', (event) => {
    if (
      event.key === 'Escape' &&
      !modal.hidden &&
      document.getElementById('cmd-palette-modal')?.hidden
    ) {
      closeCinema();
    }
  });
}

/* =========================================================================
 * QR Code Cepat & Modal QR Layar Penuh (Mode Presentasi Proyektor)
 * ========================================================================= */

function renderQrInto(container, targetUrl, size) {
  if (!container) return;
  container.innerHTML = '';
  const safeTarget = safeUrl(targetUrl) || buildGitHubReleasesUrl(state.resolvedRepoSlug);

  if (typeof window.QRCode === 'function') {
    try {
      // eslint-disable-next-line no-new
      new window.QRCode(container, {
        text: safeTarget,
        width: size,
        height: size,
        colorDark: '#09090B',
        colorLight: '#FFFFFF',
        correctLevel: window.QRCode.CorrectLevel.M,
      });
      return;
    } catch {
      // Lanjut ke fallback tautan
    }
  }

  container.innerHTML = `
    <a href="${escapeHtml(safeTarget)}" target="_blank" rel="noopener" style="font-size:12px;font-weight:750;color:#065F46;text-align:center;line-height:1.35;">
      Buka Rilis<br>v2.3.1
    </a>
  `;
}

function renderHeroQr(targetUrl) {
  state.currentQrUrl = safeUrl(targetUrl) || buildGitHubReleasesUrl(state.resolvedRepoSlug);
  renderQrInto(document.getElementById('hero-qr'), state.currentQrUrl, 160);
}

function initQrPresentationModal() {
  const modal = document.getElementById('qr-present-modal');
  const open = () => {
    if (!modal) return;
    renderQrInto(document.getElementById('qr-present-frame'), state.currentQrUrl, 320);

    const pill = document.getElementById('qr-present-pill');
    const caption = document.getElementById('qr-present-caption');
    const urlText = document.getElementById('qr-present-url');
    const openBtn = document.getElementById('qr-present-open-btn');

    if (pill) pill.textContent = state.currentQrPill;
    if (caption) {
      caption.textContent =
        state.currentQrCaption ||
        'Arahkan kamera HP Android ke kode QR untuk mengunduh Ayo Sekolah v2.3.1.';
    }
    if (urlText) {
      urlText.textContent = state.currentQrUrl;
      urlText.title = state.currentQrUrl;
    }
    if (openBtn) openBtn.href = state.currentQrUrl;

    modal.hidden = false;
    window.requestAnimationFrame(() => {
      modal.classList.add('is-open');
      syncBodyScrollLock();
    });
  };

  const close = () => {
    if (!modal) return;
    modal.classList.remove('is-open');
    syncBodyScrollLock();
    window.setTimeout(() => {
      if (!modal.classList.contains('is-open')) modal.hidden = true;
    }, 240);
  };

  openQrModalFn = open;
  document.getElementById('hero-qr-trigger')?.addEventListener('click', open);
  document.getElementById('open-qr-modal-btn')?.addEventListener('click', open);
  document.getElementById('latest-qr-btn')?.addEventListener('click', open);

  document.getElementById('copy-qr-url-btn')?.addEventListener('click', () => {
    copyToClipboard(state.currentQrUrl, 'Tautan unduhan v2.3.1 berhasil disalin.');
  });

  modal?.addEventListener('click', (event) => {
    if (event.target === modal || event.target.closest('[data-close-qr-modal]')) {
      close();
    }
  });

  document.addEventListener('keydown', (event) => {
    if (
      event.key === 'Escape' &&
      modal &&
      !modal.hidden &&
      document.getElementById('cmd-palette-modal')?.hidden
    ) {
      close();
    }
  });
}

/* =========================================================================
 * Pita Statistik Count-Up Observer
 * ========================================================================= */

function initStatRibbonObserver() {
  const el = document.getElementById('stat-ribbon-grid');
  if (!el) return;

  const trigger = () => {
    if (state.statsVisible) return;
    state.statsVisible = true;
    updateRibbonStats({ fromZero: true });
  };

  if (typeof IntersectionObserver !== 'function') {
    trigger();
    return;
  }

  const obs = new IntersectionObserver(
    (entries) => {
      if (entries.some((e) => e.isIntersecting)) {
        trigger();
        obs.disconnect();
      }
    },
    { threshold: 0.2 },
  );
  obs.observe(el);
}

function updateRibbonStats({ fromZero = false } = {}) {
  const schoolsCount = state.schools.length || 24;
  const uniqueRegions = new Set(
    state.schools.map((s) => s.kabupaten.trim().toLowerCase()).filter(Boolean),
  );
  const regionCount = uniqueRegions.size || 15;
  const totalGalleryPhotos = state.schools.reduce((sum, school) => {
    if (school.galeriFasilitas.length > 0) return sum + school.galeriFasilitas.length;
    return sum + (school.fotoUtama ? 1 : 0);
  }, 0);
  const photoCount = totalGalleryPhotos || 79;

  const opts = fromZero ? { from: 0, duration: 920 } : { duration: 700 };

  animateCountUp(document.getElementById('stat-schools'), schoolsCount, opts);
  animateCountUp(document.getElementById('stat-regions'), regionCount, opts);
  animateCountUp(document.getElementById('stat-photos'), photoCount, { ...opts, suffix: '+' });
  if (fromZero) {
    animateCountUp(document.getElementById('stat-tests'), 165, { from: 0, duration: 980 });
  }

  const subEl = document.getElementById('stat-reviews-sub');
  if (subEl) {
    subEl.textContent = state.reviews.length > 0
      ? `18 suite · ${formatNumberId(state.reviews.length)} ulasan live`
      : '18 suite · 0 error';
  }
}

/* =========================================================================
 * Pemuatan Data Sekolah & Ulasan (Firestore Live + Fallback JSON)
 * ========================================================================= */

async function loadFallbackSchools() {
  try {
    const response = await fetch('./data/schools-fallback.json', { cache: 'no-cache' });
    if (!response.ok) throw new Error(`HTTP ${response.status}`);
    const data = await response.json();
    if (Array.isArray(data)) {
      return data.map((item) => normalizeSchool(item, item.idSchool));
    }
  } catch (err) {
    console.warn('Gagal memuat schools-fallback.json:', err);
  }
  return [];
}

function setDataSourceBadge(mode) {
  state.dataSource = mode;
  const label = document.getElementById('data-source-label');
  const dot = document.querySelector('#data-source-pill .status-dot');
  const pill = document.getElementById('data-source-pill');
  if (!label || !dot) return;

  if (mode === 'firestore') {
    label.textContent = 'Data langsung Firestore';
    dot.classList.remove('status-dot--amber');
    pill?.classList.add('pill--accent');
  } else if (mode === 'fallback') {
    label.textContent = 'Data lokal (24 sekolah)';
    dot.classList.add('status-dot--amber');
    pill?.classList.remove('pill--accent');
  } else {
    label.textContent = 'Memuat data…';
    dot.classList.add('status-dot--amber');
  }
}

async function loadInitialData() {
  let resolvedFromCloud = false;
  const fallbackTimer = window.setTimeout(async () => {
    if (resolvedFromCloud || state.schools.length > 0) return;
    const fallback = await loadFallbackSchools();
    if (!resolvedFromCloud && fallback.length > 0) {
      applySchoolsData(fallback, 'fallback');
    }
  }, 2400);

  try {
    const schoolsQuery = query(
      collection(db, COLLECTIONS.schools),
      limit(QUERY_LIMITS.schools),
    );

    onSnapshot(
      schoolsQuery,
      async (snapshot) => {
        window.clearTimeout(fallbackTimer);
        if (snapshot.empty) {
          const fallback = await loadFallbackSchools();
          if (fallback.length > 0) applySchoolsData(fallback, 'fallback');
          return;
        }
        resolvedFromCloud = true;
        const docs = snapshot.docs.map((docSnap) => normalizeSchool(docSnap.data(), docSnap.id));
        applySchoolsData(docs, 'firestore');
      },
      async (error) => {
        window.clearTimeout(fallbackTimer);
        console.warn('Akses live Firestore `schools` gagal, beralih ke fallback:', error);
        if (state.schools.length === 0) {
          const fallback = await loadFallbackSchools();
          applySchoolsData(fallback, 'fallback');
        } else {
          setDataSourceBadge('fallback');
        }
      },
    );
  } catch (error) {
    window.clearTimeout(fallbackTimer);
    console.warn('Inisialisasi listener `schools` gagal:', error);
    const fallback = await loadFallbackSchools();
    applySchoolsData(fallback, 'fallback');
  }

  try {
    const reviewsQuery = query(
      collection(db, COLLECTIONS.reviews),
      limit(QUERY_LIMITS.reviews),
    );
    onSnapshot(
      reviewsQuery,
      (snapshot) => {
        const list = snapshot.docs
          .map((docSnap) => normalizeReview(docSnap.data(), docSnap.id))
          .sort((a, b) => b.updatedAt.getTime() - a.updatedAt.getTime());
        applyReviewsData(list);
      },
      async () => {
        try {
          const snap = await getDocs(reviewsQuery);
          const list = snap.docs
            .map((docSnap) => normalizeReview(docSnap.data(), docSnap.id))
            .sort((a, b) => b.updatedAt.getTime() - a.updatedAt.getTime());
          applyReviewsData(list);
        } catch {
          applyReviewsData([]);
        }
      },
    );
  } catch {
    applyReviewsData([]);
  }
}

function applySchoolsData(schools, sourceMode) {
  const regionOrder = new Map(LAMPUNG_REGIONS.map((r, idx) => [r.nama.toLowerCase(), idx]));
  state.schools = [...schools].sort((a, b) => {
    const ra = regionOrder.has(a.kabupaten.toLowerCase()) ? regionOrder.get(a.kabupaten.toLowerCase()) : 99;
    const rb = regionOrder.has(b.kabupaten.toLowerCase()) ? regionOrder.get(b.kabupaten.toLowerCase()) : 99;
    if (ra !== rb) return ra - rb;
    return a.namaSekolah.localeCompare(b.namaSekolah, 'id');
  });

  setDataSourceBadge(sourceMode);
  recomputeSchoolDistances();
  if (state.statsVisible) updateRibbonStats();
  renderPhoneScreen();
  renderExplorer({ fitMap: !state.homeLocation });
  populateAdvisorSchoolSelect();
  renderLiveAdvisor({ animate: false });
  if (!document.getElementById('cmd-palette-modal')?.hidden) {
    document.getElementById('cmd-palette-input')?.dispatchEvent(new Event('input'));
  }

  if (state.activeSchoolId) {
    const current = state.schools.find((s) => s.idSchool === state.activeSchoolId);
    if (current) renderSchoolDetailDrawer(current, false);
  }
}

function applyReviewsData(reviews) {
  state.reviews = reviews;
  const bySchool = new Map();
  const stats = new Map();

  for (const rev of reviews) {
    if (!rev.idSchool) continue;
    if (!bySchool.has(rev.idSchool)) bySchool.set(rev.idSchool, []);
    bySchool.get(rev.idSchool).push(rev);
  }

  for (const [idSchool, list] of bySchool.entries()) {
    const sum = list.reduce((acc, item) => acc + item.rating, 0);
    const dist = { 5: 0, 4: 0, 3: 0, 2: 0, 1: 0 };
    for (const item of list) {
      dist[item.rating] = (dist[item.rating] || 0) + 1;
    }
    stats.set(idSchool, {
      count: list.length,
      average: list.length > 0 ? sum / list.length : 0,
      dist,
    });
  }

  state.reviewsBySchool = bySchool;
  state.reviewStatsBySchool = stats;

  if (state.statsVisible) updateRibbonStats();
  renderPhoneScreen();
  if (state.schools.length > 0) {
    renderSchoolCards(getFilteredSchools());
  }
  if (state.activeSchoolId) {
    const current = state.schools.find((s) => s.idSchool === state.activeSchoolId);
    if (current) renderSchoolDetailDrawer(current, false);
  }
}

/* =========================================================================
 * Peta Interaktif Leaflet.js (3 Layer Gratis Tanpa API Key)
 * ========================================================================= */

function initPublicMap() {
  const mapEl = document.getElementById('public-map');
  if (!mapEl || typeof window.L === 'undefined') return;

  mapInstance = window.L.map(mapEl, {
    center: [LAMPUNG_MAP_CENTER.lat, LAMPUNG_MAP_CENTER.lng],
    zoom: LAMPUNG_MAP_CENTER.zoom,
    scrollWheelZoom: false,
    zoomControl: true,
  });

  mapInstance.on('click', (event) => {
    mapInstance.scrollWheelZoom.enable();
    const targetEl = event.originalEvent?.target;
    if (
      targetEl &&
      typeof targetEl.closest === 'function' &&
      (targetEl.closest('.leaflet-popup') || targetEl.closest('.leaflet-control'))
    ) {
      return;
    }
    if (event.latlng) {
      setHomeLocation(
        {
          lat: event.latlng.lat,
          lng: event.latlng.lng,
          label: 'Pin pilihan di peta',
          source: 'map',
        },
        { panToRadius: false, announce: false },
      );
    }
  });
  mapEl.addEventListener('mouseleave', () => mapInstance.scrollWheelZoom.disable());

  tileLayers = {};
  for (const [key, cfg] of Object.entries(MAP_LAYERS)) {
    tileLayers[key] = window.L.tileLayer(cfg.url, {
      attribution: cfg.attribution,
      maxZoom: cfg.maxZoom,
    });
  }

  activeTileLayer = tileLayers.osm;
  activeTileLayer.addTo(mapInstance);
  homeRadarLayer = window.L.layerGroup().addTo(mapInstance);
  markersLayer = window.L.layerGroup().addTo(mapInstance);

  document.getElementById('public-map-layers')?.addEventListener('click', (event) => {
    const btn = event.target.closest('[data-layer]');
    if (!btn) return;
    const key = btn.getAttribute('data-layer');
    if (!key || !tileLayers[key] || key === state.activeLayerKey) return;

    if (activeTileLayer) mapInstance.removeLayer(activeTileLayer);
    activeTileLayer = tileLayers[key];
    activeTileLayer.addTo(mapInstance);
    state.activeLayerKey = key;

    document.querySelectorAll('#public-map-layers [data-layer]').forEach((item) => {
      const active = item.getAttribute('data-layer') === key;
      item.classList.toggle('is-active', active);
      item.setAttribute('aria-pressed', String(active));
    });
  });

  mapEl.addEventListener('click', (event) => {
    const detailBtn = event.target.closest('[data-popup-school-id]');
    if (detailBtn) {
      const id = detailBtn.getAttribute('data-popup-school-id');
      const school = state.schools.find((s) => s.idSchool === id);
      if (school) openSchoolDetailDrawer(school);
      return;
    }
    const advisorBtn = event.target.closest('[data-popup-advisor-id]');
    if (advisorBtn) {
      const id = advisorBtn.getAttribute('data-popup-advisor-id');
      if (id) jumpToAdvisorForSchool(id);
    }
  });

  document.getElementById('recenter-map-btn')?.addEventListener('click', () => {
    fitMapToSchools(getFilteredSchools());
  });

  document.getElementById('focus-home-btn')?.addEventListener('click', () => {
    focusMapOnHomeRadius();
  });
}

/* =========================================================================
 * Radar Zonasi Interaktif (GPS + Klik Peta + Pin Draggable + Radius 800m/1500m)
 * ========================================================================= */

function initRadarControls() {
  const gpsBtn = document.getElementById('btn-use-gps');
  const gpsLabel = document.getElementById('btn-use-gps-label');
  const clearBtn = document.getElementById('btn-clear-home');

  gpsBtn?.addEventListener('click', () => {
    if (!('geolocation' in navigator) || typeof navigator.geolocation.getCurrentPosition !== 'function') {
      setRadarStatusMessage(
        'Browser ini tidak mendukung GPS. Klik langsung titik rumah Anda di peta untuk mengukur jarak.',
        'warn',
      );
      showToast('GPS tidak tersedia di browser ini. Klik peta untuk meletakkan pin rumah.', 'warning');
      return;
    }

    gpsBtn.disabled = true;
    if (gpsLabel) gpsLabel.textContent = 'Mencari lokasi GPS…';

    navigator.geolocation.getCurrentPosition(
      (position) => {
        gpsBtn.disabled = false;
        if (gpsLabel) gpsLabel.textContent = 'Pakai Lokasi Saya (GPS)';
        const { latitude, longitude } = position.coords;
        setHomeLocation(
          {
            lat: latitude,
            lng: longitude,
            label: 'Lokasi GPS Anda',
            source: 'gps',
          },
          { panToRadius: true, announce: true },
        );
      },
      (error) => {
        gpsBtn.disabled = false;
        if (gpsLabel) gpsLabel.textContent = 'Pakai Lokasi Saya (GPS)';
        let friendlyMsg = 'Izin lokasi ditolak. Klik langsung titik rumah Anda di peta untuk mengukur jarak.';
        if (error && error.code === 2) {
          friendlyMsg = 'Sinyal lokasi tidak tersedia. Klik langsung titik rumah Anda di peta.';
        } else if (error && error.code === 3) {
          friendlyMsg = 'Pencarian GPS melewati batas waktu. Klik langsung titik rumah Anda di peta.';
        }
        setRadarStatusMessage(friendlyMsg, 'warn');
        showToast(friendlyMsg, 'warning', 4500);
      },
      { enableHighAccuracy: true, timeout: 10000, maximumAge: 60000 },
    );
  });

  clearBtn?.addEventListener('click', () => {
    clearHomeLocation();
  });
}

function setRadarStatusMessage(htmlOrText, mode = 'default', isHtml = false) {
  const statusEl = document.getElementById('radar-home-status');
  if (!statusEl) return;
  statusEl.classList.remove('is-active', 'is-warn');
  if (mode === 'active') statusEl.classList.add('is-active');
  else if (mode === 'warn') statusEl.classList.add('is-warn');
  if (isHtml) statusEl.innerHTML = htmlOrText;
  else statusEl.textContent = htmlOrText;
}

function recomputeSchoolDistances() {
  state.distanceBySchoolId.clear();
  if (!state.homeLocation) return;

  const { lat, lng } = state.homeLocation;
  for (const school of state.schools) {
    if (!Number.isFinite(school.latitude) || !Number.isFinite(school.longitude)) continue;
    if (school.latitude === 0 && school.longitude === 0) continue;
    const meters = hitungJarakMeter(lat, lng, school.latitude, school.longitude);
    state.distanceBySchoolId.set(school.idSchool, {
      meters,
      formatted: formatJarak(meters),
      status: evaluasiStatusZonasi(meters),
    });
  }
}

function renderHomeRadarOnMap() {
  if (!mapInstance || !homeRadarLayer || typeof window.L === 'undefined') return;
  homeRadarLayer.clearLayers();
  homeMarker = null;
  homeCircleInner = null;
  homeCircleOuter = null;

  if (!state.homeLocation) return;
  const latLng = [state.homeLocation.lat, state.homeLocation.lng];

  // Lingkaran luar 1.500 m (Amber — Cukup Dekat)
  homeCircleOuter = window.L.circle(latLng, {
    radius: ZONASI_LIMITS.waspadaMeter,
    color: '#F59E0B',
    weight: 1.8,
    dashArray: '6 5',
    fillColor: '#F59E0B',
    fillOpacity: 0.08,
    interactive: false,
  }).addTo(homeRadarLayer);

  // Lingkaran dalam 800 m (Deep Emerald — Sangat Dekat)
  homeCircleInner = window.L.circle(latLng, {
    radius: ZONASI_LIMITS.sangatAmanMeter,
    color: '#10B981',
    weight: 2,
    dashArray: '6 5',
    fillColor: '#10B981',
    fillOpacity: 0.14,
    interactive: false,
  }).addTo(homeRadarLayer);

  const homeIcon = window.L.divIcon({
    className: '',
    html: `
      <div class="home-pin-wrap" title="Titik Rumah (geser untuk memindahkan)">
        <span class="home-pin-label">Titik Rumah</span>
        <span class="home-pin-pulse"></span>
        <span class="home-pin-core">
          <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
            <path d="m3 9 9-7 9 7v11a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2z"/>
            <polyline points="9 22 9 12 15 12 15 22"/>
          </svg>
        </span>
      </div>
    `,
    iconSize: [40, 40],
    iconAnchor: [20, 20],
  });

  homeMarker = window.L.marker(latLng, {
    icon: homeIcon,
    draggable: true,
    zIndexOffset: 900,
  }).addTo(homeRadarLayer);

  homeMarker.on('drag', (evt) => {
    const pos = evt.target.getLatLng();
    homeCircleInner?.setLatLng(pos);
    homeCircleOuter?.setLatLng(pos);
  });

  homeMarker.on('dragend', (evt) => {
    const pos = evt.target.getLatLng();
    setHomeLocation(
      {
        lat: pos.lat,
        lng: pos.lng,
        label: 'Pin rumah digeser',
        source: 'map',
      },
      { panToRadius: false, announce: false, skipRadarRedraw: true },
    );
  });
}

function focusMapOnHomeRadius() {
  if (!mapInstance || !state.homeLocation) return;
  if (homeCircleOuter && typeof homeCircleOuter.getBounds === 'function') {
    mapInstance.fitBounds(homeCircleOuter.getBounds(), { padding: [36, 36], maxZoom: 15, animate: true });
  } else {
    mapInstance.setView([state.homeLocation.lat, state.homeLocation.lng], 14, { animate: true });
  }
}

function setHomeLocation(loc, { panToRadius = false, announce = false, skipRadarRedraw = false } = {}) {
  const lat = Number(loc?.lat);
  const lng = Number(loc?.lng);
  if (!Number.isFinite(lat) || !Number.isFinite(lng)) return;

  state.homeLocation = {
    lat,
    lng,
    label: loc.label || 'Pin rumah',
    source: loc.source === 'gps' ? 'gps' : 'map',
  };

  if (!skipRadarRedraw) {
    renderHomeRadarOnMap();
  }
  recomputeSchoolDistances();

  // Jika pengguna belum memilih sekolah tertentu di kalkulator, arahkan ke sekolah terdekat
  if (!state.advisor.userPickedSchool && state.schools.length > 0) {
    const nearest = [...state.schools].sort((a, b) => {
      const da = state.distanceBySchoolId.get(a.idSchool)?.meters ?? Number.POSITIVE_INFINITY;
      const db = state.distanceBySchoolId.get(b.idSchool)?.meters ?? Number.POSITIVE_INFINITY;
      return da - db;
    })[0];
    if (nearest) state.advisor.schoolId = nearest.idSchool;
  }

  const coordShort = `${lat.toFixed(4)}, ${lng.toFixed(4)}`;
  setRadarStatusMessage(
    `${escapeHtml(state.homeLocation.label)} (<span class="mono tabular">${escapeHtml(coordShort)}</span>) aktif &middot; Geser pin untuk pindah.`,
    'active',
    true,
  );
  document.getElementById('btn-clear-home')?.classList.remove('hidden');
  document.getElementById('focus-home-btn')?.classList.remove('hidden');

  renderExplorer({ fitMap: false });
  populateAdvisorSchoolSelect();
  renderLiveAdvisor({ animate: true });

  if (state.activeSchoolId) {
    const current = state.schools.find((s) => s.idSchool === state.activeSchoolId);
    if (current) renderSchoolDetailDrawer(current, false);
  }

  if (panToRadius) {
    focusMapOnHomeRadius();
  }
  if (announce) {
    showToast('Titik rumah dipasang. Daftar sekolah diurutkan dari yang paling dekat.', 'success', 3200);
  }
}

function clearHomeLocation() {
  state.homeLocation = null;
  state.distanceBySchoolId.clear();
  renderHomeRadarOnMap();

  setRadarStatusMessage(
    'Atau <strong>klik titik mana saja di peta</strong> untuk pasang pin rumah &amp; ukur jarak zonasi.',
    'default',
    true,
  );
  document.getElementById('btn-clear-home')?.classList.add('hidden');
  document.getElementById('focus-home-btn')?.classList.add('hidden');

  renderExplorer({ fitMap: false });
  populateAdvisorSchoolSelect();
  renderLiveAdvisor({ animate: true });

  if (state.activeSchoolId) {
    const current = state.schools.find((s) => s.idSchool === state.activeSchoolId);
    if (current) renderSchoolDetailDrawer(current, false);
  }
}

function renderMapMarkers(schools, { fitMap = false } = {}) {
  if (!mapInstance || !markersLayer || typeof window.L === 'undefined') return;

  markersLayer.clearLayers();
  markerBySchoolId.clear();

  for (const school of schools) {
    if (!Number.isFinite(school.latitude) || !Number.isFinite(school.longitude)) continue;
    if (school.latitude === 0 && school.longitude === 0) continue;

    const jMod = `school-pin--${String(school.jenjang || 'sma').toLowerCase()}`;
    const icon = window.L.divIcon({
      className: '',
      html: `<div class="school-pin school-pin--drop ${escapeHtml(jMod)}" title="${escapeHtml(school.namaSekolah)}"><span>${escapeHtml(school.jenjang)}</span></div>`,
      iconSize: [34, 34],
      iconAnchor: [17, 32],
      popupAnchor: [0, -28],
    });

    const photo = safeUrl(school.fotoUtama);
    const stat = state.reviewStatsBySchool.get(school.idSchool);
    const ratingText = stat && stat.count > 0
      ? ` · ★ ${formatDecimalId(stat.average, 1)} (${stat.count})`
      : '';
    const distInfo = state.distanceBySchoolId.get(school.idSchool);
    const distBadgeHtml = distInfo
      ? `<div class="map-popup__dist map-popup__dist--${escapeHtml(distInfo.status.tone)} tabular">
           ${escapeHtml(distInfo.formatted)} &middot; ${escapeHtml(distInfo.status.label)}
         </div>`
      : '';

    const popupHtml = `
      <div class="map-popup">
        ${photo ? `<img class="map-popup__img" src="${escapeHtml(photo)}" alt="${escapeHtml(school.namaSekolah)}" loading="lazy">` : ''}
        <div class="map-popup__body">
          ${distBadgeHtml}
          <h4 class="map-popup__title">${escapeHtml(school.namaSekolah)}</h4>
          <p class="map-popup__meta tabular">
            ${escapeHtml(school.jenjang)} &middot; Akreditasi ${escapeHtml(school.akreditasi)}${ratingText}<br>
            ${escapeHtml(shortKabupaten(school.kabupaten))} &middot; ${formatNumberId(school.totalKuota)} kursi
          </p>
          <div class="map-popup__actions">
            <button type="button" class="btn btn--secondary map-popup__btn" data-popup-advisor-id="${escapeHtml(school.idSchool)}">
              Cek Peluang
            </button>
            <button type="button" class="btn btn--primary map-popup__btn" data-popup-school-id="${escapeHtml(school.idSchool)}">
              Detail
            </button>
          </div>
        </div>
      </div>
    `;

    const marker = window.L.marker([school.latitude, school.longitude], { icon })
      .bindPopup(popupHtml, { maxWidth: 260 })
      .on('click', () => highlightSchoolCard(school.idSchool));

    marker.addTo(markersLayer);
    markerBySchoolId.set(school.idSchool, marker);
  }

  if (fitMap) fitMapToSchools(schools);
}

function fitMapToSchools(schools) {
  if (!mapInstance || typeof window.L === 'undefined') return;
  const coords = schools
    .filter((s) => Number.isFinite(s.latitude) && Number.isFinite(s.longitude) && (s.latitude !== 0 || s.longitude !== 0))
    .map((s) => [s.latitude, s.longitude]);

  if (coords.length === 0) {
    if (state.filters.kabupaten) {
      const region = LAMPUNG_REGIONS.find(
        (r) => r.nama.toLowerCase() === state.filters.kabupaten.toLowerCase(),
      );
      if (region) {
        mapInstance.setView([region.lat, region.lng], 12, { animate: true });
        return;
      }
    }
    mapInstance.setView([LAMPUNG_MAP_CENTER.lat, LAMPUNG_MAP_CENTER.lng], LAMPUNG_MAP_CENTER.zoom);
    return;
  }

  if (coords.length === 1) {
    mapInstance.setView(coords[0], 14, { animate: true });
    return;
  }

  const bounds = window.L.latLngBounds(coords);
  mapInstance.fitBounds(bounds, { padding: [44, 44], maxZoom: 13, animate: true });
}

function highlightSchoolCard(idSchool) {
  document.querySelectorAll('.school-card.is-highlighted').forEach((el) => {
    el.classList.remove('is-highlighted');
  });
  const card = document.querySelector(`.school-card[data-school-id="${CSS.escape(idSchool)}"]`);
  if (card) {
    card.classList.add('is-highlighted');
    card.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
  }
}

/* =========================================================================
 * Filter & Daftar Kartu Sekolah Editorial 16:10
 * ========================================================================= */

function populateKabupatenSelect() {
  const select = document.getElementById('kabupaten-filter');
  if (!select) return;
  const frag = document.createDocumentFragment();
  for (const region of LAMPUNG_REGIONS) {
    const opt = document.createElement('option');
    opt.value = region.nama;
    opt.textContent = region.nama;
    frag.appendChild(opt);
  }
  select.appendChild(frag);
}

function initExplorerControls() {
  const searchInput = document.getElementById('school-search');
  const kabSelect = document.getElementById('kabupaten-filter');
  const chipsContainer = document.getElementById('jenjang-chips');
  const resetBtn = document.getElementById('reset-filters-btn');
  const mobileToggle = document.getElementById('mobile-view-toggle');
  const layoutEl = document.getElementById('explorer-layout');

  searchInput?.addEventListener('input', (event) => {
    state.filters.search = event.target.value.trim();
    renderExplorer({ fitMap: false });
  });

  kabSelect?.addEventListener('change', (event) => {
    state.filters.kabupaten = event.target.value;
    renderExplorer({ fitMap: true });
  });

  chipsContainer?.addEventListener('click', (event) => {
    const chip = event.target.closest('[data-jenjang]');
    if (!chip) return;
    state.filters.jenjang = chip.getAttribute('data-jenjang') || '';
    chipsContainer.querySelectorAll('[data-jenjang]').forEach((item) => {
      item.classList.toggle('is-active', item === chip);
    });
    renderExplorer({ fitMap: true });
  });

  resetBtn?.addEventListener('click', () => {
    state.filters = { search: '', kabupaten: '', jenjang: '' };
    if (searchInput) searchInput.value = '';
    if (kabSelect) kabSelect.value = '';
    chipsContainer?.querySelectorAll('[data-jenjang]').forEach((item) => {
      item.classList.toggle('is-active', (item.getAttribute('data-jenjang') || '') === '');
    });
    renderExplorer({ fitMap: true });
  });

  mobileToggle?.addEventListener('click', (event) => {
    const btn = event.target.closest('[data-view]');
    if (!btn || !layoutEl) return;
    const view = btn.getAttribute('data-view');
    if (view !== 'map' && view !== 'list') return;

    state.mobileView = view;
    mobileToggle.setAttribute('data-active', view);
    layoutEl.setAttribute('data-mobile-view', view);
    mobileToggle.querySelectorAll('[data-view]').forEach((item) => {
      const active = item.getAttribute('data-view') === view;
      item.classList.toggle('is-active', active);
      item.setAttribute('aria-selected', String(active));
    });

    if (view === 'map' && mapInstance) {
      window.setTimeout(() => mapInstance.invalidateSize(), 80);
    }
  });
}

function getFilteredSchools() {
  const q = state.filters.search.toLowerCase();
  const kab = state.filters.kabupaten.toLowerCase();
  const jenjang = state.filters.jenjang.toUpperCase();

  const filtered = state.schools.filter((school) => {
    if (kab && school.kabupaten.toLowerCase() !== kab) return false;
    if (jenjang && school.jenjang.toUpperCase() !== jenjang) return false;
    if (q) {
      const hay = `${school.namaSekolah} ${school.kecamatan} ${school.kabupaten} ${school.npsn} ${school.alamatPosko}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  if (state.homeLocation && state.distanceBySchoolId.size > 0) {
    return [...filtered].sort((a, b) => {
      const da = state.distanceBySchoolId.get(a.idSchool)?.meters ?? Number.POSITIVE_INFINITY;
      const db = state.distanceBySchoolId.get(b.idSchool)?.meters ?? Number.POSITIVE_INFINITY;
      if (da !== db) return da - db;
      return a.namaSekolah.localeCompare(b.namaSekolah, 'id');
    });
  }

  return filtered;
}

function renderExplorer({ fitMap = false } = {}) {
  const filtered = getFilteredSchools();
  const hasActiveFilter = Boolean(
    state.filters.search || state.filters.kabupaten || state.filters.jenjang,
  );

  document.getElementById('reset-filters-btn')?.classList.toggle('hidden', !hasActiveFilter);

  const countEl = document.getElementById('explorer-count');
  if (countEl) {
    const total = state.schools.length;
    const regionPart = state.filters.kabupaten
      ? ` di <strong>${escapeHtml(shortKabupaten(state.filters.kabupaten))}</strong>`
      : ' di Provinsi Lampung';
    const sortPart = state.homeLocation ? ' &middot; <strong>diurutkan dari terdekat</strong>' : '';
    countEl.innerHTML = `Menampilkan <strong>${formatNumberId(filtered.length)}</strong> dari ${formatNumberId(total)} sekolah${regionPart}${sortPart}`;
  }

  renderSchoolCards(filtered);
  renderMapMarkers(filtered, { fitMap });
}

function renderSchoolCards(schools) {
  const listEl = document.getElementById('school-list');
  if (!listEl) return;

  if (schools.length === 0) {
    listEl.innerHTML = `
      <div class="empty-state">
        <svg width="28" height="28" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" aria-hidden="true">
          <circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/>
        </svg>
        <p class="empty-state__title">Sekolah tidak ditemukan</p>
        <p class="empty-state__desc">Coba ganti kata kunci, wilayah, atau jenjang.</p>
      </div>
    `;
    return;
  }

  listEl.innerHTML = schools.map((school) => {
    const photo = safeUrl(school.fotoUtama);
    const stat = state.reviewStatsBySchool.get(school.idSchool);
    const ratingHtml = stat && stat.count > 0
      ? `<span class="school-card__rating tabular" title="Rata-rata ${formatDecimalId(stat.average, 1)} dari ${stat.count} ulasan">
           <svg width="13" height="13" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/></svg>
           ${formatDecimalId(stat.average, 1)} <span>(${stat.count})</span>
         </span>`
      : '<span class="school-card__rating tabular" style="color:var(--text-muted);font-weight:500;">Belum diulas</span>';

    const metaParts = [
      shortKabupaten(school.kabupaten),
      school.kecamatan ? `Kec. ${school.kecamatan}` : '',
      school.npsn ? `NPSN ${school.npsn}` : '',
    ].filter(Boolean);

    const photoCount = school.galeriFasilitas.length;
    const kuotaLabel = `${formatNumberId(school.totalKuota)} kursi`;
    const photoInfo = photoCount > 0 ? ` · ${photoCount} foto` : '';
    const distInfo = state.distanceBySchoolId.get(school.idSchool);
    const distPillHtml = distInfo
      ? `<span class="frosted-pill frosted-pill--right frosted-pill--${escapeHtml(distInfo.status.tone)} tabular">
           ${escapeHtml(distInfo.formatted)} &middot; ${escapeHtml(distInfo.status.label)}
         </span>`
      : '';

    return `
      <article class="school-card" data-school-id="${escapeHtml(school.idSchool)}" tabindex="0" role="button" aria-label="Buka detail ${escapeHtml(school.namaSekolah)}">
        <div class="school-card__media">
          ${
            photo
              ? `<img src="${escapeHtml(photo)}" alt="Foto gedung ${escapeHtml(school.namaSekolah)}" loading="lazy">`
              : `<div class="school-card__placeholder">
                   <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" aria-hidden="true"><rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="9" cy="9" r="2"/><path d="m21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21"/></svg>
                   <span>Foto asli belum tersedia</span>
                 </div>`
          }
          <span class="frosted-pill">${escapeHtml(school.jenjang)} &middot; Akred. ${escapeHtml(school.akreditasi)}</span>
          ${distPillHtml}
        </div>
        <div class="school-card__body">
          <div class="school-card__row1">
            <h3 class="school-card__title">${escapeHtml(school.namaSekolah)}</h3>
            ${ratingHtml}
          </div>
          <div class="school-card__row2">${escapeHtml(metaParts.join(' · '))}</div>
          <div class="school-card__row3 tabular">
            <span>Kuota <strong>${escapeHtml(kuotaLabel)}</strong>${escapeHtml(photoInfo)}</span>
            <span class="school-card__actions">
              <button type="button" class="school-card__advisor-btn" data-check-advisor-id="${escapeHtml(school.idSchool)}">
                Cek Peluang
              </button>
              <span class="school-card__link">
                Detail
                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m9 18 6-6-6-6"/></svg>
              </span>
            </span>
          </div>
        </div>
      </article>
    `;
  }).join('');

  listEl.querySelectorAll('.school-card').forEach((card) => {
    const id = card.getAttribute('data-school-id');
    const open = () => {
      const found = state.schools.find((s) => s.idSchool === id);
      if (found) openSchoolDetailDrawer(found);
    };
    card.addEventListener('click', (event) => {
      const advisorBtn = event.target.closest('[data-check-advisor-id]');
      if (advisorBtn) {
        event.stopPropagation();
        const schoolId = advisorBtn.getAttribute('data-check-advisor-id');
        if (schoolId) jumpToAdvisorForSchool(schoolId);
        return;
      }
      open();
    });
    card.addEventListener('keydown', (event) => {
      if (event.target.closest('button')) return;
      if (event.key === 'Enter' || event.key === ' ') {
        event.preventDefault();
        open();
      }
    });
    card.addEventListener('mouseenter', () => {
      const marker = markerBySchoolId.get(id);
      marker?.getElement()?.querySelector('.school-pin')?.classList.add('is-active');
    });
    card.addEventListener('mouseleave', () => {
      const marker = markerBySchoolId.get(id);
      marker?.getElement()?.querySelector('.school-pin')?.classList.remove('is-active');
    });
  });
}

/* =========================================================================
 * Kalkulator Live "Cek Peluang 4 Jalur PPDB" (100% Sinkron Android v2.3.1)
 * ========================================================================= */

function initLiveAdvisor() {
  const schoolSelect = document.getElementById('advisor-school-select');
  const slider = document.getElementById('advisor-rapor-slider');
  const numInput = document.getElementById('advisor-rapor-input');
  const afirmasiToggle = document.getElementById('advisor-afirmasi-toggle');
  const mutasiToggle = document.getElementById('advisor-mutasi-toggle');
  const jumpMapBtn = document.getElementById('advisor-jump-map-btn');

  schoolSelect?.addEventListener('change', (event) => {
    const nextId = event.target.value;
    if (!nextId) return;
    state.advisor.schoolId = nextId;
    state.advisor.userPickedSchool = true;
    renderLiveAdvisor({ animate: true });
  });

  const syncRaporValue = (rawVal, { syncInput = true, syncSlider = true } = {}) => {
    const normalized = String(rawVal).trim().replace(',', '.');
    const parsed = Number.parseFloat(normalized);
    if (!Number.isFinite(parsed)) return;
    const clamped = Math.min(100, Math.max(0, Math.round(parsed * 2) / 2));
    state.advisor.rataRataRapor = clamped;
    if (syncSlider && slider) slider.value = String(clamped);
    if (syncInput && numInput) numInput.value = clamped.toFixed(1);
    renderLiveAdvisor({ animate: true });
  };

  slider?.addEventListener('input', (event) => {
    syncRaporValue(event.target.value, { syncInput: true, syncSlider: false });
  });

  numInput?.addEventListener('input', (event) => {
    syncRaporValue(event.target.value, { syncInput: false, syncSlider: true });
  });

  numInput?.addEventListener('blur', () => {
    if (numInput) numInput.value = state.advisor.rataRataRapor.toFixed(1);
  });

  afirmasiToggle?.addEventListener('change', (event) => {
    state.advisor.isAfirmasi = Boolean(event.target.checked);
    renderLiveAdvisor({ animate: true });
  });

  mutasiToggle?.addEventListener('change', (event) => {
    state.advisor.isMutasi = Boolean(event.target.checked);
    renderLiveAdvisor({ animate: true });
  });

  jumpMapBtn?.addEventListener('click', () => {
    scrollToSectionId('jelajah');
    cleanBrowserUrl();
    if (state.mobileView !== 'map') {
      document.querySelector('#mobile-view-toggle [data-view="map"]')?.click();
    }
    if (state.homeLocation) {
      focusMapOnHomeRadius();
    } else {
      showToast('Klik titik rumah Anda di peta atau tekan tombol Pakai Lokasi Saya (GPS).', 'info', 3400);
    }
  });
}

function populateAdvisorSchoolSelect() {
  const select = document.getElementById('advisor-school-select');
  if (!select || state.schools.length === 0) return;

  const schoolsOrdered = state.homeLocation && state.distanceBySchoolId.size > 0
    ? [...state.schools].sort((a, b) => {
        const da = state.distanceBySchoolId.get(a.idSchool)?.meters ?? Number.POSITIVE_INFINITY;
        const db = state.distanceBySchoolId.get(b.idSchool)?.meters ?? Number.POSITIVE_INFINITY;
        return da - db;
      })
    : state.schools;

  const hasCurrent = schoolsOrdered.some((s) => s.idSchool === state.advisor.schoolId);
  if (!hasCurrent) {
    state.advisor.schoolId =
      schoolsOrdered.find((s) => s.idSchool === 'sch_sman2_bdl')?.idSchool ||
      schoolsOrdered[0].idSchool;
  }

  const frag = document.createDocumentFragment();
  for (const school of schoolsOrdered) {
    const opt = document.createElement('option');
    opt.value = school.idSchool;
    const dist = state.distanceBySchoolId.get(school.idSchool);
    const suffix = dist
      ? ` — ${dist.formatted} (${dist.status.label})`
      : ` (${school.jenjang} · ${shortKabupaten(school.kabupaten)})`;
    opt.textContent = `${school.namaSekolah}${suffix}`;
    frag.appendChild(opt);
  }

  select.innerHTML = '';
  select.appendChild(frag);
  select.value = state.advisor.schoolId;
}

function getAdvisorDistanceMetersForSchool(school) {
  if (!school) return 0;
  if (state.homeLocation) {
    const cached = state.distanceBySchoolId.get(school.idSchool);
    if (cached) return cached.meters;
    return hitungJarakMeter(
      state.homeLocation.lat,
      state.homeLocation.lng,
      school.latitude,
      school.longitude,
    );
  }
  return hitungJarakMeter(
    DEFAULT_HOME_FALLBACK.lat,
    DEFAULT_HOME_FALLBACK.lng,
    school.latitude,
    school.longitude,
  );
}

function renderLiveAdvisor({ animate = true } = {}) {
  const school =
    state.schools.find((s) => s.idSchool === state.advisor.schoolId) || state.schools[0];
  if (!school) return;

  const jarakMeter = getAdvisorDistanceMetersForSchool(school);
  const result = evaluasiPeluang4Jalur({
    sekolah: school,
    jarakMeter,
    rataRataRapor: state.advisor.rataRataRapor,
    memilikiDokumenAfirmasi: state.advisor.isAfirmasi,
    memilikiSuratMutasi: state.advisor.isMutasi,
  });

  // Update metadata sekolah & status non-nilai jenjang SD
  const metaEl = document.getElementById('advisor-school-meta');
  const pgBadgeEl = document.getElementById('advisor-pg-badge');
  const raporCard = document.getElementById('advisor-rapor-card');
  const sdNoteEl = document.getElementById('advisor-sd-note');
  const pgLabel = school.passingGrade > 0 ? formatDecimalId(school.passingGrade, 1) : 'Non-nilai';

  if (metaEl) {
    metaEl.textContent =
      `${school.jenjang} ${school.status} · Akreditasi ${school.akreditasi} · ` +
      `${shortKabupaten(school.kabupaten)} · Total ${formatNumberId(school.totalKuota)} kursi`;
  }
  if (pgBadgeEl) {
    pgBadgeEl.textContent = result.isNonNilai ? 'Non-nilai (SD)' : `Passing grade: ${pgLabel}`;
    pgBadgeEl.className = result.isNonNilai ? 'pill pill--amber tabular' : 'pill pill--sky tabular';
  }
  raporCard?.classList.toggle('is-non-nilai', result.isNonNilai);
  if (sdNoteEl) sdNoteEl.hidden = !result.isNonNilai;

  // Update kotak jarak
  const distSourceEl = document.getElementById('advisor-distance-source');
  const distValEl = document.getElementById('advisor-distance-val');
  const jumpMapBtn = document.getElementById('advisor-jump-map-btn');
  if (distSourceEl) {
    distSourceEl.textContent = state.homeLocation
      ? `${state.homeLocation.label} (Haversine)`
      : DEFAULT_HOME_FALLBACK.label;
  }
  if (distValEl) {
    distValEl.textContent = `${formatJarak(jarakMeter)} · ${result.statusZonasi.label}`;
    distValEl.classList.remove('is-safe', 'is-warn');
    if (result.statusZonasi.tone === 'safe') distValEl.classList.add('is-safe');
    else if (result.statusZonasi.tone === 'warn') distValEl.classList.add('is-warn');
  }
  if (jumpMapBtn) {
    jumpMapBtn.textContent = state.homeLocation ? 'Lihat di Peta' : 'Atur di Peta';
  }

  // Update kartu Rekomendasi Terbaik
  const bestSchoolEl = document.getElementById('advisor-best-school-name');
  const bestJalurEl = document.getElementById('advisor-best-jalur');
  const bestReasonEl = document.getElementById('advisor-best-reason');
  const bestScoreEl = document.getElementById('advisor-best-score');
  const bestLevelEl = document.getElementById('advisor-best-level');

  if (bestSchoolEl) bestSchoolEl.textContent = school.namaSekolah;
  if (bestJalurEl) bestJalurEl.textContent = `Jalur ${result.jalurTerbaik}`;
  if (bestReasonEl) bestReasonEl.textContent = result.alasan;
  if (bestLevelEl) {
    bestLevelEl.textContent = `Peluang ${result.tingkatPeluang.label}`;
    bestLevelEl.className =
      result.tingkatPeluang.tone === 'safe'
        ? 'pill pill--accent'
        : result.tingkatPeluang.tone === 'warn'
          ? 'pill pill--amber'
          : 'pill pill--danger';
  }
  if (bestScoreEl) {
    animateCountUp(bestScoreEl, Math.round(result.skorTerbaik), {
      duration: animate ? 260 : 0,
      decimals: 0,
      suffix: '%',
    });
  }

  // Update 4 baris jalur in-place (mempertahankan transisi CSS progress bar yang mulus)
  result.rincianJalur.forEach((ev, index) => {
    const row = document.querySelector(`[data-advisor-jalur="${ev.jalur}"]`);
    if (!row) return;

    const isBest = index === 0 && ev.memenuhiSyarat;
    const roundedPct = Math.round(ev.skor);

    row.style.order = String(index);
    row.classList.toggle('is-best', isBest);
    row.classList.toggle('is-ineligible', !ev.memenuhiSyarat);

    const bestTag = row.querySelector('[data-best-tag]');
    const quotaEl = row.querySelector('[data-quota]');
    const tierEl = row.querySelector('[data-tier]');
    const pctEl = row.querySelector('[data-pct]');
    const barEl = row.querySelector('[data-bar]');
    const reasonEl = row.querySelector('[data-reason]');

    if (bestTag) bestTag.hidden = !isBest;
    if (quotaEl) quotaEl.textContent = `${formatNumberId(ev.kuotaJalur)} kursi`;
    if (tierEl) {
      tierEl.textContent = ev.memenuhiSyarat ? ev.tingkatPeluang.label : 'Belum memenuhi';
      tierEl.className = `advisor-pathway__tier ${
        ev.memenuhiSyarat ? `is-${ev.tingkatPeluang.tone}` : ''
      }`;
    }
    if (pctEl) {
      animateCountUp(pctEl, roundedPct, {
        duration: animate ? 260 : 0,
        decimals: 0,
        suffix: '%',
      });
    }
    if (barEl) {
      barEl.style.width = `${Math.max(0, Math.min(100, roundedPct))}%`;
    }
    if (reasonEl) {
      reasonEl.textContent = ev.alasan;
    }
  });
}

function jumpToAdvisorForSchool(schoolId) {
  const school = state.schools.find((s) => s.idSchool === schoolId);
  if (!school) return;
  state.advisor.schoolId = school.idSchool;
  state.advisor.userPickedSchool = true;
  const select = document.getElementById('advisor-school-select');
  if (select) select.value = school.idSchool;
  renderLiveAdvisor({ animate: true });
  scrollToSectionId('cek-peluang');
  cleanBrowserUrl();
}

function jumpToSchoolOnMapAndDetail(school) {
  if (!school) return;

  // Pastikan sekolah tidak tersembunyi oleh filter aktif agar pin & kartu terlihat
  const currentlyVisible = getFilteredSchools().some((s) => s.idSchool === school.idSchool);
  if (!currentlyVisible) {
    state.filters = { search: '', kabupaten: '', jenjang: '' };
    const searchInput = document.getElementById('school-search');
    const kabSelect = document.getElementById('kabupaten-filter');
    if (searchInput) searchInput.value = '';
    if (kabSelect) kabSelect.value = '';
    document.querySelectorAll('#jenjang-chips [data-jenjang]').forEach((item) => {
      item.classList.toggle('is-active', (item.getAttribute('data-jenjang') || '') === '');
    });
    renderExplorer({ fitMap: false });
  }

  if (state.mobileView !== 'map') {
    document.querySelector('#mobile-view-toggle [data-view="map"]')?.click();
  }

  scrollToSectionId('jelajah');
  cleanBrowserUrl();

  if (
    mapInstance &&
    Number.isFinite(school.latitude) &&
    Number.isFinite(school.longitude) &&
    (school.latitude !== 0 || school.longitude !== 0)
  ) {
    mapInstance.setView([school.latitude, school.longitude], 15, { animate: true });
    const marker = markerBySchoolId.get(school.idSchool);
    if (marker && typeof marker.openPopup === 'function') {
      marker.openPopup();
    }
  }

  highlightSchoolCard(school.idSchool);
  openSchoolDetailDrawer(school);
}

/* =========================================================================
 * Command Palette (Ctrl + K / Cmd + K ala Spotlight)
 * ========================================================================= */

const CMD_ACTION_ICONS = Object.freeze({
  video:
    '<svg width="15" height="15" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M8 5.14v13.72a1 1 0 0 0 1.52.85l10.86-6.86a1 1 0 0 0 0-1.7L9.52 4.29A1 1 0 0 0 8 5.14Z"/></svg>',
  download:
    '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/></svg>',
  qr:
    '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><rect width="5" height="5" x="3" y="3" rx="1"/><rect width="5" height="5" x="16" y="3" rx="1"/><rect width="5" height="5" x="3" y="16" rx="1"/><path d="M21 16h-3a2 2 0 0 0-2 2v3"/><path d="M12 7v3a2 2 0 0 1-2 2H7"/></svg>',
  advisor:
    '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><line x1="18" y1="20" x2="18" y2="10"/><line x1="12" y1="20" x2="12" y2="4"/><line x1="6" y1="20" x2="6" y2="14"/></svg>',
  theme:
    '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"/></svg>',
  admin:
    '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/></svg>',
});

function initCommandPalette() {
  const modal = document.getElementById('cmd-palette-modal');
  const input = document.getElementById('cmd-palette-input');
  const listEl = document.getElementById('cmd-palette-list');
  const countEl = document.getElementById('cmd-palette-count');
  const triggerBtn = document.getElementById('open-cmd-palette-btn');
  const triggerKbd = document.getElementById('cmd-trigger-kbd');
  if (!modal || !input || !listEl) return;

  const isMac = /(Mac|iPhone|iPod|iPad)/i.test(navigator.platform || navigator.userAgent || '');
  if (triggerKbd) {
    triggerKbd.textContent = isMac ? '⌘ K' : 'Ctrl K';
  }

  let isOpen = false;
  let activeIndex = 0;
  let renderedEntries = [];
  let lastTriggerEl = null;

  const getQuickActions = () => {
    const isDark = document.documentElement.getAttribute('data-theme') === 'dark';
    return [
      {
        id: 'action-video',
        type: 'action',
        iconKey: 'video',
        title: 'Putar Cuplikan Video (1:05)',
        subtitle: 'Tonton pratinjau aplikasi Ayo Sekolah v2.3.1 bersuara',
        meta: 'Video',
        keywords: 'putar cuplikan video showreel 1:05 tonton demo suara',
        run: () => {
          closePalette({ restoreFocus: false });
          if (typeof openShowreelCinemaFn === 'function') {
            openShowreelCinemaFn(triggerBtn);
          } else {
            scrollToSectionId('cuplikan');
          }
        },
      },
      {
        id: 'action-download',
        type: 'action',
        iconKey: 'download',
        title: 'Unduh APK v2.3.1',
        subtitle: 'Pasang aplikasi Android gratis tanpa iklan (62,9 MB)',
        meta: 'APK',
        keywords: 'unduh download apk v2.3.1 android rilis github install',
        run: () => {
          closePalette({ restoreFocus: false });
          const heroBtn = document.getElementById('hero-download-btn');
          if (heroBtn && heroBtn.hasAttribute('download')) {
            heroBtn.click();
          } else {
            scrollToSectionId('unduh');
            cleanBrowserUrl();
          }
        },
      },
      {
        id: 'action-qr',
        type: 'action',
        iconKey: 'qr',
        title: 'Perbesar QR Code',
        subtitle: 'Tampilkan kode QR besar untuk dipindai kamera HP',
        meta: 'QR',
        keywords: 'perbesar qr code pindai scan proyektor',
        run: () => {
          closePalette({ restoreFocus: false });
          if (typeof openQrModalFn === 'function') openQrModalFn();
        },
      },
      {
        id: 'action-advisor',
        type: 'action',
        iconKey: 'advisor',
        title: 'Coba Cek Peluang 4 Jalur',
        subtitle: 'Hitung skor Zonasi, Prestasi, Afirmasi & Mutasi secara langsung',
        meta: 'Kalkulator',
        keywords: 'coba cek peluang 4 jalur zonasi prestasi afirmasi mutasi rapor kalkulator simulasi',
        run: () => {
          closePalette({ restoreFocus: false });
          scrollToSectionId('cek-peluang');
          cleanBrowserUrl();
          window.setTimeout(() => {
            document.getElementById('advisor-school-select')?.focus({ preventScroll: true });
          }, 260);
        },
      },
      {
        id: 'action-theme',
        type: 'action',
        iconKey: 'theme',
        title: 'Ganti Tema Terang/Gelap',
        subtitle: isDark ? 'Beralih ke tampilan Terang (Light Mode)' : 'Beralih ke tampilan Gelap True Black',
        meta: isDark ? 'Terang' : 'Gelap',
        keywords: 'ganti tema terang gelap dark mode light mode true black',
        run: () => {
          const next = document.documentElement.getAttribute('data-theme') === 'dark' ? 'light' : 'dark';
          applyTheme(next, { persist: true });
          closePalette({ restoreFocus: true });
          showToast(
            next === 'dark' ? 'Tampilan Gelap True Black diaktifkan.' : 'Tampilan Terang diaktifkan.',
            'info',
            2200,
          );
        },
      },
      {
        id: 'action-admin',
        type: 'action',
        iconKey: 'admin',
        title: 'Buka Portal Web Admin',
        subtitle: 'Masuk panel operator sekolah, draf latihan & moderasi ulasan',
        meta: 'Admin',
        keywords: 'buka portal web admin operator login dashboard',
        run: () => {
          closePalette({ restoreFocus: false });
          window.location.href = 'admin.html';
        },
      },
    ];
  };

  const buildEntries = (rawQuery) => {
    const trimmedQuery = String(rawQuery || '').trim().toLowerCase();
    const tokens = trimmedQuery.split(/\s+/).filter(Boolean);

    const orderedSchools =
      state.homeLocation && state.distanceBySchoolId.size > 0
        ? [...state.schools].sort((a, b) => {
            const da = state.distanceBySchoolId.get(a.idSchool)?.meters ?? Number.POSITIVE_INFINITY;
            const db = state.distanceBySchoolId.get(b.idSchool)?.meters ?? Number.POSITIVE_INFINITY;
            return da - db;
          })
        : state.schools;

    const scoredSchools = [];
    for (let idx = 0; idx < orderedSchools.length; idx += 1) {
      const school = orderedSchools[idx];
      if (tokens.length === 0) {
        scoredSchools.push({ school, score: 0, idx });
        continue;
      }
      const nameLower = school.namaSekolah.toLowerCase();
      const npsnLower = school.npsn.toLowerCase();
      const jenjangLower = school.jenjang.toLowerCase();
      const regionLower = `${school.kabupaten} ${school.kecamatan}`.toLowerCase();
      const hay = `${nameLower} ${npsnLower} ${jenjangLower} ${regionLower} ${school.alamatPosko.toLowerCase()}`;

      if (!tokens.every((tok) => hay.includes(tok))) continue;

      let score = 50;
      if (nameLower.startsWith(trimmedQuery)) score += 1000;
      else if (nameLower.includes(trimmedQuery)) score += 650;
      else if (tokens.every((tok) => nameLower.includes(tok))) score += 420;
      if (npsnLower.includes(trimmedQuery)) score += 360;
      if (regionLower.includes(trimmedQuery)) score += 240;
      if (jenjangLower === trimmedQuery) score += 180;

      scoredSchools.push({ school, score, idx });
    }

    if (tokens.length > 0) {
      scoredSchools.sort((a, b) => (b.score !== a.score ? b.score - a.score : a.idx - b.idx));
    }

    const matchedSchools = scoredSchools.map((item) => item.school);
    const visibleSchools = tokens.length === 0 ? matchedSchools.slice(0, 6) : matchedSchools;
    const schoolEntries = visibleSchools.map((school) => {
      const dist = state.distanceBySchoolId.get(school.idSchool);
      const subParts = [
        shortKabupaten(school.kabupaten),
        school.kecamatan ? `Kec. ${school.kecamatan}` : '',
        school.npsn ? `NPSN ${school.npsn}` : '',
      ].filter(Boolean);

      return {
        id: `school-${school.idSchool}`,
        type: 'school',
        school,
        jenjang: String(school.jenjang || 'SMA').toLowerCase(),
        title: school.namaSekolah,
        subtitle: subParts.join(' · '),
        meta: dist ? `${dist.formatted}` : `${formatNumberId(school.totalKuota)} kursi`,
        run: () => {
          closePalette({ restoreFocus: false });
          jumpToSchoolOnMapAndDetail(school);
        },
      };
    });

    const quickActions = getQuickActions().filter((act) => {
      if (tokens.length === 0) return true;
      const hay = `${act.title} ${act.subtitle} ${act.keywords}`.toLowerCase();
      return tokens.every((tok) => hay.includes(tok));
    });

    return {
      schoolEntries,
      totalMatchedSchools: matchedSchools.length,
      actionEntries: quickActions,
      hasQuery: tokens.length > 0,
    };
  };

  const renderPaletteList = () => {
    const { schoolEntries, totalMatchedSchools, actionEntries, hasQuery } = buildEntries(input.value);
    renderedEntries = [...schoolEntries, ...actionEntries];
    activeIndex = renderedEntries.length > 0 ? Math.min(activeIndex, renderedEntries.length - 1) : -1;
    if (activeIndex < 0 && renderedEntries.length > 0) activeIndex = 0;

    if (renderedEntries.length === 0) {
      listEl.innerHTML = `
        <div class="cmd-empty">
          <strong>Tidak ada hasil untuk "${escapeHtml(input.value.trim())}"</strong>
          Coba nama sekolah lain (mis. SMAN 2, SMPN 1, Kotabumi, NPSN) atau kata kunci aksi cepat.
        </div>
      `;
      if (countEl) countEl.textContent = '0 hasil';
      return;
    }

    let html = '';
    let idxCounter = 0;

    if (schoolEntries.length > 0) {
      const headerRight = hasQuery
        ? `${totalMatchedSchools} cocok`
        : `${state.schools.length || 24} sekolah · ketik untuk cari semua`;
      html += `<div class="cmd-group-label"><span>Sekolah Negeri</span><span class="tabular">${escapeHtml(headerRight)}</span></div>`;
      for (const entry of schoolEntries) {
        const idx = idxCounter++;
        const isActive = idx === activeIndex;
        html += `
          <button
            type="button"
            class="cmd-item ${isActive ? 'is-active' : ''}"
            role="option"
            aria-selected="${isActive}"
            data-cmd-idx="${idx}"
          >
            <span class="cmd-item__left">
              <span class="cmd-item__icon cmd-item__icon--${escapeHtml(entry.jenjang)}">${escapeHtml(entry.school.jenjang)}</span>
              <span class="cmd-item__text">
                <span class="cmd-item__title">${escapeHtml(entry.title)}</span>
                <span class="cmd-item__sub">${escapeHtml(entry.subtitle)}</span>
              </span>
            </span>
            <span class="cmd-item__right tabular">
              <span class="cmd-item__meta">${escapeHtml(entry.meta)}</span>
              <span class="cmd-item__enter" aria-hidden="true">&crarr;</span>
            </span>
          </button>
        `;
      }
    }

    if (actionEntries.length > 0) {
      html += '<div class="cmd-group-label"><span>Aksi Cepat</span><span>Pintasan</span></div>';
      for (const entry of actionEntries) {
        const idx = idxCounter++;
        const isActive = idx === activeIndex;
        html += `
          <button
            type="button"
            class="cmd-item ${isActive ? 'is-active' : ''}"
            role="option"
            aria-selected="${isActive}"
            data-cmd-idx="${idx}"
          >
            <span class="cmd-item__left">
              <span class="cmd-item__icon cmd-item__icon--action">${CMD_ACTION_ICONS[entry.iconKey] || ''}</span>
              <span class="cmd-item__text">
                <span class="cmd-item__title">${escapeHtml(entry.title)}</span>
                <span class="cmd-item__sub">${escapeHtml(entry.subtitle)}</span>
              </span>
            </span>
            <span class="cmd-item__right">
              <span class="cmd-item__meta">${escapeHtml(entry.meta)}</span>
              <span class="cmd-item__enter" aria-hidden="true">&crarr;</span>
            </span>
          </button>
        `;
      }
    }

    listEl.innerHTML = html;

    if (countEl) {
      countEl.textContent = hasQuery
        ? `${renderedEntries.length} hasil ditemukan`
        : `${state.schools.length || 24} sekolah · 6 aksi cepat`;
    }
  };

  const syncActiveHighlight = () => {
    const items = listEl.querySelectorAll('.cmd-item');
    items.forEach((el, idx) => {
      const active = idx === activeIndex;
      el.classList.toggle('is-active', active);
      el.setAttribute('aria-selected', String(active));
      if (active) el.scrollIntoView({ block: 'nearest' });
    });
  };

  const executeActive = () => {
    const entry = renderedEntries[activeIndex];
    if (entry && typeof entry.run === 'function') {
      entry.run();
    }
  };

  const openPalette = (triggerEl = null) => {
    if (isOpen) return;
    isOpen = true;
    lastTriggerEl = triggerEl || document.activeElement;
    input.value = '';
    activeIndex = 0;
    renderPaletteList();

    modal.hidden = false;
    void modal.offsetWidth;
    modal.classList.add('is-open');
    syncBodyScrollLock();
    input.focus({ preventScroll: true });
    window.requestAnimationFrame(() => {
      if (isOpen && document.activeElement !== input) {
        input.focus({ preventScroll: true });
      }
    });
  };

  const closePalette = ({ restoreFocus = true } = {}) => {
    if (!isOpen && modal.hidden) return;
    isOpen = false;
    modal.classList.remove('is-open');
    syncBodyScrollLock();

    window.setTimeout(() => {
      if (!isOpen && !modal.classList.contains('is-open')) {
        modal.hidden = true;
      }
    }, 190);

    if (
      restoreFocus &&
      lastTriggerEl &&
      lastTriggerEl.isConnected &&
      typeof lastTriggerEl.focus === 'function'
    ) {
      lastTriggerEl.focus({ preventScroll: true });
    }
    lastTriggerEl = null;
  };

  triggerBtn?.addEventListener('click', () => openPalette(triggerBtn));

  input.addEventListener('input', () => {
    activeIndex = 0;
    renderPaletteList();
  });

  input.addEventListener('keydown', (event) => {
    if (event.key === 'ArrowDown') {
      event.preventDefault();
      if (renderedEntries.length === 0) return;
      activeIndex = (activeIndex + 1) % renderedEntries.length;
      syncActiveHighlight();
    } else if (event.key === 'ArrowUp') {
      event.preventDefault();
      if (renderedEntries.length === 0) return;
      activeIndex = (activeIndex - 1 + renderedEntries.length) % renderedEntries.length;
      syncActiveHighlight();
    } else if (event.key === 'Enter') {
      event.preventDefault();
      executeActive();
    } else if (event.key === 'Escape') {
      event.preventDefault();
      closePalette({ restoreFocus: true });
    }
  });

  listEl.addEventListener('click', (event) => {
    const item = event.target.closest('.cmd-item[data-cmd-idx]');
    if (!item) return;
    const idx = Number.parseInt(item.getAttribute('data-cmd-idx') || '-1', 10);
    if (idx >= 0 && renderedEntries[idx]) {
      activeIndex = idx;
      executeActive();
    }
  });

  listEl.addEventListener('mousemove', (event) => {
    const item = event.target.closest('.cmd-item[data-cmd-idx]');
    if (!item) return;
    const idx = Number.parseInt(item.getAttribute('data-cmd-idx') || '-1', 10);
    if (idx >= 0 && idx !== activeIndex) {
      activeIndex = idx;
      syncActiveHighlight();
    }
  });

  modal.addEventListener('click', (event) => {
    if (event.target === modal || event.target.closest('[data-close-cmd-palette]')) {
      closePalette({ restoreFocus: true });
    }
  });

  document.addEventListener('keydown', (event) => {
    const isCmdK = (event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k';
    if (isCmdK) {
      event.preventDefault();
      if (isOpen) closePalette({ restoreFocus: true });
      else openPalette(document.activeElement);
      return;
    }

    if (event.key === 'Escape' && isOpen) {
      event.preventDefault();
      closePalette({ restoreFocus: true });
      return;
    }

    if (
      event.key === '/' &&
      !event.ctrlKey &&
      !event.metaKey &&
      !event.altKey &&
      !isOpen
    ) {
      const activeEl = document.activeElement;
      const tag = activeEl?.tagName || '';
      const isTyping =
        tag === 'INPUT' ||
        tag === 'TEXTAREA' ||
        tag === 'SELECT' ||
        Boolean(activeEl?.isContentEditable);
      const otherOverlayOpen = Boolean(
        document.querySelector(
          '.drawer-backdrop.is-open, .modal-backdrop.is-open, .lightbox-backdrop.is-open, .cinema-backdrop.is-open',
        ),
      );
      if (!isTyping && !otherOverlayOpen) {
        event.preventDefault();
        openPalette(activeEl);
      }
    }
  });
}

/* =========================================================================
 * Slide-Over Drawer Detail Sekolah + Lightbox Galeri Foto Asli
 * ========================================================================= */

function initDetailDrawer() {
  const backdrop = document.getElementById('school-detail-drawer');
  if (!backdrop) return;

  backdrop.addEventListener('click', (event) => {
    if (event.target === backdrop || event.target.closest('[data-close-detail-drawer]')) {
      closeSchoolDetailDrawer();
    }
  });

  document.addEventListener('keydown', (event) => {
    if (
      event.key === 'Escape' &&
      !backdrop.hidden &&
      document.getElementById('photo-lightbox')?.hidden &&
      document.getElementById('video-cinema-modal')?.hidden &&
      document.getElementById('cmd-palette-modal')?.hidden
    ) {
      closeSchoolDetailDrawer();
    }
  });
}

function buildSchoolGallery(school) {
  const items = [];
  const seen = new Set();

  if (safeUrl(school.fotoUtama)) {
    const matching = school.galeriFasilitas.find(
      (g) => g.fotoUrl.trim() === school.fotoUtama.trim(),
    );
    seen.add(school.fotoUtama.trim());
    items.push({
      nama: matching?.nama || `Gedung Utama ${school.namaSekolah}`,
      fotoUrl: safeUrl(school.fotoUtama),
      keterangan: matching?.keterangan || 'Foto dokumentasi utama gedung sekolah.',
    });
  }

  for (const g of school.galeriFasilitas) {
    const url = safeUrl(g.fotoUrl);
    if (!url || seen.has(g.fotoUrl.trim())) continue;
    seen.add(g.fotoUrl.trim());
    items.push({
      nama: g.nama || 'Fasilitas Sekolah',
      fotoUrl: url,
      keterangan: g.keterangan || '',
    });
  }
  return items;
}

function openSchoolDetailDrawer(school) {
  state.activeSchoolId = school.idSchool;
  state.activeGalleryIndex = 0;
  renderSchoolDetailDrawer(school, true);

  const backdrop = document.getElementById('school-detail-drawer');
  if (!backdrop) return;
  backdrop.hidden = false;
  window.requestAnimationFrame(() => {
    backdrop.classList.add('is-open');
    syncBodyScrollLock();
  });
}

function closeSchoolDetailDrawer() {
  const backdrop = document.getElementById('school-detail-drawer');
  if (!backdrop) return;
  backdrop.classList.remove('is-open');
  state.activeSchoolId = null;
  syncBodyScrollLock();
  window.setTimeout(() => {
    if (!state.activeSchoolId) backdrop.hidden = true;
  }, 360);
}

function renderSchoolDetailDrawer(school, resetScroll = true) {
  const titleEl = document.getElementById('detail-drawer-title');
  const subtitleEl = document.getElementById('detail-drawer-subtitle');
  const bodyEl = document.getElementById('detail-drawer-body');
  const footerEl = document.getElementById('detail-drawer-footer');
  if (!titleEl || !subtitleEl || !bodyEl || !footerEl) return;

  const distInfo = state.distanceBySchoolId.get(school.idSchool);
  const distPillDrawerHtml = distInfo
    ? `<span class="pill ${
        distInfo.status.tone === 'safe'
          ? 'pill--accent'
          : distInfo.status.tone === 'warn'
            ? 'pill--amber'
            : ''
      } tabular">${escapeHtml(distInfo.formatted)} &middot; ${escapeHtml(distInfo.status.label)}</span>`
    : '';

  titleEl.textContent = school.namaSekolah;
  subtitleEl.innerHTML = `
    <span class="badge-group" style="margin-top:4px;flex-wrap:wrap;">
      <span class="${jenjangPillClass(school.jenjang)}">${escapeHtml(school.jenjang)} ${escapeHtml(school.status)}</span>
      ${school.npsn ? `<span class="pill mono tabular">NPSN ${escapeHtml(school.npsn)}</span>` : ''}
      <span class="pill">${escapeHtml(shortKabupaten(school.kabupaten))}</span>
      ${distPillDrawerHtml}
    </span>
  `;

  const gallery = buildSchoolGallery(school);
  const safeIdx = Math.min(state.activeGalleryIndex, Math.max(0, gallery.length - 1));
  const currentPhoto = gallery[safeIdx];

  const galleryHtml = gallery.length > 0
    ? `
      <div class="detail-gallery">
        <div class="detail-gallery__main" id="detail-main-photo-wrap" role="button" tabindex="0" aria-label="Perbesar foto galeri layar penuh">
          <img id="detail-main-photo" src="${escapeHtml(currentPhoto.fotoUrl)}" alt="${escapeHtml(currentPhoto.nama)}">
          ${school.isPhotoVerified ? '<span class="frosted-pill">Foto Asli Terverifikasi</span>' : ''}
          <span class="detail-gallery__zoom-hint">
            <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/><path d="M11 8v6"/><path d="M8 11h6"/></svg>
            Perbesar (${safeIdx + 1}/${gallery.length})
          </span>
        </div>
        <p class="detail-gallery__caption" id="detail-photo-caption">
          <strong>${escapeHtml(currentPhoto.nama)}</strong>${currentPhoto.keterangan ? ` — ${escapeHtml(currentPhoto.keterangan)}` : ''}
        </p>
        ${
          gallery.length > 1
            ? `<div class="detail-gallery__thumbs" role="list" aria-label="Galeri foto fasilitas">
                 ${gallery.map((item, idx) => `
                   <button type="button" class="detail-thumb ${idx === safeIdx ? 'is-active' : ''}" data-gallery-idx="${idx}" aria-label="Tampilkan foto ${escapeHtml(item.nama)}">
                     <img src="${escapeHtml(item.fotoUrl)}" alt="${escapeHtml(item.nama)}" loading="lazy">
                   </button>
                 `).join('')}
               </div>`
            : ''
        }
      </div>
    `
    : `<div class="empty-state" style="padding:28px 16px;margin-bottom:20px;">
         <p class="empty-state__title">Foto asli belum tersedia</p>
         <p class="empty-state__desc">Dokumentasi foto fasilitas belum diunggah oleh Operator Sekolah.</p>
       </div>`;

  const passingGradeLabel = school.passingGrade > 0 ? formatDecimalId(school.passingGrade, 1) : 'Non-nilai';
  const totalKuota = Math.max(1, school.totalKuota);
  const barClasses = {
    Zonasi: '',
    Prestasi: 'bar-fill--sky',
    Afirmasi: 'bar-fill--amber',
    Mutasi: 'bar-fill--violet',
  };

  const kuotaBarsHtml = PPDB_JALUR.map((jalur) => {
    const val = Number(school.kuota[jalur] || 0);
    const pct = school.totalKuota > 0 ? Math.round((val / totalKuota) * 100) : 0;
    return `
      <div class="bar-row">
        <div class="bar-row__top tabular">
          <span class="bar-row__label">Jalur ${escapeHtml(jalur)}</span>
          <span class="bar-row__val">${formatNumberId(val)} kursi (${pct}%)</span>
        </div>
        <div class="bar-track"><div class="bar-fill ${barClasses[jalur] || ''}" style="width:${pct}%"></div></div>
      </div>
    `;
  }).join('');

  const fasilitasHtml = school.fasilitas.length > 0
    ? `<div class="facility-tags">${school.fasilitas.map((f) => `<span class="facility-tag">${escapeHtml(f)}</span>`).join('')}</div>`
    : '<p class="field__hint">Belum ada daftar fasilitas yang dicatat.</p>';

  const websiteHref = safeUrl(school.websiteResmi);
  const coordText = `${school.latitude.toFixed(6)}, ${school.longitude.toFixed(6)}`;

  // Ulasan live `school_reviews`
  const schoolReviews = state.reviewsBySchool.get(school.idSchool) || [];
  const stat = state.reviewStatsBySchool.get(school.idSchool);
  let reviewsHtml = '';
  if (schoolReviews.length > 0 && stat) {
    const distRows = [5, 4, 3, 2, 1].map((star) => {
      const cnt = stat.dist[star] || 0;
      const pct = Math.round((cnt / stat.count) * 100);
      return `
        <div class="dist-row tabular">
          <span>${star}★</span>
          <div class="bar-track" style="height:6px;"><div class="bar-fill bar-fill--amber" style="width:${pct}%"></div></div>
          <span style="text-align:right;">${cnt}</span>
        </div>
      `;
    }).join('');

    const reviewItems = schoolReviews.map((rev) => {
      const isAdminAuthor = rev.authorRole === 'admin';
      const badgeText = isAdminAuthor
        ? 'Operator Terverifikasi'
        : `Lv. ${rev.authorLevel} · ${rev.authorBadgeTitle}`;
      return `
        <article class="review-item">
          <div class="review-item__head">
            <div class="review-author">
              ${renderAvatarHtml({
                name: rev.authorName,
                photoUrl: rev.authorPhotoUrl,
                level: rev.authorLevel,
                isAdmin: isAdminAuthor,
                sizeClass: 'avatar-sm',
              })}
              <div>
                <div class="review-author__name">${escapeHtml(rev.authorName)}</div>
                <div class="review-author__sub">${escapeHtml(rev.reviewerStatus)} &middot; ${escapeHtml(badgeText)}</div>
              </div>
            </div>
            <div style="text-align:right;">
              ${renderStarsHtml(rev.rating, 13)}
              <div class="review-author__sub tabular">${escapeHtml(formatRelativeTimeId(rev.updatedAt))}${rev.isEdited ? ' · diedit' : ''}</div>
            </div>
          </div>
          <p class="review-item__body">${escapeHtml(rev.komentar)}</p>
        </article>
      `;
    }).join('');

    reviewsHtml = `
      <div class="review-summary">
        <div class="review-summary__score tabular">
          <div class="review-summary__big">${formatDecimalId(stat.average, 1)}</div>
          <div style="margin-top:4px;">${renderStarsHtml(stat.average, 13)}</div>
          <div class="review-summary__count">${formatNumberId(stat.count)} ulasan</div>
        </div>
        <div>${distRows}</div>
      </div>
      <div>${reviewItems}</div>
    `;
  } else {
    reviewsHtml = `
      <p class="field__hint" style="margin:0;">
        Belum ada ulasan. Tulis ulasan lewat aplikasi Android Ayo Sekolah.
      </p>
    `;
  }

  bodyEl.innerHTML = `
    ${galleryHtml}

    <div class="detail-metrics tabular">
      <div class="detail-metric">
        <span class="detail-metric__label">Akreditasi</span>
        <div class="detail-metric__val">${escapeHtml(school.akreditasi || '—')}</div>
      </div>
      <div class="detail-metric">
        <span class="detail-metric__label">Passing Grade</span>
        <div class="detail-metric__val">${escapeHtml(passingGradeLabel)}</div>
      </div>
      <div class="detail-metric">
        <span class="detail-metric__label">Total Kuota</span>
        <div class="detail-metric__val">${formatNumberId(school.totalKuota)}</div>
      </div>
    </div>

    <div class="detail-block" style="margin-top:0;">
      <h3 class="detail-block__title">Lokasi &amp; Informasi Posko PPDB</h3>
      <p style="margin:0 0 10px;font-size:13.5px;color:var(--text-secondary);line-height:1.6;">
        ${escapeHtml(school.alamatPosko || `${school.kecamatan ? `Kec. ${school.kecamatan}, ` : ''}${school.kabupaten}`)}
      </p>
      <div style="display:flex;align-items:center;gap:10px;flex-wrap:wrap;font-size:12.5px;color:var(--text-muted);">
        <button type="button" id="copy-coord-btn" class="pill mono tabular" style="cursor:pointer;" title="Klik untuk menyalin koordinat">
          ${escapeHtml(coordText)}
        </button>
        ${websiteHref ? `<a href="${escapeHtml(websiteHref)}" target="_blank" rel="noopener" class="pill pill--accent">Situs resmi sekolah &nearr;</a>` : ''}
      </div>
    </div>

    <div class="detail-block">
      <h3 class="detail-block__title">Distribusi Kuota 4 Jalur PPDB</h3>
      <div class="bar-list">${kuotaBarsHtml}</div>
    </div>

    <div class="detail-block">
      <h3 class="detail-block__title">Fasilitas Sekolah (${formatNumberId(school.fasilitas.length)})</h3>
      ${fasilitasHtml}
    </div>

    <div class="detail-block">
      <h3 class="detail-block__title">Ulasan Pengguna</h3>
      ${reviewsHtml}
    </div>
  `;

  if (resetScroll) bodyEl.scrollTop = 0;

  document.getElementById('copy-coord-btn')?.addEventListener('click', () => {
    copyToClipboard(coordText, `Koordinat ${school.namaSekolah} disalin.`);
  });

  // Buka lightbox saat foto utama diklik
  const mainPhotoWrap = document.getElementById('detail-main-photo-wrap');
  const openLb = () => {
    if (gallery.length > 0) openLightbox(gallery, state.activeGalleryIndex);
  };
  mainPhotoWrap?.addEventListener('click', openLb);
  mainPhotoWrap?.addEventListener('keydown', (e) => {
    if (e.key === 'Enter' || e.key === ' ') {
      e.preventDefault();
      openLb();
    }
  });

  // Bind thumbnail klik
  bodyEl.querySelectorAll('[data-gallery-idx]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const idx = Number.parseInt(btn.getAttribute('data-gallery-idx') || '0', 10);
      const selected = gallery[idx];
      if (!selected) return;
      state.activeGalleryIndex = idx;

      const mainImg = document.getElementById('detail-main-photo');
      const caption = document.getElementById('detail-photo-caption');
      const zoomHint = mainPhotoWrap?.querySelector('.detail-gallery__zoom-hint');
      if (mainImg) {
        mainImg.src = selected.fotoUrl;
        mainImg.alt = selected.nama;
      }
      if (caption) {
        caption.innerHTML = `<strong>${escapeHtml(selected.nama)}</strong>${selected.keterangan ? ` — ${escapeHtml(selected.keterangan)}` : ''}`;
      }
      if (zoomHint) {
        zoomHint.innerHTML = `
          <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" aria-hidden="true"><circle cx="11" cy="11" r="8"/><path d="m21 21-4.3-4.3"/><path d="M11 8v6"/><path d="M8 11h6"/></svg>
          Perbesar (${idx + 1}/${gallery.length})
        `;
      }
      bodyEl.querySelectorAll('[data-gallery-idx]').forEach((t, i) => {
        t.classList.toggle('is-active', i === idx);
      });
    });
  });

  const mapsUrl = buildGoogleMapsDirectionsUrl(school);
  const portalUrl = safeUrl(school.urlPortalPpdb);
  footerEl.innerHTML = `
    <button type="button" class="btn btn--ghost btn--sm" data-close-detail-drawer>Tutup</button>
    <button type="button" class="btn btn--soft btn--sm" id="drawer-check-advisor-btn">
      Cek Peluang 4 Jalur
    </button>
    ${
      portalUrl
        ? `<a href="${escapeHtml(portalUrl)}" target="_blank" rel="noopener" class="btn btn--secondary btn--sm">Portal PPDB &nearr;</a>`
        : ''
    }
    <a href="${escapeHtml(mapsUrl)}" target="_blank" rel="noopener" class="btn btn--primary btn--sm">
      <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
        <polygon points="3 11 22 2 13 21 11 13 3 11"/>
      </svg>
      Rute Maps
    </a>
  `;

  document.getElementById('drawer-check-advisor-btn')?.addEventListener('click', () => {
    closeSchoolDetailDrawer();
    jumpToAdvisorForSchool(school.idSchool);
  });
}

function initLightbox() {
  const lb = document.getElementById('photo-lightbox');
  if (!lb) return;

  lb.addEventListener('click', (e) => {
    if (e.target === lb || e.target.closest('[data-close-lightbox]')) {
      closeLightbox();
    }
  });

  document.getElementById('lightbox-prev')?.addEventListener('click', () => stepLightbox(-1));
  document.getElementById('lightbox-next')?.addEventListener('click', () => stepLightbox(1));

  document.addEventListener('keydown', (e) => {
    if (lb.hidden) return;
    if (e.key === 'Escape') closeLightbox();
    else if (e.key === 'ArrowLeft') stepLightbox(-1);
    else if (e.key === 'ArrowRight') stepLightbox(1);
  });
}

function openLightbox(items, startIndex = 0) {
  const lb = document.getElementById('photo-lightbox');
  if (!lb || !Array.isArray(items) || items.length === 0) return;

  state.lightboxItems = items;
  state.lightboxIndex = Math.max(0, Math.min(startIndex, items.length - 1));
  renderLightboxImage();

  lb.hidden = false;
  window.requestAnimationFrame(() => {
    lb.classList.add('is-open');
    syncBodyScrollLock();
  });
}

function closeLightbox() {
  const lb = document.getElementById('photo-lightbox');
  if (!lb) return;
  lb.classList.remove('is-open');
  syncBodyScrollLock();
  window.setTimeout(() => {
    if (!lb.classList.contains('is-open')) lb.hidden = true;
  }, 220);
}

function stepLightbox(delta) {
  const len = state.lightboxItems.length;
  if (len <= 1) return;
  state.lightboxIndex = (state.lightboxIndex + delta + len) % len;
  renderLightboxImage();
}

function renderLightboxImage() {
  const item = state.lightboxItems[state.lightboxIndex];
  if (!item) return;

  const img = document.getElementById('lightbox-img');
  const cap = document.getElementById('lightbox-caption');
  const counter = document.getElementById('lightbox-counter');
  const prevBtn = document.getElementById('lightbox-prev');
  const nextBtn = document.getElementById('lightbox-next');

  if (img) {
    img.src = item.fotoUrl;
    img.alt = item.nama;
  }
  if (cap) {
    cap.innerHTML = `<strong>${escapeHtml(item.nama)}</strong>${item.keterangan ? ` — ${escapeHtml(item.keterangan)}` : ''}`;
  }
  if (counter) {
    counter.textContent = `${state.lightboxIndex + 1} / ${state.lightboxItems.length}`;
  }
  const hasMulti = state.lightboxItems.length > 1;
  prevBtn?.classList.toggle('hidden', !hasMulti);
  nextBtn?.classList.toggle('hidden', !hasMulti);
}

/* =========================================================================
 * Pusat Unduh Android & Timeline Riwayat Versi (GitHub Releases API Anti-404)
 * ========================================================================= */

function findApkAsset(releaseObj) {
  if (!releaseObj || !Array.isArray(releaseObj.assets)) return null;
  return (
    releaseObj.assets.find(
      (asset) =>
        typeof asset?.name === 'string' &&
        asset.name.toLowerCase().endsWith('.apk') &&
        safeUrl(asset.browser_download_url),
    ) || null
  );
}

async function fetchGitHubReleases() {
  const candidates = [
    { slug: GITHUB_CONFIG.repo, url: GITHUB_CONFIG.releasesApiUrl },
    { slug: GITHUB_CONFIG.fallbackRepo, url: GITHUB_CONFIG.fallbackReleasesApiUrl },
  ];

  let releases = null;
  let resolvedSlug = GITHUB_CONFIG.repo;

  for (const candidate of candidates) {
    try {
      const response = await fetch(candidate.url, {
        headers: { Accept: 'application/vnd.github+json' },
      });
      if (!response.ok) continue;
      const json = await response.json();
      if (Array.isArray(json)) {
        releases = json;
        resolvedSlug = candidate.slug;
        break;
      }
    } catch {
      // Coba kandidat berikutnya
    }
  }

  state.resolvedRepoSlug = resolvedSlug;
  state.githubReleasesByTag.clear();

  if (Array.isArray(releases)) {
    for (const rel of releases) {
      const tag = String(rel?.tag_name || '').trim();
      if (tag) state.githubReleasesByTag.set(tag.toLowerCase(), rel);
    }
    state.githubFetchStatus = releases.length > 0 ? 'live' : 'empty';
  } else {
    state.githubFetchStatus = 'error';
  }

  renderReleaseSection();
}

function resolveReleaseDownload(entry) {
  const ghRel = state.githubReleasesByTag.get(entry.tag.toLowerCase()) || null;
  const apkAsset = findApkAsset(ghRel);
  const tagPageUrl = safeUrl(ghRel?.html_url) || buildGitHubTagUrl(entry.tag, state.resolvedRepoSlug);

  if (apkAsset) {
    return {
      hasApk: true,
      url: safeUrl(apkAsset.browser_download_url),
      fileName: apkAsset.name || entry.apkName,
      sizeLabel: formatFileSize(apkAsset.size, entry.estimatedSizeLabel),
      dateLabel: formatDateId(ghRel?.published_at || entry.releaseDate),
      tagPageUrl,
    };
  }

  return {
    hasApk: false,
    url: tagPageUrl,
    fileName: entry.apkName,
    sizeLabel: entry.estimatedSizeLabel,
    dateLabel: formatDateId(ghRel?.published_at || entry.releaseDate),
    tagPageUrl,
  };
}

function renderReleaseSection() {
  const latest = RELEASE_CATALOG[0];
  const latestInfo = resolveReleaseDownload(latest);
  const cleanSize = latestInfo.sizeLabel.replace(/^~/, '');

  const allReleasesLink = document.getElementById('all-releases-link');
  if (allReleasesLink) {
    allReleasesLink.href = buildGitHubReleasesUrl(state.resolvedRepoSlug);
  }

  const heroBtn = document.getElementById('hero-download-btn');
  const heroLabel = document.getElementById('hero-download-label');
  const qrDesc = document.getElementById('hero-qr-desc');
  const qrStatus = document.getElementById('hero-qr-status');

  if (latestInfo.hasApk) {
    if (heroBtn) {
      heroBtn.href = latestInfo.url;
      heroBtn.setAttribute('download', latestInfo.fileName);
    }
    if (heroLabel) {
      heroLabel.textContent = `Unduh APK (${latest.version} · ${cleanSize})`;
    }
    if (qrDesc) {
      qrDesc.textContent = `${latestInfo.fileName} (${cleanSize}).`;
    }
    if (qrStatus) {
      qrStatus.innerHTML = '<span class="status-dot" aria-hidden="true"></span>APK siap unduh';
    }
    state.currentQrPill = `${latest.tag} · ${cleanSize}`;
    state.currentQrCaption = `Pindai QR ini untuk mengunduh ${latestInfo.fileName} (${cleanSize}).`;
    renderHeroQr(latestInfo.url);
  } else {
    if (heroBtn) {
      heroBtn.href = '#unduh';
      heroBtn.removeAttribute('download');
    }
    if (heroLabel) {
      heroLabel.textContent = `Unduh APK (${latest.version})`;
    }
    if (qrDesc) {
      qrDesc.textContent = `Buka halaman rilis ${latest.tag} di GitHub.`;
    }
    if (qrStatus) {
      qrStatus.innerHTML = state.githubFetchStatus === 'loading'
        ? '<span class="status-dot status-dot--amber" aria-hidden="true"></span>Mengecek rilis…'
        : '<span class="status-dot" aria-hidden="true"></span>Tautan GitHub';
    }
    state.currentQrPill = `${latest.tag} · ${cleanSize}`;
    state.currentQrCaption = `Pindai QR ini untuk membuka halaman rilis ${latest.tag} di GitHub.`;
    renderHeroQr(latestInfo.tagPageUrl);
  }

  const latestSizeEl = document.getElementById('latest-size');
  const latestDateEl = document.getElementById('latest-date');
  const latestBtn = document.getElementById('latest-download-btn');
  const latestBtnText = document.getElementById('latest-download-text');
  const latestHint = document.getElementById('latest-status-hint');

  if (latestSizeEl) latestSizeEl.textContent = cleanSize;
  if (latestDateEl) latestDateEl.textContent = latestInfo.dateLabel;

  if (latestBtn && latestBtnText) {
    latestBtn.href = latestInfo.url;
    if (latestInfo.hasApk) {
      latestBtn.setAttribute('download', latestInfo.fileName);
      latestBtn.removeAttribute('target');
      latestBtnText.textContent = `Unduh ${latest.version} (${cleanSize})`;
    } else {
      latestBtn.removeAttribute('download');
      latestBtn.setAttribute('target', '_blank');
      latestBtnText.textContent = `Buka Rilis ${latest.version} di GitHub`;
    }
  }

  if (latestHint) {
    if (latestInfo.hasApk) {
      latestHint.innerHTML = `File <code>${escapeHtml(latestInfo.fileName)}</code> (${escapeHtml(cleanSize)}) siap diunduh dari GitHub Releases.`;
    } else if (state.githubFetchStatus === 'loading') {
      latestHint.innerHTML = `Mengecek file <code>${escapeHtml(latest.apkName)}</code> di GitHub Releases…`;
    } else {
      latestHint.innerHTML = `File <code>${escapeHtml(latest.apkName)}</code> belum dilampirkan. Tombol diarahkan ke tag <code>${escapeHtml(latest.tag)}</code> di GitHub.`;
    }
  }

  const apiStatusEl = document.getElementById('github-api-status');
  if (apiStatusEl) {
    if (state.githubFetchStatus === 'live') {
      const apkCount = RELEASE_CATALOG.filter((item) => resolveReleaseDownload(item).hasApk).length;
      apiStatusEl.innerHTML = apkCount > 0
        ? `<span class="status-dot" aria-hidden="true"></span>GitHub Releases (${apkCount} APK siap)`
        : '<span class="status-dot" aria-hidden="true"></span>GitHub Releases terhubung';
    } else if (state.githubFetchStatus === 'empty') {
      apiStatusEl.innerHTML = '<span class="status-dot" aria-hidden="true"></span>Tautan langsung ke tag GitHub';
    } else if (state.githubFetchStatus === 'error') {
      apiStatusEl.innerHTML = '<span class="status-dot status-dot--amber" aria-hidden="true"></span>Menampilkan arsip lokal';
    }
  }

  renderReleaseAccordion();
}

function renderReleaseAccordion() {
  const accordion = document.getElementById('release-accordion');
  if (!accordion) return;

  accordion.innerHTML = RELEASE_CATALOG.map((entry) => {
    const info = resolveReleaseDownload(entry);
    const isOpen = state.openAccordionTag === entry.tag;
    const badgeLabel = entry.isLatest ? 'Terbaru' : entry.badge;
    const pillClass = entry.isLatest ? 'pill pill--accent' : 'pill';

    const actionBtn = info.hasApk
      ? `<a href="${escapeHtml(info.url)}" download="${escapeHtml(info.fileName)}" class="btn ${entry.isLatest ? 'btn--primary' : 'btn--secondary'} btn--sm">
           <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="15" x2="12" y2="3"/></svg>
           Unduh ${escapeHtml(entry.version)} (${escapeHtml(info.sizeLabel)})
         </a>`
      : `<a href="${escapeHtml(info.tagPageUrl)}" target="_blank" rel="noopener" class="btn ${entry.isLatest ? 'btn--primary' : 'btn--secondary'} btn--sm">
           Lihat di GitHub
           <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"/><polyline points="15 3 21 3 21 9"/><line x1="10" y1="14" x2="21" y2="3"/></svg>
         </a>`;

    const fileNote = info.hasApk
      ? `${escapeHtml(info.fileName)} · APK siap diunduh`
      : `${escapeHtml(entry.apkName)} · estimasi ${escapeHtml(entry.estimatedSizeLabel)}`;

    return `
      <div class="accordion-item ${entry.isLatest ? 'is-latest' : ''} ${isOpen ? 'is-open' : ''}" data-release-tag="${escapeHtml(entry.tag)}">
        <button type="button" class="accordion-trigger" aria-expanded="${isOpen}" aria-controls="panel-${escapeHtml(entry.tag)}">
          <div class="accordion-trigger__left">
            <span class="accordion-version tabular">${escapeHtml(entry.version)}</span>
            <span class="accordion-tag mono">${escapeHtml(entry.tag)}</span>
            <span class="${pillClass}">${escapeHtml(badgeLabel)}</span>
            <span class="accordion-summary">${escapeHtml(entry.headline)}</span>
          </div>
          <div class="accordion-trigger__right tabular">
            <span class="accordion-date-col">${escapeHtml(info.dateLabel)}</span>
            <span>${escapeHtml(info.sizeLabel)}</span>
            <svg class="accordion-chevron" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
              <polyline points="6 9 12 15 18 9"/>
            </svg>
          </div>
        </button>
        <div id="panel-${escapeHtml(entry.tag)}" class="accordion-panel">
          <div class="accordion-panel__clip">
            <div class="accordion-panel__inner">
              <div>
                <p style="margin:0 0 10px;font-size:13.5px;font-weight:700;color:var(--text);">
                  ${escapeHtml(entry.headline)}
                </p>
                <ul class="changelog-list">
                  ${entry.highlights.map((h) => `<li>${escapeHtml(h)}</li>`).join('')}
                </ul>
              </div>
              <div class="accordion-panel__actions">
                ${actionBtn}
                <span class="accordion-panel__file tabular">${fileNote}</span>
                ${!entry.isLatest ? '<span class="accordion-panel__file">Pakai v2.3.1 untuk fitur terbaru.</span>' : ''}
              </div>
            </div>
          </div>
        </div>
      </div>
    `;
  }).join('');

  accordion.querySelectorAll('.accordion-trigger').forEach((trigger) => {
    trigger.addEventListener('click', () => {
      const item = trigger.closest('.accordion-item');
      if (!item) return;
      const tag = item.getAttribute('data-release-tag');
      const willOpen = !item.classList.contains('is-open');

      accordion.querySelectorAll('.accordion-item').forEach((other) => {
        other.classList.remove('is-open');
        other.querySelector('.accordion-trigger')?.setAttribute('aria-expanded', 'false');
      });

      if (willOpen) {
        item.classList.add('is-open');
        trigger.setAttribute('aria-expanded', 'true');
        state.openAccordionTag = tag;
      } else {
        state.openAccordionTag = null;
      }
    });
  });
}

function bindShaCopyButton() {
  const latest = RELEASE_CATALOG[0];
  const shaEl = document.getElementById('latest-sha256');
  const btn = document.getElementById('copy-sha-btn');
  if (shaEl && latest.sha256) {
    shaEl.textContent = `SHA-256: ${latest.sha256.slice(0, 14)}…${latest.sha256.slice(-8)}`;
  }
  btn?.addEventListener('click', () => {
    copyToClipboard(latest.sha256, 'Hash SHA-256 v2.3.1 berhasil disalin.');
  });
}
