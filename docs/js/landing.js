/**
 * Logika halaman publik Ayo Sekolah (`docs/index.html`):
 * - Sinkronisasi real-time koleksi `schools` & `school_reviews` dari Cloud Firestore
 *   dengan fallback aman ke `data/schools-fallback.json`
 * - Peta interaktif Leaflet.js (OpenStreetMap, Esri World Street, Esri Satelit)
 * - Filter 15 Kabupaten/Kota, Jenjang (SD/SMP/SMA/SMK), & pencarian
 * - Modal detail sekolah (galeri foto asli Cloudinary, kuota 4 jalur, ulasan 5★–1★, rute Maps)
 * - Pusat unduh Android & accordion riwayat versi dinamis via GitHub Releases API (anti-404)
 * - QR Code siap pindai untuk rilis terbaru v2.3.1-uas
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
  buildGoogleMapsDirectionsUrl,
  copyToClipboard,
  escapeHtml,
  formatDateId,
  formatDecimalId,
  formatFileSize,
  formatNumberId,
  formatRelativeTimeId,
  getInitials,
  initScrollReveal,
  initTheme,
  normalizeReview,
  normalizeSchool,
  renderStarsHtml,
  safeUrl,
  shortKabupaten,
} from './theme.js';

/* =========================================================================
 * State Aplikasi Publik
 * ========================================================================= */

const state = {
  schools: [],
  reviews: [],
  reviewsBySchool: new Map(),
  reviewStatsBySchool: new Map(),
  dataSource: 'loading', // 'firestore' | 'fallback'
  filters: {
    search: '',
    kabupaten: '',
    jenjang: '',
  },
  mobileView: 'map',
  activeLayerKey: 'osm',
  activeSchoolId: null,
  activeGalleryIndex: 0,
  resolvedRepoSlug: GITHUB_CONFIG.repo,
  githubReleasesByTag: new Map(),
  githubFetchStatus: 'loading', // 'live' | 'empty' | 'error'
  openAccordionTag: GITHUB_CONFIG.latestTag,
};

let mapInstance = null;
let tileLayers = {};
let activeTileLayer = null;
let markersLayer = null;
const markerBySchoolId = new Map();

/* =========================================================================
 * Inisialisasi
 * ========================================================================= */

document.addEventListener('DOMContentLoaded', () => {
  initTheme();
  initScrollReveal();
  initMobileNavigation();
  populateKabupatenSelect();
  initExplorerControls();
  initDetailModal();
  initPublicMap();

  // Render QR Code & katalog rilis statis seketika (anti-blank)
  const initialLatestTagUrl = buildGitHubTagUrl(GITHUB_CONFIG.latestTag, state.resolvedRepoSlug);
  renderHeroQr(initialLatestTagUrl);
  renderReleaseSection();
  bindShaCopyButton();

  // Muat data live secara paralel
  loadInitialData();
  fetchGitHubReleases();
});

/* =========================================================================
 * Navigasi Mobile & Smooth Active Link
 * ========================================================================= */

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
 * QR Code Rilis Terbaru (`qrcodejs`)
 * ========================================================================= */

function renderHeroQr(targetUrl) {
  const container = document.getElementById('hero-qr');
  if (!container) return;
  container.innerHTML = '';

  const safeTarget = safeUrl(targetUrl) || buildGitHubReleasesUrl(state.resolvedRepoSlug);
  if (typeof window.QRCode === 'function') {
    try {
      // eslint-disable-next-line no-new
      new window.QRCode(container, {
        text: safeTarget,
        width: 104,
        height: 104,
        colorDark: '#0F172A',
        colorLight: '#FFFFFF',
        correctLevel: window.QRCode.CorrectLevel.M,
      });
      return;
    } catch {
      // Lanjut ke fallback tautan
    }
  }

  container.innerHTML = `
    <a href="${escapeHtml(safeTarget)}" target="_blank" rel="noopener" style="font-size:11px;font-weight:700;color:#065F46;text-align:center;line-height:1.3;">
      Buka Rilis<br>v2.3.1
    </a>
  `;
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
  if (!label || !dot) return;

  if (mode === 'firestore') {
    label.textContent = 'Sinkron langsung Firestore';
    dot.classList.remove('status-dot--amber');
  } else if (mode === 'fallback') {
    label.textContent = 'Mode cadangan statis (24 sekolah)';
    dot.classList.add('status-dot--amber');
  } else {
    label.textContent = 'Memuat data Firestore…';
    dot.classList.add('status-dot--amber');
  }
}

async function loadInitialData() {
  // Timeout aman: jika Firestore lambat/terblokir jaringan, tampilkan fallback JSON dulu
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
          if (fallback.length > 0) {
            applySchoolsData(fallback, 'fallback');
          }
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

  // Muat koleksi `school_reviews` (public read, tanpa orderBy agar bebas composite index)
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
        // Fallback satu kali getDocs jika listener realtime gagal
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
  // Urutkan rapi berdasarkan urutan 15 kabupaten resmi lalu nama sekolah
  const regionOrder = new Map(LAMPUNG_REGIONS.map((r, idx) => [r.nama.toLowerCase(), idx]));
  state.schools = [...schools].sort((a, b) => {
    const ra = regionOrder.has(a.kabupaten.toLowerCase()) ? regionOrder.get(a.kabupaten.toLowerCase()) : 99;
    const rb = regionOrder.has(b.kabupaten.toLowerCase()) ? regionOrder.get(b.kabupaten.toLowerCase()) : 99;
    if (ra !== rb) return ra - rb;
    return a.namaSekolah.localeCompare(b.namaSekolah, 'id');
  });

  setDataSourceBadge(sourceMode);
  updateHeroStats();
  renderExplorer({ fitMap: true });

  // Segarkan modal jika sedang terbuka
  if (state.activeSchoolId) {
    const current = state.schools.find((s) => s.idSchool === state.activeSchoolId);
    if (current) renderSchoolDetailModal(current, false);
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

  updateHeroStats();
  if (state.schools.length > 0) {
    renderSchoolCards(getFilteredSchools());
  }
  if (state.activeSchoolId) {
    const current = state.schools.find((s) => s.idSchool === state.activeSchoolId);
    if (current) renderSchoolDetailModal(current, false);
  }
}

function updateHeroStats() {
  const schoolsCount = state.schools.length || 24;
  const uniqueRegions = new Set(
    state.schools.map((s) => s.kabupaten.trim().toLowerCase()).filter(Boolean),
  );
  const totalGalleryPhotos = state.schools.reduce((sum, school) => {
    if (school.galeriFasilitas.length > 0) return sum + school.galeriFasilitas.length;
    return sum + (school.fotoUtama ? 1 : 0);
  }, 0);

  const elSchools = document.getElementById('stat-schools');
  const elRegions = document.getElementById('stat-regions');
  const elPhotos = document.getElementById('stat-photos');
  const elReviews = document.getElementById('stat-reviews');

  if (elSchools) elSchools.textContent = formatNumberId(schoolsCount);
  if (elRegions) elRegions.textContent = formatNumberId(uniqueRegions.size || 15);
  if (elPhotos) elPhotos.textContent = `${formatNumberId(totalGalleryPhotos || 79)}`;
  if (elReviews) elReviews.textContent = formatNumberId(state.reviews.length);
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

  // Aktifkan zoom scroll halus saat peta diklik / difokuskan agar tidak mengganggu scroll halaman
  mapInstance.on('click', () => mapInstance.scrollWheelZoom.enable());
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
  markersLayer = window.L.layerGroup().addTo(mapInstance);

  // Switcher layer peta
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
      item.classList.toggle('is-active', item.getAttribute('data-layer') === key);
    });
  });

  // Delegasi klik tombol "Lihat Detail" di dalam popup Leaflet
  mapEl.addEventListener('click', (event) => {
    const btn = event.target.closest('[data-popup-school-id]');
    if (!btn) return;
    const id = btn.getAttribute('data-popup-school-id');
    const school = state.schools.find((s) => s.idSchool === id);
    if (school) openSchoolDetailModal(school);
  });

  document.getElementById('recenter-map-btn')?.addEventListener('click', () => {
    fitMapToSchools(getFilteredSchools());
  });
}

function renderMapMarkers(schools, { fitMap = false } = {}) {
  if (!mapInstance || !markersLayer || typeof window.L === 'undefined') return;

  markersLayer.clearLayers();
  markerBySchoolId.clear();

  for (const school of schools) {
    if (!Number.isFinite(school.latitude) || !Number.isFinite(school.longitude)) continue;
    if (school.latitude === 0 && school.longitude === 0) continue;

    const icon = window.L.divIcon({
      className: '',
      html: `<div class="school-pin" title="${escapeHtml(school.namaSekolah)}">${escapeHtml(school.jenjang)}</div>`,
      iconSize: [30, 30],
      iconAnchor: [15, 15],
      popupAnchor: [0, -16],
    });

    const photo = safeUrl(school.fotoUtama);
    const stat = state.reviewStatsBySchool.get(school.idSchool);
    const ratingText = stat && stat.count > 0
      ? ` · ★ ${formatDecimalId(stat.average, 1)} (${stat.count})`
      : '';

    const popupHtml = `
      <div class="map-popup">
        ${photo ? `<img class="map-popup__img" src="${escapeHtml(photo)}" alt="${escapeHtml(school.namaSekolah)}" loading="lazy">` : ''}
        <div class="map-popup__body">
          <h4 class="map-popup__title">${escapeHtml(school.namaSekolah)}</h4>
          <p class="map-popup__meta tabular">${escapeHtml(school.jenjang)} · Akreditasi ${escapeHtml(school.akreditasi)}${ratingText}<br>${escapeHtml(shortKabupaten(school.kabupaten))}</p>
          <button type="button" class="btn btn--primary map-popup__btn" data-popup-school-id="${escapeHtml(school.idSchool)}">
            Lihat Detail Sekolah
          </button>
        </div>
      </div>
    `;

    const marker = window.L.marker([school.latitude, school.longitude], { icon })
      .bindPopup(popupHtml, { maxWidth: 260 })
      .on('click', () => highlightSchoolCard(school.idSchool));

    marker.addTo(markersLayer);
    markerBySchoolId.set(school.idSchool, marker);
  }

  if (fitMap) {
    fitMapToSchools(schools);
  }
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
 * Filter & Daftar Kartu Sekolah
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

  // Toggle sliding Peta | Daftar pada layar mobile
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
      window.setTimeout(() => mapInstance.invalidateSize(), 60);
    }
  });
}

function getFilteredSchools() {
  const q = state.filters.search.toLowerCase();
  const kab = state.filters.kabupaten.toLowerCase();
  const jenjang = state.filters.jenjang.toUpperCase();

  return state.schools.filter((school) => {
    if (kab && school.kabupaten.toLowerCase() !== kab) return false;
    if (jenjang && school.jenjang.toUpperCase() !== jenjang) return false;
    if (q) {
      const hay = `${school.namaSekolah} ${school.kecamatan} ${school.kabupaten} ${school.npsn} ${school.alamatPosko}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });
}

function renderExplorer({ fitMap = false } = {}) {
  const filtered = getFilteredSchools();
  const hasActiveFilter = Boolean(
    state.filters.search || state.filters.kabupaten || state.filters.jenjang,
  );

  const resetBtn = document.getElementById('reset-filters-btn');
  if (resetBtn) resetBtn.classList.toggle('hidden', !hasActiveFilter);

  const countEl = document.getElementById('explorer-count');
  if (countEl) {
    const total = state.schools.length;
    const regionPart = state.filters.kabupaten
      ? ` di <strong>${escapeHtml(shortKabupaten(state.filters.kabupaten))}</strong>`
      : ' di Provinsi Lampung';
    countEl.innerHTML = `Menampilkan <strong>${formatNumberId(filtered.length)}</strong> dari ${formatNumberId(total)} sekolah${regionPart}`;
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
        <p class="empty-state__desc">Coba ubah kata kunci pencarian, kabupaten/kota, atau jenjang pendidikan.</p>
      </div>
    `;
    return;
  }

  const html = schools.map((school) => {
    const photo = safeUrl(school.fotoUtama);
    const stat = state.reviewStatsBySchool.get(school.idSchool);
    const ratingHtml = stat && stat.count > 0
      ? `<span class="school-card__rating tabular" title="Rata-rata ${formatDecimalId(stat.average, 1)} dari ${stat.count} ulasan">
           <svg width="13" height="13" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/></svg>
           ${formatDecimalId(stat.average, 1)} <span>(${stat.count})</span>
         </span>`
      : `<span class="school-card__rating tabular" style="color:var(--text-muted);font-weight:500;">Belum ada ulasan</span>`;

    const metaParts = [
      shortKabupaten(school.kabupaten),
      school.kecamatan ? `Kec. ${school.kecamatan}` : '',
      school.npsn ? `NPSN ${school.npsn}` : '',
    ].filter(Boolean);

    const photoCount = school.galeriFasilitas.length;
    const kuotaLabel = `${formatNumberId(school.totalKuota)} kursi`;
    const photoInfo = photoCount > 0 ? ` · ${photoCount} foto` : '';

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
          <span class="frosted-pill">${escapeHtml(school.jenjang)} &middot; Akreditasi ${escapeHtml(school.akreditasi)}</span>
        </div>
        <div class="school-card__body">
          <div class="school-card__row1">
            <h3 class="school-card__title">${escapeHtml(school.namaSekolah)}</h3>
            ${ratingHtml}
          </div>
          <div class="school-card__row2">${escapeHtml(metaParts.join(' · '))}</div>
          <div class="school-card__row3 tabular">
            <span>Kuota <strong>${escapeHtml(kuotaLabel)}</strong>${escapeHtml(photoInfo)}</span>
            <span class="school-card__link">
              Detail
              <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="m9 18 6-6-6-6"/></svg>
            </span>
          </div>
        </div>
      </article>
    `;
  }).join('');

  listEl.innerHTML = html;

  listEl.querySelectorAll('.school-card').forEach((card) => {
    const id = card.getAttribute('data-school-id');
    const open = () => {
      const found = state.schools.find((s) => s.idSchool === id);
      if (found) openSchoolDetailModal(found);
    };
    card.addEventListener('click', open);
    card.addEventListener('keydown', (event) => {
      if (event.key === 'Enter' || event.key === ' ') {
        event.preventDefault();
        open();
      }
    });
    card.addEventListener('mouseenter', () => {
      const marker = markerBySchoolId.get(id);
      const pin = marker?.getElement()?.querySelector('.school-pin');
      if (pin) pin.classList.add('is-active');
    });
    card.addEventListener('mouseleave', () => {
      const marker = markerBySchoolId.get(id);
      const pin = marker?.getElement()?.querySelector('.school-pin');
      if (pin) pin.classList.remove('is-active');
    });
  });
}

/* =========================================================================
 * Modal Detail Sekolah (Galeri Cloudinary, Kuota 4 Jalur, Ulasan Live)
 * ========================================================================= */

function initDetailModal() {
  const backdrop = document.getElementById('school-detail-modal');
  if (!backdrop) return;

  backdrop.addEventListener('click', (event) => {
    if (event.target === backdrop || event.target.closest('[data-close-modal]')) {
      closeSchoolDetailModal();
    }
  });

  document.addEventListener('keydown', (event) => {
    if (event.key === 'Escape' && !backdrop.hidden) {
      closeSchoolDetailModal();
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

function openSchoolDetailModal(school) {
  state.activeSchoolId = school.idSchool;
  state.activeGalleryIndex = 0;
  renderSchoolDetailModal(school, true);

  const backdrop = document.getElementById('school-detail-modal');
  if (!backdrop) return;
  backdrop.hidden = false;
  document.body.classList.add('modal-open');
  window.requestAnimationFrame(() => backdrop.classList.add('is-open'));
}

function closeSchoolDetailModal() {
  const backdrop = document.getElementById('school-detail-modal');
  if (!backdrop) return;
  backdrop.classList.remove('is-open');
  document.body.classList.remove('modal-open');
  state.activeSchoolId = null;
  window.setTimeout(() => {
    if (!state.activeSchoolId) backdrop.hidden = true;
  }, 210);
}

function renderSchoolDetailModal(school, resetScroll = true) {
  const titleEl = document.getElementById('detail-modal-title');
  const subtitleEl = document.getElementById('detail-modal-subtitle');
  const bodyEl = document.getElementById('detail-modal-body');
  const footerEl = document.getElementById('detail-modal-footer');
  if (!titleEl || !subtitleEl || !bodyEl || !footerEl) return;

  titleEl.textContent = school.namaSekolah;
  const subParts = [
    `${school.jenjang} ${school.status}`,
    school.npsn ? `NPSN ${school.npsn}` : '',
    school.kabupaten,
  ].filter(Boolean);
  subtitleEl.textContent = subParts.join(' · ');

  const gallery = buildSchoolGallery(school);
  const safeIdx = Math.min(state.activeGalleryIndex, Math.max(0, gallery.length - 1));
  const currentPhoto = gallery[safeIdx];

  const galleryHtml = gallery.length > 0
    ? `
      <div class="detail-gallery">
        <div class="detail-gallery__main">
          <img id="detail-main-photo" src="${escapeHtml(currentPhoto.fotoUrl)}" alt="${escapeHtml(currentPhoto.nama)}">
          ${school.isPhotoVerified ? '<span class="frosted-pill">Foto Asli Terverifikasi</span>' : ''}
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
    : `<div class="empty-state" style="padding:28px 16px;">
         <p class="empty-state__title">Foto asli belum tersedia</p>
         <p class="empty-state__desc">Dokumentasi foto fasilitas belum diunggah oleh Operator Sekolah.</p>
       </div>`;

  const passingGradeLabel = school.passingGrade > 0
    ? formatDecimalId(school.passingGrade, 1)
    : 'Non-nilai';

  const totalKuota = Math.max(1, school.totalKuota);
  const kuotaBarsHtml = PPDB_JALUR.map((jalur) => {
    const val = Number(school.kuota[jalur] || 0);
    const pct = school.totalKuota > 0 ? Math.round((val / totalKuota) * 100) : 0;
    return `
      <div class="bar-row">
        <div class="bar-row__top tabular">
          <span class="bar-row__label">Jalur ${escapeHtml(jalur)}</span>
          <span class="bar-row__val">${formatNumberId(val)} kursi (${pct}%)</span>
        </div>
        <div class="bar-track"><div class="bar-fill" style="width:${pct}%"></div></div>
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
      const avatar = safeUrl(rev.authorPhotoUrl);
      const badgeText = rev.authorRole === 'admin'
        ? 'Operator Terverifikasi'
        : `Lv. ${rev.authorLevel} · ${rev.authorBadgeTitle}`;
      return `
        <article class="review-item">
          <div class="review-item__head">
            <div class="review-author">
              <div class="avatar-sm">
                ${avatar ? `<img src="${escapeHtml(avatar)}" alt="${escapeHtml(rev.authorName)}" loading="lazy">` : escapeHtml(getInitials(rev.authorName))}
              </div>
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
        Belum ada ulasan untuk sekolah ini. Anda dapat menulis ulasan melalui aplikasi Android Ayo Sekolah.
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
        <div class="detail-metric__val">${formatNumberId(school.totalKuota)} kursi</div>
      </div>
    </div>

    <div class="detail-block" style="margin-top:0;">
      <h3 class="detail-block__title">Lokasi &amp; Informasi Posko PPDB</h3>
      <p style="margin:0 0 8px;font-size:13.5px;color:var(--text-secondary);line-height:1.55;">
        ${escapeHtml(school.alamatPosko || `${school.kecamatan ? `Kec. ${school.kecamatan}, ` : ''}${school.kabupaten}`)}
      </p>
      <div style="display:flex;align-items:center;gap:12px;flex-wrap:wrap;font-size:12.5px;color:var(--text-muted);">
        <span class="mono tabular">Koordinat: ${escapeHtml(coordText)}</span>
        ${websiteHref ? `<a href="${escapeHtml(websiteHref)}" target="_blank" rel="noopener" style="color:var(--accent-ink);font-weight:600;">Situs resmi sekolah &nearr;</a>` : ''}
      </div>
    </div>

    <div class="detail-block">
      <h3 class="detail-block__title">Distribusi Kuota 4 Jalur PPDB</h3>
      <div class="bar-list">${kuotaBarsHtml}</div>
    </div>

    <div class="detail-block">
      <h3 class="detail-block__title">Fasilitas Sekolah</h3>
      ${fasilitasHtml}
    </div>

    <div class="detail-block">
      <h3 class="detail-block__title">Ulasan Pengguna</h3>
      ${reviewsHtml}
    </div>
  `;

  if (resetScroll) bodyEl.scrollTop = 0;

  // Bind thumbnail klik
  bodyEl.querySelectorAll('[data-gallery-idx]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const idx = Number.parseInt(btn.getAttribute('data-gallery-idx') || '0', 10);
      const selected = gallery[idx];
      if (!selected) return;
      state.activeGalleryIndex = idx;

      const mainImg = document.getElementById('detail-main-photo');
      const caption = document.getElementById('detail-photo-caption');
      if (mainImg) {
        mainImg.src = selected.fotoUrl;
        mainImg.alt = selected.nama;
      }
      if (caption) {
        caption.innerHTML = `<strong>${escapeHtml(selected.nama)}</strong>${selected.keterangan ? ` — ${escapeHtml(selected.keterangan)}` : ''}`;
      }
      bodyEl.querySelectorAll('[data-gallery-idx]').forEach((t, i) => {
        t.classList.toggle('is-active', i === idx);
      });
    });
  });

  const mapsUrl = buildGoogleMapsDirectionsUrl(school);
  const portalUrl = safeUrl(school.urlPortalPpdb);
  footerEl.innerHTML = `
    <button type="button" class="btn btn--ghost btn--sm" data-close-modal>Tutup</button>
    ${
      portalUrl
        ? `<a href="${escapeHtml(portalUrl)}" target="_blank" rel="noopener" class="btn btn--secondary btn--sm">Portal Resmi PPDB &nearr;</a>`
        : ''
    }
    <a href="${escapeHtml(mapsUrl)}" target="_blank" rel="noopener" class="btn btn--primary btn--sm">
      <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
        <polygon points="3 11 22 2 13 21 11 13 3 11"/>
      </svg>
      Rute Google Maps
    </a>
  `;
}

/* =========================================================================
 * Pusat Unduh Android & Riwayat Versi (GitHub Releases API Anti-404)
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

  // Perbarui tautan halaman semua rilis
  const allReleasesLink = document.getElementById('all-releases-link');
  if (allReleasesLink) {
    allReleasesLink.href = buildGitHubReleasesUrl(state.resolvedRepoSlug);
  }

  // Perbarui tombol Hero & QR Code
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
      heroLabel.textContent = `Unduh ${latest.version} (${latestInfo.sizeLabel})`;
    }
    if (qrDesc) {
      qrDesc.textContent = `Pindai untuk mengunduh langsung ${latestInfo.fileName} (${latestInfo.sizeLabel}).`;
    }
    if (qrStatus) {
      qrStatus.innerHTML = '<span class="status-dot" aria-hidden="true"></span>APK siap diunduh langsung';
    }
    renderHeroQr(latestInfo.url);
  } else {
    if (heroBtn) {
      heroBtn.href = '#unduh';
      heroBtn.removeAttribute('download');
    }
    if (heroLabel) {
      heroLabel.textContent = `Unduh Versi Terbaru (${latest.version})`;
    }
    if (qrDesc) {
      qrDesc.textContent = `Arahkan kamera ponsel Android untuk membuka halaman rilis ${latest.tag} di GitHub.`;
    }
    if (qrStatus) {
      qrStatus.innerHTML = state.githubFetchStatus === 'loading'
        ? '<span class="status-dot status-dot--amber" aria-hidden="true"></span>Memeriksa aset GitHub Releases…'
        : '<span class="status-dot" aria-hidden="true"></span>Mengarah aman ke tag rilis GitHub';
    }
    renderHeroQr(latestInfo.tagPageUrl);
  }

  // Perbarui Kartu Sorotan Versi Terbaru
  const latestSizeEl = document.getElementById('latest-size');
  const latestDateEl = document.getElementById('latest-date');
  const latestBtn = document.getElementById('latest-download-btn');
  const latestBtnText = document.getElementById('latest-download-text');
  const latestHint = document.getElementById('latest-status-hint');

  if (latestSizeEl) latestSizeEl.textContent = latestInfo.sizeLabel;
  if (latestDateEl) latestDateEl.textContent = latestInfo.dateLabel;

  if (latestBtn && latestBtnText) {
    latestBtn.href = latestInfo.url;
    if (latestInfo.hasApk) {
      latestBtn.setAttribute('download', latestInfo.fileName);
      latestBtn.removeAttribute('target');
      latestBtnText.textContent = `Unduh ${latest.version} (.apk)`;
    } else {
      latestBtn.removeAttribute('download');
      latestBtn.setAttribute('target', '_blank');
      latestBtnText.textContent = `Buka Rilis ${latest.version} di GitHub`;
    }
  }

  if (latestHint) {
    if (latestInfo.hasApk) {
      latestHint.innerHTML = `Berkas resmi <code>${escapeHtml(latestInfo.fileName)}</code> (${escapeHtml(latestInfo.sizeLabel)}) tersedia langsung dari GitHub Releases.`;
    } else if (state.githubFetchStatus === 'loading') {
      latestHint.innerHTML = `Memeriksa ketersediaan berkas <code>${escapeHtml(latest.apkName)}</code> di GitHub Releases…`;
    } else {
      latestHint.innerHTML = `Berkas <code>${escapeHtml(latest.apkName)}</code> belum dilampirkan pada GitHub Releases. Tombol diarahkan aman ke halaman tag <code>${escapeHtml(latest.tag)}</code> agar bebas error 404.`;
    }
  }

  // Status sinkronisasi GitHub API di atas accordion
  const apiStatusEl = document.getElementById('github-api-status');
  if (apiStatusEl) {
    if (state.githubFetchStatus === 'live') {
      const apkCount = RELEASE_CATALOG.filter((item) => resolveReleaseDownload(item).hasApk).length;
      apiStatusEl.innerHTML = apkCount > 0
        ? `<span class="status-dot" aria-hidden="true"></span>Terhubung ke GitHub Releases (${apkCount} APK tersedia)`
        : `<span class="status-dot" aria-hidden="true"></span>Terhubung ke GitHub Releases (menunggu unggahan APK)`;
    } else if (state.githubFetchStatus === 'empty') {
      apiStatusEl.innerHTML = '<span class="status-dot" aria-hidden="true"></span>Terhubung ke GitHub · tautan diarahkan ke tag rilis';
    } else if (state.githubFetchStatus === 'error') {
      apiStatusEl.innerHTML = '<span class="status-dot status-dot--amber" aria-hidden="true"></span>Menampilkan arsip lokal · tautan aman ke GitHub';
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
      <div class="accordion-item ${isOpen ? 'is-open' : ''}" data-release-tag="${escapeHtml(entry.tag)}">
        <button type="button" class="accordion-trigger" aria-expanded="${isOpen}" aria-controls="panel-${escapeHtml(entry.tag)}">
          <div class="accordion-trigger__left">
            <span class="accordion-version tabular">${escapeHtml(entry.version)}</span>
            <span class="accordion-tag mono">${escapeHtml(entry.tag)}</span>
            <span class="${pillClass}">${escapeHtml(entry.badge)}</span>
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
          <div class="accordion-panel__inner">
            <div>
              <p style="margin:0 0 10px;font-size:13.5px;font-weight:600;color:var(--text);">
                ${escapeHtml(entry.headline)}
              </p>
              <ul class="changelog-list">
                ${entry.highlights.map((h) => `<li>${escapeHtml(h)}</li>`).join('')}
              </ul>
            </div>
            <div class="accordion-panel__actions">
              ${actionBtn}
              <span class="accordion-panel__file tabular">${fileNote}</span>
              ${!entry.isLatest ? '<span class="accordion-panel__file">Disarankan memakai v2.3.1 untuk penggunaan harian.</span>' : ''}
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
