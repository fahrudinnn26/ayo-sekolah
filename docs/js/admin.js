/**
 * Logika Portal Web Admin Ayo Sekolah (`docs/admin.html`):
 * - Proteksi akses ketat khusus `role == 'admin'` (verifikasi `users/{uid}`)
 * - Jika akun non-admin (`siswa`, `orang_tua`, atau anonim) masuk, segera `signOut`
 * - Sinkronisasi real-time Cloud Firestore: `schools`, `ppdb_registrations`, `school_reviews`
 * - Tab 1: CRUD Sekolah + Peta Coordinate Picker Leaflet (OSM/Esri/Satelit) + Upload Foto Cloudinary
 * - Tab 2: Validasi Draf PPDB (ubah `statusSeleksi` 1–4, `catatanOperator`, `validatedBy`)
 * - Tab 3: Moderasi Ulasan (`school_reviews`) dengan filter sekolah/rating & konfirmasi hapus
 */

import {
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signOut,
} from 'https://www.gstatic.com/firebasejs/13.4.0/firebase-auth.js';

import {
  collection,
  deleteDoc,
  deleteField,
  doc,
  getDoc,
  getDocs,
  limit,
  onSnapshot,
  query,
  setDoc,
  updateDoc,
} from 'https://www.gstatic.com/firebasejs/13.4.0/firebase-firestore.js';

import {
  auth,
  CLOUDINARY_CONFIG,
  COLLECTIONS,
  db,
  DEFAULT_PORTAL_URLS,
  isVerifiedCloudinaryUrl,
  LAMPUNG_REGIONS,
  MAP_LAYERS,
  PPDB_STAGES,
  QUERY_LIMITS,
} from './firebase-config.js';

import {
  escapeHtml,
  formatDateTimeId,
  formatDecimalId,
  formatDistanceMeters,
  formatNumberId,
  formatRelativeTimeId,
  getInitials,
  getStageInfo,
  initTheme,
  normalizeDraft,
  normalizeReview,
  normalizeSchool,
  renderStarsHtml,
  safeUrl,
  shortKabupaten,
  showToast,
} from './theme.js';

/* =========================================================================
 * State Admin Portal
 * ========================================================================= */

const state = {
  adminProfile: null,
  activeTab: 'schools', // 'schools' | 'drafts' | 'reviews'
  authNotice: '',
  isManualSignIn: false,
  schools: [],
  schoolById: new Map(),
  drafts: [],
  reviews: [],
  filters: {
    schoolSearch: '',
    schoolKab: '',
    schoolJenjang: '',
    draftSearch: '',
    draftStage: '',
    reviewSearch: '',
    reviewSchool: '',
    reviewRating: '',
  },
  // State modal form sekolah
  formGallery: [],
  formUploadingCount: 0,
  idCounter: 0,
  // Unsubscribe listener real-time Firestore
  unsubscribers: [],
  // Callback modal konfirmasi
  confirmAction: null,
};

let pickerMap = null;
let pickerTileLayers = {};
let pickerActiveTile = null;
let pickerMarker = null;
let pickerLayerKey = 'osm';

const TAB_TITLES = Object.freeze({
  schools: 'Kelola Sekolah',
  drafts: 'Validasi Draf PPDB',
  reviews: 'Moderasi Ulasan',
});

/* =========================================================================
 * Inisialisasi
 * ========================================================================= */

document.addEventListener('DOMContentLoaded', () => {
  initTheme();
  populateRegionSelects();
  initLoginForm();
  initSidebarAndTabs();
  initFilterControls();
  initSchoolFormModal();
  initDraftModal();
  initConfirmModal();
  initGlobalKeys();
  watchAuthSession();
});

function populateRegionSelects() {
  const filterSelect = document.getElementById('admin-school-kab');
  const formSelect = document.getElementById('sf-kabupaten');

  for (const region of LAMPUNG_REGIONS) {
    if (filterSelect) {
      const opt = document.createElement('option');
      opt.value = region.nama;
      opt.textContent = region.nama;
      filterSelect.appendChild(opt);
    }
    if (formSelect) {
      const opt = document.createElement('option');
      opt.value = region.nama;
      opt.textContent = region.nama;
      formSelect.appendChild(opt);
    }
  }
}

/* =========================================================================
 * Proteksi Autentikasi & Verifikasi `role == 'admin'`
 * ========================================================================= */

function showView(viewName) {
  document.getElementById('admin-splash')?.classList.toggle('hidden', viewName !== 'splash');
  document.getElementById('admin-login-view')?.classList.toggle('hidden', viewName !== 'login');
  document.getElementById('admin-dashboard-view')?.classList.toggle('hidden', viewName !== 'dashboard');
}

function setAuthAlert(htmlMessage) {
  const box = document.getElementById('auth-alert');
  const text = document.getElementById('auth-alert-text');
  if (!box || !text) return;
  if (!htmlMessage) {
    box.classList.add('hidden');
    text.innerHTML = '';
    return;
  }
  text.innerHTML = htmlMessage;
  box.classList.remove('hidden');
}

function friendlyAuthError(error) {
  const code = error?.code || '';
  switch (code) {
    case 'auth/invalid-email':
      return 'Format alamat email tidak valid. Periksa kembali penulisan email Anda.';
    case 'auth/invalid-credential':
    case 'auth/user-not-found':
    case 'auth/wrong-password':
      return 'Email atau kata sandi tidak sesuai. Silakan periksa kembali.';
    case 'auth/user-disabled':
      return 'Akun ini telah dinonaktifkan. Hubungi pengelola sistem.';
    case 'auth/too-many-requests':
      return 'Terlalu banyak percobaan masuk. Tunggu beberapa saat lalu coba lagi.';
    case 'auth/network-request-failed':
      return 'Tidak dapat terhubung ke server. Periksa koneksi internet Anda.';
    default:
      return `Gagal masuk ke akun (${escapeHtml(code || 'kesalahan tak terduga')}).`;
  }
}

function labelForRole(role) {
  switch (String(role || '').toLowerCase()) {
    case 'siswa':
      return 'Calon Siswa';
    case 'orang_tua':
      return 'Orang Tua / Wali';
    case 'tamu':
      return 'Pengunjung Tamu';
    case 'admin':
      return 'Admin / Operator Sekolah';
    default:
      return 'Pengguna Umum';
  }
}

function watchAuthSession() {
  onAuthStateChanged(auth, async (user) => {
    if (!user) {
      stopRealtimeListeners();
      state.adminProfile = null;
      showView('login');
      if (state.authNotice) {
        setAuthAlert(state.authNotice);
      }
      return;
    }

    // Tolak sesi anonim (Tamu)
    if (user.isAnonymous) {
      state.authNotice =
        '<strong>Akses khusus Operator.</strong> Sesi Tamu tidak dapat membuka Portal Web Admin. Silakan masuk menggunakan akun <strong>Admin / Operator Sekolah</strong> atau gunakan <a href="index.html#unduh" style="text-decoration:underline;font-weight:700;">aplikasi Android Ayo Sekolah</a>.';
      await safeSignOut();
      return;
    }

    // Verifikasi dokumen `users/{uid}` di Cloud Firestore
    try {
      const userSnap = await getDoc(doc(db, COLLECTIONS.users, user.uid));
      const data = userSnap.exists() ? userSnap.data() : null;
      const role = String(data?.role || '').trim().toLowerCase();

      if (!data || role !== 'admin') {
        const detectedLabel = data ? labelForRole(role) : 'belum terdaftar sebagai Operator';
        state.authNotice =
          `<strong>Akses ditolak (${escapeHtml(detectedLabel)}).</strong> Portal Web ini khusus untuk <strong>Admin / Operator Sekolah</strong>. Untuk Calon Siswa dan Orang Tua/Wali, silakan gunakan <a href="index.html#unduh" style="text-decoration:underline;font-weight:700;">aplikasi Android Ayo Sekolah</a>.`;
        await safeSignOut();
        return;
      }

      // Lulus verifikasi Admin!
      state.authNotice = '';
      setAuthAlert('');
      state.adminProfile = {
        uid: user.uid,
        nama: String(data.nama || user.displayName || 'Operator Sekolah').trim(),
        email: String(data.email || user.email || '').trim(),
        photoUrl: String(data.photoUrl || user.photoURL || '').trim(),
        role: 'admin',
      };

      renderAdminIdentity();
      showView('dashboard');
      startRealtimeListeners();

      if (state.isManualSignIn) {
        state.isManualSignIn = false;
        showToast(`Selamat datang, ${state.adminProfile.nama}.`, 'success');
      }
    } catch (err) {
      console.error('Gagal memverifikasi peran admin:', err);
      state.authNotice =
        'Gagal memverifikasi hak akses di Cloud Firestore. Periksa koneksi internet dan pastikan aturan keamanan sudah aktif, lalu coba lagi.';
      await safeSignOut();
    }
  });
}

async function safeSignOut() {
  stopRealtimeListeners();
  try {
    await signOut(auth);
  } catch {
    showView('login');
    if (state.authNotice) setAuthAlert(state.authNotice);
  }
}

function initLoginForm() {
  const form = document.getElementById('admin-login-form');
  const emailInput = document.getElementById('login-email');
  const passInput = document.getElementById('login-password');
  const submitBtn = document.getElementById('login-submit-btn');
  const toggleBtn = document.getElementById('toggle-password-btn');

  toggleBtn?.addEventListener('click', () => {
    if (!passInput) return;
    const isPassword = passInput.type === 'password';
    passInput.type = isPassword ? 'text' : 'password';
    toggleBtn.setAttribute('aria-label', isPassword ? 'Sembunyikan kata sandi' : 'Tampilkan kata sandi');
  });

  form?.addEventListener('submit', async (event) => {
    event.preventDefault();
    const email = (emailInput?.value || '').trim();
    const password = passInput?.value || '';

    state.authNotice = '';
    setAuthAlert('');

    if (!email || !password) {
      setAuthAlert('Email dan kata sandi wajib diisi.');
      return;
    }

    if (submitBtn) {
      submitBtn.disabled = true;
      submitBtn.innerHTML = '<span class="spinner" aria-hidden="true"></span> Memverifikasi akun…';
    }

    state.isManualSignIn = true;
    try {
      await signInWithEmailAndPassword(auth, email, password);
      if (passInput) passInput.value = '';
    } catch (error) {
      state.isManualSignIn = false;
      setAuthAlert(friendlyAuthError(error));
    } finally {
      if (submitBtn) {
        submitBtn.disabled = false;
        submitBtn.textContent = 'Masuk sebagai Operator';
      }
    }
  });

  document.getElementById('logout-btn')?.addEventListener('click', async () => {
    state.authNotice = '';
    setAuthAlert('');
    await safeSignOut();
    showToast('Anda telah keluar dari Portal Admin.', 'info');
  });
}

function renderAdminIdentity() {
  const profile = state.adminProfile;
  if (!profile) return;

  const nameEl = document.getElementById('admin-name');
  const avatarEl = document.getElementById('admin-avatar');
  if (nameEl) {
    nameEl.textContent = profile.nama;
    nameEl.title = profile.email;
  }
  if (avatarEl) {
    const photo = safeUrl(profile.photoUrl);
    avatarEl.innerHTML = photo
      ? `<img src="${escapeHtml(photo)}" alt="${escapeHtml(profile.nama)}">`
      : escapeHtml(getInitials(profile.nama));
  }
}

/* =========================================================================
 * Sinkronisasi Real-Time Firestore (`schools`, `ppdb_registrations`, `school_reviews`)
 * ========================================================================= */

function stopRealtimeListeners() {
  while (state.unsubscribers.length > 0) {
    const unsub = state.unsubscribers.pop();
    try {
      if (typeof unsub === 'function') unsub();
    } catch {
      // Abaikan
    }
  }
}

function setLiveBadge(ok) {
  const pill = document.getElementById('admin-live-pill');
  if (!pill) return;
  if (ok) {
    pill.className = 'pill pill--accent';
    pill.innerHTML = '<span class="status-dot" aria-hidden="true"></span>Sinkron Langsung';
  } else {
    pill.className = 'pill pill--amber';
    pill.innerHTML = '<span class="status-dot status-dot--amber" aria-hidden="true"></span>Koneksi Terganggu';
  }
}

function startRealtimeListeners() {
  stopRealtimeListeners();

  // 1. Koleksi `schools`
  const schoolsQ = query(collection(db, COLLECTIONS.schools), limit(QUERY_LIMITS.schools));
  const unsubSchools = onSnapshot(
    schoolsQ,
    (snapshot) => {
      setLiveBadge(true);
      const list = snapshot.docs.map((d) => normalizeSchool(d.data(), d.id));
      applySchools(list);
    },
    (error) => {
      console.error('Error listener schools:', error);
      setLiveBadge(false);
      showToast('Gagal menyinkronkan data sekolah dari Firestore.', 'error');
    },
  );

  // 2. Koleksi `ppdb_registrations` (tanpa orderBy agar bebas composite index)
  const draftsQ = collection(db, COLLECTIONS.registrations);
  const unsubDrafts = onSnapshot(
    draftsQ,
    (snapshot) => {
      setLiveBadge(true);
      const list = snapshot.docs
        .map((d) => normalizeDraft(d.data(), d.id))
        .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
      state.drafts = list;
      updateCountsAndKpis();
      renderDraftsTable();
    },
    (error) => {
      console.error('Error listener ppdb_registrations:', error);
      setLiveBadge(false);
      showToast('Gagal memuat draf PPDB. Pastikan akun memiliki peran admin.', 'error');
    },
  );

  // 3. Koleksi `school_reviews`
  const reviewsQ = query(collection(db, COLLECTIONS.reviews), limit(QUERY_LIMITS.reviews));
  const unsubReviews = onSnapshot(
    reviewsQ,
    (snapshot) => {
      setLiveBadge(true);
      const list = snapshot.docs
        .map((d) => normalizeReview(d.data(), d.id))
        .sort((a, b) => b.updatedAt.getTime() - a.updatedAt.getTime());
      state.reviews = list;
      updateCountsAndKpis();
      renderReviewsList();
    },
    (error) => {
      console.error('Error listener school_reviews:', error);
      setLiveBadge(false);
      showToast('Gagal memuat ulasan sekolah dari Firestore.', 'error');
    },
  );

  state.unsubscribers.push(unsubSchools, unsubDrafts, unsubReviews);
}

async function manualRefreshData() {
  const btn = document.getElementById('refresh-data-btn');
  if (btn) btn.disabled = true;
  try {
    const [schoolsSnap, draftsSnap, reviewsSnap] = await Promise.all([
      getDocs(query(collection(db, COLLECTIONS.schools), limit(QUERY_LIMITS.schools))),
      getDocs(collection(db, COLLECTIONS.registrations)),
      getDocs(query(collection(db, COLLECTIONS.reviews), limit(QUERY_LIMITS.reviews))),
    ]);
    applySchools(schoolsSnap.docs.map((d) => normalizeSchool(d.data(), d.id)));
    state.drafts = draftsSnap.docs
      .map((d) => normalizeDraft(d.data(), d.id))
      .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
    state.reviews = reviewsSnap.docs
      .map((d) => normalizeReview(d.data(), d.id))
      .sort((a, b) => b.updatedAt.getTime() - a.updatedAt.getTime());
    updateCountsAndKpis();
    renderDraftsTable();
    renderReviewsList();
    setLiveBadge(true);
    showToast('Seluruh data Firestore berhasil disegarkan.', 'success', 2200);
  } catch (err) {
    console.error('Refresh error:', err);
    setLiveBadge(false);
    showToast('Gagal menyegarkan data. Periksa koneksi internet Anda.', 'error');
  } finally {
    if (btn) btn.disabled = false;
  }
}

function applySchools(list) {
  const regionOrder = new Map(LAMPUNG_REGIONS.map((r, i) => [r.nama.toLowerCase(), i]));
  state.schools = [...list].sort((a, b) => {
    const ra = regionOrder.has(a.kabupaten.toLowerCase()) ? regionOrder.get(a.kabupaten.toLowerCase()) : 99;
    const rb = regionOrder.has(b.kabupaten.toLowerCase()) ? regionOrder.get(b.kabupaten.toLowerCase()) : 99;
    if (ra !== rb) return ra - rb;
    return a.namaSekolah.localeCompare(b.namaSekolah, 'id');
  });

  state.schoolById = new Map(state.schools.map((s) => [s.idSchool, s]));
  syncReviewSchoolFilter();
  updateCountsAndKpis();
  renderSchoolsTable();
  renderReviewsList();
}

function syncReviewSchoolFilter() {
  const select = document.getElementById('admin-review-school');
  if (!select) return;
  const prev = select.value;
  select.innerHTML = '<option value="">Semua Sekolah</option>';
  const sorted = [...state.schools].sort((a, b) => a.namaSekolah.localeCompare(b.namaSekolah, 'id'));
  for (const s of sorted) {
    const opt = document.createElement('option');
    opt.value = s.idSchool;
    opt.textContent = s.namaSekolah;
    select.appendChild(opt);
  }
  if (prev && state.schoolById.has(prev)) {
    select.value = prev;
  }
}

function updateCountsAndKpis() {
  const totalSchools = state.schools.length;
  const uniqueRegions = new Set(state.schools.map((s) => s.kabupaten.toLowerCase()).filter(Boolean)).size;
  const verifiedSchools = state.schools.filter((s) => s.isPhotoVerified).length;
  const totalPhotos = state.schools.reduce(
    (sum, s) => sum + (s.galeriFasilitas.length || (s.fotoUtama ? 1 : 0)),
    0,
  );

  const totalDrafts = state.drafts.length;
  const readyDrafts = state.drafts.filter((d) => d.statusSeleksi === 3).length;
  const doneDrafts = state.drafts.filter((d) => d.statusSeleksi === 4).length;

  const totalReviews = state.reviews.length;
  const avgRating = totalReviews > 0
    ? state.reviews.reduce((sum, r) => sum + r.rating, 0) / totalReviews
    : 0;

  setText('badge-count-schools', formatNumberId(totalSchools));
  setText('badge-count-drafts', formatNumberId(totalDrafts));
  setText('badge-count-reviews', formatNumberId(totalReviews));

  setText('kpi-schools', formatNumberId(totalSchools));
  setText('kpi-schools-sub', `${formatNumberId(uniqueRegions)} Kab/Kota tercakup`);

  setText('kpi-verified', `${formatNumberId(verifiedSchools)} / ${formatNumberId(totalSchools)}`);
  setText('kpi-verified-sub', `${formatNumberId(totalPhotos)} total foto galeri`);

  setText('kpi-drafts', formatNumberId(totalDrafts));
  setText('kpi-drafts-sub', `${formatNumberId(readyDrafts)} siap verifikasi · ${formatNumberId(doneDrafts)} selesai`);

  setText('kpi-reviews', totalReviews > 0 ? `★ ${formatDecimalId(avgRating, 1)}` : '—');
  setText('kpi-reviews-sub', `${formatNumberId(totalReviews)} ulasan tersimpan`);
}

function setText(id, value) {
  const el = document.getElementById(id);
  if (el) el.textContent = value;
}

/* =========================================================================
 * Sidebar & Navigasi Tab
 * ========================================================================= */

function initSidebarAndTabs() {
  const sidebar = document.getElementById('admin-sidebar');
  const scrim = document.getElementById('sidebar-scrim');
  const toggleBtn = document.getElementById('sidebar-toggle-btn');

  const closeSidebar = () => {
    sidebar?.classList.remove('is-open');
    scrim?.classList.remove('is-open');
  };

  toggleBtn?.addEventListener('click', () => {
    const open = !sidebar?.classList.contains('is-open');
    sidebar?.classList.toggle('is-open', open);
    scrim?.classList.toggle('is-open', open);
  });

  scrim?.addEventListener('click', closeSidebar);

  document.querySelectorAll('[data-admin-tab]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const tab = btn.getAttribute('data-admin-tab');
      if (!tab || !(tab in TAB_TITLES)) return;
      state.activeTab = tab;

      document.querySelectorAll('[data-admin-tab]').forEach((b) => {
        b.classList.toggle('is-active', b.getAttribute('data-admin-tab') === tab);
      });
      document.getElementById('tab-schools')?.classList.toggle('hidden', tab !== 'schools');
      document.getElementById('tab-drafts')?.classList.toggle('hidden', tab !== 'drafts');
      document.getElementById('tab-reviews')?.classList.toggle('hidden', tab !== 'reviews');
      setText('admin-page-title', TAB_TITLES[tab]);
      closeSidebar();
    });
  });

  document.getElementById('refresh-data-btn')?.addEventListener('click', manualRefreshData);
}

function initFilterControls() {
  document.getElementById('admin-school-search')?.addEventListener('input', (e) => {
    state.filters.schoolSearch = e.target.value.trim();
    renderSchoolsTable();
  });
  document.getElementById('admin-school-kab')?.addEventListener('change', (e) => {
    state.filters.schoolKab = e.target.value;
    renderSchoolsTable();
  });
  document.getElementById('admin-school-jenjang')?.addEventListener('change', (e) => {
    state.filters.schoolJenjang = e.target.value;
    renderSchoolsTable();
  });

  document.getElementById('admin-draft-search')?.addEventListener('input', (e) => {
    state.filters.draftSearch = e.target.value.trim();
    renderDraftsTable();
  });
  document.getElementById('admin-draft-stage')?.addEventListener('change', (e) => {
    state.filters.draftStage = e.target.value;
    renderDraftsTable();
  });

  document.getElementById('admin-review-search')?.addEventListener('input', (e) => {
    state.filters.reviewSearch = e.target.value.trim();
    renderReviewsList();
  });
  document.getElementById('admin-review-school')?.addEventListener('change', (e) => {
    state.filters.reviewSchool = e.target.value;
    renderReviewsList();
  });
  document.getElementById('admin-review-rating')?.addEventListener('change', (e) => {
    state.filters.reviewRating = e.target.value;
    renderReviewsList();
  });
}

/* =========================================================================
 * TAB 1 — TABEL KELOLA SEKOLAH
 * ========================================================================= */

function renderSchoolsTable() {
  const tbody = document.getElementById('admin-schools-tbody');
  if (!tbody) return;

  const q = state.filters.schoolSearch.toLowerCase();
  const kab = state.filters.schoolKab.toLowerCase();
  const jenjang = state.filters.schoolJenjang.toUpperCase();

  const filtered = state.schools.filter((s) => {
    if (kab && s.kabupaten.toLowerCase() !== kab) return false;
    if (jenjang && s.jenjang.toUpperCase() !== jenjang) return false;
    if (q) {
      const hay = `${s.namaSekolah} ${s.npsn} ${s.kecamatan} ${s.kabupaten}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  if (filtered.length === 0) {
    tbody.innerHTML = `
      <tr>
        <td colspan="6" style="text-align:center;color:var(--text-muted);padding:36px 16px;">
          Tidak ada sekolah yang cocok dengan filter saat ini.
        </td>
      </tr>
    `;
    return;
  }

  tbody.innerHTML = filtered.map((s) => {
    const thumb = safeUrl(s.fotoUtama);
    const photoCount = s.galeriFasilitas.length;
    const verifiedBadge = s.isPhotoVerified
      ? `<span class="pill pill--accent">Terverifikasi</span>`
      : `<span class="pill pill--amber">Belum terverifikasi</span>`;
    const pgLabel = s.passingGrade > 0 ? `PG ${formatDecimalId(s.passingGrade, 1)}` : 'Non-nilai';

    return `
      <tr>
        <td>
          <div class="table-school-cell">
            ${
              thumb
                ? `<img src="${escapeHtml(thumb)}" alt="" class="table-thumb" loading="lazy">`
                : `<div class="table-thumb table-thumb--empty">N/A</div>`
            }
            <div>
              <div class="table-primary">${escapeHtml(s.namaSekolah)}</div>
              <div class="table-sub mono tabular">NPSN ${escapeHtml(s.npsn || '—')}</div>
            </div>
          </div>
        </td>
        <td>
          <div class="table-primary">${escapeHtml(s.jenjang)} &middot; Akred. ${escapeHtml(s.akreditasi || '—')}</div>
          <div class="table-sub">${escapeHtml(s.status || 'Negeri')}</div>
        </td>
        <td>
          <div class="table-primary">${escapeHtml(shortKabupaten(s.kabupaten))}</div>
          <div class="table-sub">${s.kecamatan ? `Kec. ${escapeHtml(s.kecamatan)}` : '—'}</div>
        </td>
        <td class="tabular">
          <div class="table-primary">${formatNumberId(s.totalKuota)} kursi</div>
          <div class="table-sub">${escapeHtml(pgLabel)}</div>
        </td>
        <td>
          ${verifiedBadge}
          <div class="table-sub tabular" style="margin-top:4px;">${formatNumberId(photoCount)} foto galeri</div>
        </td>
        <td style="text-align:right;">
          <div class="table-actions">
            <button type="button" class="btn btn--secondary btn--sm" data-edit-school="${escapeHtml(s.idSchool)}">Edit</button>
            <button type="button" class="btn btn--danger-soft btn--sm" data-delete-school="${escapeHtml(s.idSchool)}">Hapus</button>
          </div>
        </td>
      </tr>
    `;
  }).join('');

  tbody.querySelectorAll('[data-edit-school]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const school = state.schoolById.get(btn.getAttribute('data-edit-school'));
      if (school) openSchoolFormModal(school);
    });
  });

  tbody.querySelectorAll('[data-delete-school]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const school = state.schoolById.get(btn.getAttribute('data-delete-school'));
      if (!school) return;
      openConfirmModal({
        title: 'Hapus Data Sekolah?',
        message: `Sekolah "${school.namaSekolah}" (NPSN ${school.npsn || '—'}) akan dihapus permanen dari Cloud Firestore dan langsung hilang dari aplikasi Android.`,
        confirmLabel: 'Hapus Sekolah',
        onConfirm: async () => {
          await deleteDoc(doc(db, COLLECTIONS.schools, school.idSchool));
          showToast(`"${school.namaSekolah}" berhasil dihapus.`, 'success');
        },
      });
    });
  });
}

/* =========================================================================
 * MODAL FORM SEKOLAH + MAP PICKER LEAFLET + UPLOAD CLOUDINARY
 * ========================================================================= */

function initSchoolFormModal() {
  const backdrop = document.getElementById('school-form-modal');
  const form = document.getElementById('school-form');

  document.getElementById('add-school-btn')?.addEventListener('click', () => {
    openSchoolFormModal(null);
  });

  backdrop?.addEventListener('click', (event) => {
    if (event.target === backdrop || event.target.closest('[data-close-school-modal]')) {
      closeSchoolFormModal();
    }
  });

  // Hitung total kuota live
  ['sf-kuota-zonasi', 'sf-kuota-prestasi', 'sf-kuota-afirmasi', 'sf-kuota-mutasi'].forEach((id) => {
    document.getElementById(id)?.addEventListener('input', updateFormTotalKuota);
  });

  // Sinkronisasi input manual lat/lng ke pin peta
  const syncManualCoords = () => {
    const lat = Number.parseFloat(document.getElementById('sf-lat')?.value || '');
    const lng = Number.parseFloat(document.getElementById('sf-lng')?.value || '');
    if (Number.isFinite(lat) && Number.isFinite(lng) && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180) {
      updatePickerMarker(lat, lng, { pan: true });
    }
  };
  document.getElementById('sf-lat')?.addEventListener('change', syncManualCoords);
  document.getElementById('sf-lng')?.addEventListener('change', syncManualCoords);

  // Tombol pusatkan peta ke Kab/Kota terpilih
  document.getElementById('sf-center-region-btn')?.addEventListener('click', () => {
    const kab = document.getElementById('sf-kabupaten')?.value || '';
    const region = LAMPUNG_REGIONS.find((r) => r.nama === kab) || LAMPUNG_REGIONS[0];
    setFormCoords(region.lat, region.lng, { zoom: 12 });
  });

  // Layer switcher pada peta picker
  document.getElementById('picker-map-layers')?.addEventListener('click', (event) => {
    const btn = event.target.closest('[data-picker-layer]');
    if (!btn || !pickerMap) return;
    const key = btn.getAttribute('data-picker-layer');
    if (!key || !pickerTileLayers[key] || key === pickerLayerKey) return;
    if (pickerActiveTile) pickerMap.removeLayer(pickerActiveTile);
    pickerActiveTile = pickerTileLayers[key];
    pickerActiveTile.addTo(pickerMap);
    pickerLayerKey = key;
    document.querySelectorAll('#picker-map-layers [data-picker-layer]').forEach((b) => {
      b.classList.toggle('is-active', b.getAttribute('data-picker-layer') === key);
    });
  });

  // Upload Foto Utama Cloudinary (klik & drag-and-drop)
  const mainFileInput = document.getElementById('sf-main-photo-file');
  const mainDropzone = document.getElementById('main-photo-dropzone');
  const mainUrlInput = document.getElementById('sf-foto-utama');

  mainFileInput?.addEventListener('change', async (event) => {
    const file = event.target.files?.[0];
    event.target.value = '';
    if (file) await handleMainPhotoUpload(file);
  });

  if (mainDropzone) {
    mainDropzone.addEventListener('dragover', (e) => {
      e.preventDefault();
      mainDropzone.classList.add('is-dragover');
    });
    mainDropzone.addEventListener('dragleave', () => {
      mainDropzone.classList.remove('is-dragover');
    });
    mainDropzone.addEventListener('drop', async (e) => {
      e.preventDefault();
      mainDropzone.classList.remove('is-dragover');
      const file = e.dataTransfer?.files?.[0];
      if (file) await handleMainPhotoUpload(file);
    });
  }

  mainUrlInput?.addEventListener('input', () => {
    renderMainPhotoPreview(mainUrlInput.value.trim());
  });

  document.getElementById('sf-remove-main-photo')?.addEventListener('click', () => {
    if (mainUrlInput) mainUrlInput.value = '';
    renderMainPhotoPreview('');
  });

  // Upload Foto Galeri Fasilitas Cloudinary
  const facFileInput = document.getElementById('sf-fac-file');
  facFileInput?.addEventListener('change', async (event) => {
    const file = event.target.files?.[0];
    event.target.value = '';
    if (file) await handleFacilityPhotoUpload(file);
  });

  // Submit form sekolah
  form?.addEventListener('submit', handleSchoolFormSubmit);
}

function ensurePickerMap(lat, lng, zoom = 14) {
  const el = document.getElementById('school-picker-map');
  if (!el || typeof window.L === 'undefined') return;

  if (!pickerMap) {
    pickerMap = window.L.map(el, {
      center: [lat, lng],
      zoom,
      zoomControl: true,
    });
    pickerTileLayers = {};
    for (const [key, cfg] of Object.entries(MAP_LAYERS)) {
      pickerTileLayers[key] = window.L.tileLayer(cfg.url, {
        attribution: cfg.attribution,
        maxZoom: cfg.maxZoom,
      });
    }
    pickerActiveTile = pickerTileLayers.osm;
    pickerActiveTile.addTo(pickerMap);
    pickerLayerKey = 'osm';

    const pinIcon = window.L.divIcon({
      className: '',
      html: '<div class="school-pin school-pin--picker" title="Seret atau klik peta untuk mengatur titik">&#9679;</div>',
      iconSize: [34, 34],
      iconAnchor: [17, 17],
    });

    pickerMarker = window.L.marker([lat, lng], {
      icon: pinIcon,
      draggable: true,
    }).addTo(pickerMap);

    pickerMarker.on('dragend', () => {
      const pos = pickerMarker.getLatLng();
      setCoordInputs(pos.lat, pos.lng);
    });

    pickerMap.on('click', (e) => {
      setFormCoords(e.latlng.lat, e.latlng.lng, { pan: false });
    });
  } else {
    pickerMap.setView([lat, lng], zoom, { animate: false });
    pickerMarker?.setLatLng([lat, lng]);
  }
}

function setCoordInputs(lat, lng) {
  const latEl = document.getElementById('sf-lat');
  const lngEl = document.getElementById('sf-lng');
  if (latEl) latEl.value = Number(lat).toFixed(6);
  if (lngEl) lngEl.value = Number(lng).toFixed(6);
}

function updatePickerMarker(lat, lng, { pan = false, zoom = null } = {}) {
  if (!pickerMap || !pickerMarker) return;
  pickerMarker.setLatLng([lat, lng]);
  if (zoom !== null) {
    pickerMap.setView([lat, lng], zoom, { animate: true });
  } else if (pan) {
    pickerMap.panTo([lat, lng], { animate: true });
  }
}

function setFormCoords(lat, lng, { pan = true, zoom = null } = {}) {
  setCoordInputs(lat, lng);
  updatePickerMarker(lat, lng, { pan, zoom });
}

function updateFormTotalKuota() {
  const sum =
    readNonNegativeInt('sf-kuota-zonasi') +
    readNonNegativeInt('sf-kuota-prestasi') +
    readNonNegativeInt('sf-kuota-afirmasi') +
    readNonNegativeInt('sf-kuota-mutasi');
  setText('sf-total-kuota', `Total: ${formatNumberId(sum)} kursi`);
}

function readNonNegativeInt(id) {
  const raw = Number.parseInt(document.getElementById(id)?.value || '0', 10);
  return Number.isFinite(raw) && raw > 0 ? raw : 0;
}

function openSchoolFormModal(existingSchool) {
  const isEdit = Boolean(existingSchool);
  setText('school-modal-title', isEdit ? `Edit ${existingSchool.namaSekolah}` : 'Tambah Sekolah Baru');
  setText(
    'school-modal-subtitle',
    isEdit
      ? `ID dokumen: ${existingSchool.idSchool} · Perubahan langsung sinkron ke Android.`
      : 'Data akan disimpan langsung ke koleksi Cloud Firestore schools.',
  );

  setVal('sf-id', existingSchool?.idSchool || '');
  setVal('sf-nama', existingSchool?.namaSekolah || '');
  setVal('sf-npsn', existingSchool?.npsn || '');
  setVal('sf-jenjang', existingSchool?.jenjang || 'SMA');
  setVal('sf-status', existingSchool?.status || 'Negeri');
  setVal('sf-akreditasi', existingSchool?.akreditasi || 'A');
  setVal('sf-kabupaten', existingSchool?.kabupaten || LAMPUNG_REGIONS[0].nama);
  setVal('sf-kecamatan', existingSchool?.kecamatan || '');
  setVal('sf-alamat', existingSchool?.alamatPosko || '');

  setVal('sf-kuota-zonasi', String(existingSchool?.kuota?.Zonasi ?? 100));
  setVal('sf-kuota-prestasi', String(existingSchool?.kuota?.Prestasi ?? 45));
  setVal('sf-kuota-afirmasi', String(existingSchool?.kuota?.Afirmasi ?? 30));
  setVal('sf-kuota-mutasi', String(existingSchool?.kuota?.Mutasi ?? 15));
  setVal(
    'sf-passing-grade',
    existingSchool ? Number(existingSchool.passingGrade).toFixed(1) : '80.0',
  );
  updateFormTotalKuota();

  setVal('sf-portal', existingSchool?.urlPortalPpdb || '');
  setVal('sf-website', existingSchool?.websiteResmi || '');
  setVal('sf-wa', existingSchool?.kontakWa || '');

  // Pisahkan fasilitas teks non-galeri agar penghapusan item galeri ikut tersinkronisasi
  state.formGallery = (existingSchool?.galeriFasilitas || []).map((g) => ({
    nama: g.nama || '',
    fotoUrl: g.fotoUrl || '',
    keterangan: g.keterangan || '',
  }));
  const galleryNamesLower = new Set(
    state.formGallery.map((g) => g.nama.trim().toLowerCase()).filter(Boolean),
  );
  const nonGalleryFas = (existingSchool?.fasilitas || []).filter(
    (name) => !galleryNamesLower.has(name.trim().toLowerCase()),
  );
  setVal('sf-fasilitas-text', nonGalleryFas.join(', '));

  const mainPhotoUrl = existingSchool?.fotoUtama || '';
  setVal('sf-foto-utama', mainPhotoUrl);
  renderMainPhotoPreview(mainPhotoUrl);
  setPhotoError('');

  setVal('sf-fac-name', '');
  setVal('sf-fac-desc', '');
  renderFormGallery();

  const defaultRegion = LAMPUNG_REGIONS.find(
    (r) => r.nama === (existingSchool?.kabupaten || LAMPUNG_REGIONS[0].nama),
  ) || LAMPUNG_REGIONS[0];
  const lat = existingSchool && (existingSchool.latitude !== 0 || existingSchool.longitude !== 0)
    ? existingSchool.latitude
    : defaultRegion.lat;
  const lng = existingSchool && (existingSchool.latitude !== 0 || existingSchool.longitude !== 0)
    ? existingSchool.longitude
    : defaultRegion.lng;
  setCoordInputs(lat, lng);

  const backdrop = document.getElementById('school-form-modal');
  const form = document.getElementById('school-form');
  if (form) form.scrollTop = 0;
  if (!backdrop) return;

  backdrop.hidden = false;
  document.body.classList.add('modal-open');
  window.requestAnimationFrame(() => {
    backdrop.classList.add('is-open');
    ensurePickerMap(lat, lng, isEdit ? 15 : 12);
    window.setTimeout(() => pickerMap?.invalidateSize(), 240);
  });
}

function closeSchoolFormModal() {
  const backdrop = document.getElementById('school-form-modal');
  if (!backdrop) return;
  backdrop.classList.remove('is-open');
  document.body.classList.remove('modal-open');
  window.setTimeout(() => {
    if (!backdrop.classList.contains('is-open')) backdrop.hidden = true;
  }, 210);
}

function setVal(id, value) {
  const el = document.getElementById(id);
  if (el) el.value = value;
}

function setPhotoError(msg) {
  const el = document.getElementById('sf-foto-error');
  if (!el) return;
  if (!msg) {
    el.classList.add('hidden');
    el.textContent = '';
  } else {
    el.textContent = msg;
    el.classList.remove('hidden');
  }
}

function renderMainPhotoPreview(rawUrl) {
  const url = safeUrl(rawUrl);
  const previewWrap = document.getElementById('sf-main-photo-preview-wrap');
  const previewImg = document.getElementById('sf-main-photo-preview');
  const urlText = document.getElementById('sf-main-photo-url-text');
  const emptyWrap = document.getElementById('sf-main-photo-empty');
  const badge = document.getElementById('sf-photo-verified-pill');

  if (url) {
    if (previewImg) previewImg.src = url;
    if (urlText) {
      urlText.textContent = url;
      urlText.title = url;
    }
    previewWrap?.classList.remove('hidden');
    emptyWrap?.classList.add('hidden');
    setPhotoError('');

    if (badge) {
      if (isVerifiedCloudinaryUrl(url)) {
        badge.className = 'pill pill--accent';
        badge.textContent = 'Cloudinary Terverifikasi';
      } else {
        badge.className = 'pill pill--amber';
        badge.textContent = 'URL Eksternal';
      }
    }
  } else {
    if (previewImg) previewImg.src = '';
    previewWrap?.classList.add('hidden');
    emptyWrap?.classList.remove('hidden');
    if (badge) {
      badge.className = 'pill';
      badge.textContent = 'Belum diunggah';
    }
  }
}

function renderFormGallery() {
  const grid = document.getElementById('sf-gallery-grid');
  setText('sf-gallery-count', `${formatNumberId(state.formGallery.length)} foto`);
  if (!grid) return;

  if (state.formGallery.length === 0) {
    grid.innerHTML = '';
    return;
  }

  grid.innerHTML = state.formGallery.map((item, idx) => {
    const url = safeUrl(item.fotoUrl);
    return `
      <div class="gallery-admin-card">
        <img src="${escapeHtml(url)}" alt="${escapeHtml(item.nama || 'Foto fasilitas')}" loading="lazy">
        <div class="gallery-admin-card__body">
          <div class="gallery-admin-card__name">${escapeHtml(item.nama || `Fasilitas ${idx + 1}`)}</div>
          ${item.keterangan ? `<div class="gallery-admin-card__desc">${escapeHtml(item.keterangan)}</div>` : '<div class="gallery-admin-card__desc">Tanpa keterangan</div>'}
          <button type="button" class="btn btn--danger-soft btn--sm" style="margin-top:6px;min-height:30px;font-size:11.5px;" data-remove-gal="${idx}">
            Hapus Foto
          </button>
        </div>
      </div>
    `;
  }).join('');

  grid.querySelectorAll('[data-remove-gal]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const idx = Number.parseInt(btn.getAttribute('data-remove-gal') || '-1', 10);
      if (idx >= 0 && idx < state.formGallery.length) {
        state.formGallery.splice(idx, 1);
        renderFormGallery();
      }
    });
  });
}

async function uploadToCloudinary(file, folder) {
  if (!file.type.startsWith('image/')) {
    throw new Error('Berkas harus berupa gambar (JPG, PNG, atau WebP).');
  }
  if (file.size <= 0) {
    throw new Error('Berkas gambar kosong. Pilih foto lain.');
  }
  if (file.size > CLOUDINARY_CONFIG.maxImageSizeBytes) {
    throw new Error('Ukuran foto melebihi batas maksimal 10 MB. Kompres atau pilih foto lain.');
  }

  const formData = new FormData();
  formData.append('file', file);
  formData.append('upload_preset', CLOUDINARY_CONFIG.uploadPreset);
  formData.append('folder', folder);

  const response = await fetch(CLOUDINARY_CONFIG.uploadUrl, {
    method: 'POST',
    body: formData,
  });

  const data = await response.json().catch(() => ({}));
  if (!response.ok) {
    const serverMsg = data?.error?.message || `HTTP ${response.status}`;
    throw new Error(`Gagal mengunggah ke Cloudinary: ${serverMsg}`);
  }
  const secureUrl = safeUrl(data?.secure_url);
  if (!secureUrl) {
    throw new Error('Respons Cloudinary tidak memuat secure_url yang valid.');
  }
  return secureUrl;
}

async function handleMainPhotoUpload(file) {
  const indicator = document.getElementById('sf-main-photo-uploading');
  const submitBtn = document.getElementById('sf-submit-btn');
  state.formUploadingCount += 1;
  indicator?.classList.remove('hidden');
  if (submitBtn) submitBtn.disabled = true;

  try {
    const url = await uploadToCloudinary(file, CLOUDINARY_CONFIG.schoolsFolder);
    setVal('sf-foto-utama', url);
    renderMainPhotoPreview(url);
    showToast('Foto utama berhasil diunggah ke Cloudinary.', 'success');
  } catch (err) {
    showToast(err.message || 'Gagal mengunggah foto utama.', 'error');
  } finally {
    state.formUploadingCount = Math.max(0, state.formUploadingCount - 1);
    indicator?.classList.add('hidden');
    if (submitBtn && state.formUploadingCount === 0) submitBtn.disabled = false;
  }
}

async function handleFacilityPhotoUpload(file) {
  const indicator = document.getElementById('sf-fac-uploading');
  const submitBtn = document.getElementById('sf-submit-btn');
  const nameInput = document.getElementById('sf-fac-name');
  const descInput = document.getElementById('sf-fac-desc');

  const rawName = (nameInput?.value || '').trim();
  const baseFileName = file.name.replace(/\.[^.]+$/, '').replace(/[_-]+/g, ' ').trim();
  const facilityName = rawName || baseFileName || `Fasilitas ${state.formGallery.length + 1}`;
  const facilityDesc = (descInput?.value || '').trim();

  state.formUploadingCount += 1;
  indicator?.classList.remove('hidden');
  if (submitBtn) submitBtn.disabled = true;

  try {
    const url = await uploadToCloudinary(file, CLOUDINARY_CONFIG.facilitiesFolder);
    state.formGallery.push({
      nama: facilityName,
      fotoUrl: url,
      keterangan: facilityDesc,
    });
    if (nameInput) nameInput.value = '';
    if (descInput) descInput.value = '';
    renderFormGallery();
    showToast(`Foto "${facilityName}" ditambahkan ke galeri.`, 'success');
  } catch (err) {
    showToast(err.message || 'Gagal mengunggah foto fasilitas.', 'error');
  } finally {
    state.formUploadingCount = Math.max(0, state.formUploadingCount - 1);
    indicator?.classList.add('hidden');
    if (submitBtn && state.formUploadingCount === 0) submitBtn.disabled = false;
  }
}

function generateReadableSchoolId(namaSekolah) {
  const rawSlug = String(namaSekolah || '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '');
  const cleanSlug = rawSlug.slice(0, 28).replace(/_+$/, '');
  state.idCounter += 1;
  const ts = Date.now().toString(36);
  const prefix = cleanSlug ? `sch_${cleanSlug}` : 'sch';
  return `${prefix}_${ts}_${state.idCounter}`;
}

async function handleSchoolFormSubmit(event) {
  event.preventDefault();
  if (state.formUploadingCount > 0) {
    showToast('Tunggu proses unggah foto selesai terlebih dahulu.', 'warning');
    return;
  }

  const existingId = (document.getElementById('sf-id')?.value || '').trim();
  const namaSekolah = (document.getElementById('sf-nama')?.value || '').trim();
  const npsn = (document.getElementById('sf-npsn')?.value || '').trim();
  const jenjang = document.getElementById('sf-jenjang')?.value || 'SMA';
  const status = document.getElementById('sf-status')?.value || 'Negeri';
  const akreditasi = document.getElementById('sf-akreditasi')?.value || 'A';
  const kabupaten = document.getElementById('sf-kabupaten')?.value || LAMPUNG_REGIONS[0].nama;
  const kecamatan = (document.getElementById('sf-kecamatan')?.value || '').trim();
  const alamatPosko = (document.getElementById('sf-alamat')?.value || '').trim();
  const latitude = Number.parseFloat(document.getElementById('sf-lat')?.value || '');
  const longitude = Number.parseFloat(document.getElementById('sf-lng')?.value || '');
  const passingGradeRaw = Number.parseFloat(document.getElementById('sf-passing-grade')?.value || '0');
  const passingGrade = Number.isFinite(passingGradeRaw)
    ? Math.min(100, Math.max(0, passingGradeRaw))
    : 0;

  const fotoUtama = (document.getElementById('sf-foto-utama')?.value || '').trim();
  const rawPortal = (document.getElementById('sf-portal')?.value || '').trim();
  const urlPortalPpdb = rawPortal || (
    (jenjang === 'SD' || jenjang === 'SMP') && kabupaten === 'Kota Bandar Lampung'
      ? DEFAULT_PORTAL_URLS.sdSmpBandarLampung
      : DEFAULT_PORTAL_URLS.smaSmk
  );
  const websiteResmi = (document.getElementById('sf-website')?.value || '').trim();
  const kontakWa = (document.getElementById('sf-wa')?.value || '').trim();

  if (!namaSekolah || !npsn || !kecamatan || !alamatPosko) {
    showToast('Lengkapi Nama Sekolah, NPSN, Kecamatan, dan Alamat Posko PPDB.', 'warning');
    return;
  }

  if (!Number.isFinite(latitude) || !Number.isFinite(longitude) || latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
    showToast('Koordinat latitude/longitude tidak valid. Pilih titik pada peta.', 'warning');
    return;
  }

  if (!fotoUtama || !safeUrl(fotoUtama)) {
    setPhotoError('Foto utama gedung sekolah wajib diunggah sebelum menyimpan data sekolah.');
    showToast('Foto utama gedung wajib diunggah.', 'warning');
    return;
  }

  // Gabungkan fasilitas teks + nama item galeri tanpa duplikat (selaras dengan Flutter)
  const textFas = (document.getElementById('sf-fasilitas-text')?.value || '')
    .split(',')
    .map((x) => x.trim())
    .filter(Boolean);
  const mergedFas = [];
  const seenFas = new Set();
  for (const name of [...textFas, ...state.formGallery.map((g) => g.nama.trim()).filter(Boolean)]) {
    const key = name.toLowerCase();
    if (!seenFas.has(key)) {
      seenFas.add(key);
      mergedFas.push(name);
    }
  }

  const resolvedId = existingId || generateReadableSchoolId(namaSekolah);

  // Pastikan 100% cocok dengan `SchoolModel.toMap()` di Flutter
  const payload = {
    idSchool: resolvedId,
    namaSekolah,
    jenjang,
    status,
    akreditasi,
    latitude,
    longitude,
    kontakWa,
    kuota: {
      Zonasi: readNonNegativeInt('sf-kuota-zonasi'),
      Prestasi: readNonNegativeInt('sf-kuota-prestasi'),
      Afirmasi: readNonNegativeInt('sf-kuota-afirmasi'),
      Mutasi: readNonNegativeInt('sf-kuota-mutasi'),
    },
    passingGrade,
    fasilitas: mergedFas,
    urlPortalPpdb,
    alamatPosko,
    kabupaten,
    kecamatan,
    npsn,
    fotoUtama,
    galeriFasilitas: state.formGallery.map((g) => ({
      nama: String(g.nama || '').trim(),
      fotoUrl: String(g.fotoUrl || '').trim(),
      keterangan: String(g.keterangan || '').trim(),
    })),
    websiteResmi,
    isPhotoVerified: isVerifiedCloudinaryUrl(fotoUtama),
  };

  const submitBtn = document.getElementById('sf-submit-btn');
  if (submitBtn) {
    submitBtn.disabled = true;
    submitBtn.innerHTML = '<span class="spinner" aria-hidden="true"></span> Menyimpan…';
  }

  try {
    await setDoc(doc(db, COLLECTIONS.schools, resolvedId), payload, { merge: true });
    closeSchoolFormModal();
    showToast(
      existingId ? `Perubahan "${namaSekolah}" berhasil disimpan.` : `"${namaSekolah}" berhasil ditambahkan.`,
      'success',
    );
  } catch (err) {
    console.error('Gagal menyimpan sekolah:', err);
    showToast(`Gagal menyimpan data sekolah: ${err.message || err.code || 'periksa izin Firestore'}`, 'error');
  } finally {
    if (submitBtn) {
      submitBtn.disabled = false;
      submitBtn.textContent = 'Simpan Data Sekolah';
    }
  }
}

/* =========================================================================
 * TAB 2 — VALIDASI DRAF PPDB (`ppdb_registrations`)
 * ========================================================================= */

function stagePillClass(stage) {
  switch (Number(stage)) {
    case 4:
      return 'pill pill--accent';
    case 3:
      return 'pill pill--sky';
    case 2:
      return 'pill pill--amber';
    default:
      return 'pill';
  }
}

function renderDraftsTable() {
  const tbody = document.getElementById('admin-drafts-tbody');
  if (!tbody) return;

  const q = state.filters.draftSearch.toLowerCase();
  const stageFilter = state.filters.draftStage;

  const filtered = state.drafts.filter((d) => {
    if (stageFilter && String(d.statusSeleksi) !== stageFilter) return false;
    if (q) {
      const hay = `${d.namaSiswa} ${d.nisn} ${d.namaSekolah} ${d.jalurPilihan} ${d.catatanOperator}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  setText('admin-drafts-summary', `${formatNumberId(filtered.length)} dari ${formatNumberId(state.drafts.length)} draf`);

  if (filtered.length === 0) {
    tbody.innerHTML = `
      <tr>
        <td colspan="8" style="text-align:center;color:var(--text-muted);padding:36px 16px;">
          ${state.drafts.length === 0 ? 'Belum ada draf simulasi PPDB yang masuk.' : 'Tidak ada draf yang cocok dengan filter.'}
        </td>
      </tr>
    `;
    return;
  }

  tbody.innerHTML = filtered.map((d) => {
    const stage = getStageInfo(d.statusSeleksi);
    const noteHtml = d.catatanOperator
      ? `<div class="text-clamp-2" title="${escapeHtml(d.catatanOperator)}">${escapeHtml(d.catatanOperator)}</div>
         ${d.validatedBy ? `<div class="table-sub">oleh ${escapeHtml(d.validatedBy)}</div>` : ''}`
      : `<span class="table-sub">Belum ada catatan</span>`;

    return `
      <tr>
        <td>
          <div class="table-primary">${escapeHtml(d.namaSiswa || '—')}</div>
          <div class="table-sub tabular">${escapeHtml(formatRelativeTimeId(d.createdAt))}</div>
        </td>
        <td class="mono tabular">${escapeHtml(d.nisn || '—')}</td>
        <td>
          <div class="table-primary">${escapeHtml(d.namaSekolah || '—')}</div>
          <div class="table-sub tabular">Jarak ${escapeHtml(formatDistanceMeters(d.jarakMeter))}</div>
        </td>
        <td><span class="pill">${escapeHtml(d.jalurPilihan)}</span></td>
        <td class="tabular" style="font-weight:700;">${formatDecimalId(d.rataRataRapor, 1)}</td>
        <td>
          <span class="${stagePillClass(d.statusSeleksi)} tabular">
            ${stage.value}/4 &middot; ${escapeHtml(stage.operatorLabel)}
          </span>
        </td>
        <td>${noteHtml}</td>
        <td style="text-align:right;">
          <div class="table-actions">
            <button type="button" class="btn btn--soft btn--sm" data-verify-draft="${escapeHtml(d.idRegistrasi)}">Verifikasi</button>
            <button type="button" class="btn btn--danger-soft btn--sm" data-delete-draft="${escapeHtml(d.idRegistrasi)}" title="Hapus draf">Hapus</button>
          </div>
        </td>
      </tr>
    `;
  }).join('');

  tbody.querySelectorAll('[data-verify-draft]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const id = btn.getAttribute('data-verify-draft');
      const draft = state.drafts.find((d) => d.idRegistrasi === id);
      if (draft) openDraftModal(draft);
    });
  });

  tbody.querySelectorAll('[data-delete-draft]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const id = btn.getAttribute('data-delete-draft');
      const draft = state.drafts.find((d) => d.idRegistrasi === id);
      if (!draft) return;
      openConfirmModal({
        title: 'Hapus Draf Simulasi?',
        message: `Draf milik "${draft.namaSiswa}" (NISN ${draft.nisn}) untuk ${draft.namaSekolah} akan dihapus permanen dari Firestore.`,
        confirmLabel: 'Hapus Draf',
        onConfirm: async () => {
          await deleteDoc(doc(db, COLLECTIONS.registrations, draft.idRegistrasi));
          showToast(`Draf "${draft.namaSiswa}" telah dihapus.`, 'success');
        },
      });
    });
  });
}

function initDraftModal() {
  const backdrop = document.getElementById('draft-modal');
  const form = document.getElementById('draft-form');

  backdrop?.addEventListener('click', (event) => {
    if (event.target === backdrop || event.target.closest('[data-close-draft-modal]')) {
      closeDraftModal();
    }
  });

  form?.addEventListener('submit', async (event) => {
    event.preventDefault();
    const id = (document.getElementById('df-id')?.value || '').trim();
    const selectedRadio = form.querySelector('input[name="df-stage"]:checked');
    const stageVal = Math.min(4, Math.max(1, Number.parseInt(selectedRadio?.value || '1', 10)));
    const catatan = (document.getElementById('df-catatan')?.value || '').trim();
    const validator = state.adminProfile?.nama || state.adminProfile?.email || state.adminProfile?.uid || '';

    if (!id) return;

    const btn = document.getElementById('df-submit-btn');
    if (btn) {
      btn.disabled = true;
      btn.innerHTML = '<span class="spinner" aria-hidden="true"></span> Menyimpan…';
    }

    try {
      // Identik dengan `FirestoreService.validateDraftByAdmin` di Flutter
      const payload = {
        statusSeleksi: stageVal,
        catatanOperator: catatan ? catatan : deleteField(),
      };
      if (validator) payload.validatedBy = validator;

      await updateDoc(doc(db, COLLECTIONS.registrations, id), payload);
      closeDraftModal();
      showToast('Status & catatan verifikasi berhasil dikirim real-time.', 'success');
    } catch (err) {
      console.error('Gagal memvalidasi draf:', err);
      showToast(`Gagal menyimpan verifikasi: ${err.message || err.code}`, 'error');
    } finally {
      if (btn) {
        btn.disabled = false;
        btn.textContent = 'Simpan Verifikasi';
      }
    }
  });
}

function openDraftModal(draft) {
  setVal('df-id', draft.idRegistrasi);
  setText('draft-modal-title', `Verifikasi: ${draft.namaSiswa}`);
  setText('draft-modal-subtitle', `${draft.namaSekolah} · Jalur ${draft.jalurPilihan}`);

  const summary = document.getElementById('df-summary');
  if (summary) {
    summary.innerHTML = `
      <div>
        <span class="meta-item__label">Nama Siswa</span>
        <span class="meta-item__val">${escapeHtml(draft.namaSiswa)}</span>
      </div>
      <div>
        <span class="meta-item__label">NISN</span>
        <span class="meta-item__val mono tabular">${escapeHtml(draft.nisn)}</span>
      </div>
      <div>
        <span class="meta-item__label">Rata-rata Rapor</span>
        <span class="meta-item__val tabular">${formatDecimalId(draft.rataRataRapor, 2)}</span>
      </div>
      <div>
        <span class="meta-item__label">Jarak ke Sekolah</span>
        <span class="meta-item__val tabular">${escapeHtml(formatDistanceMeters(draft.jarakMeter))}</span>
      </div>
      <div>
        <span class="meta-item__label">Tanggal Dibuat</span>
        <span class="meta-item__val tabular">${escapeHtml(formatDateTimeId(draft.createdAt))}</span>
      </div>
      <div>
        <span class="meta-item__label">Validator Terakhir</span>
        <span class="meta-item__val">${escapeHtml(draft.validatedBy || 'Belum divalidasi')}</span>
      </div>
    `;
  }

  const optionsWrap = document.getElementById('df-stage-options');
  if (optionsWrap) {
    optionsWrap.innerHTML = PPDB_STAGES.map((stage) => {
      const checked = stage.value === draft.statusSeleksi;
      return `
        <label class="stage-option ${checked ? 'is-selected' : ''}">
          <input type="radio" name="df-stage" value="${stage.value}" ${checked ? 'checked' : ''}>
          <span>
            <span class="stage-option__title tabular">Tahap ${stage.value} &middot; ${escapeHtml(stage.operatorLabel)}</span>
            <span class="stage-option__desc">${escapeHtml(stage.description)}</span>
          </span>
        </label>
      `;
    }).join('');

    optionsWrap.querySelectorAll('input[name="df-stage"]').forEach((radio) => {
      radio.addEventListener('change', () => {
        optionsWrap.querySelectorAll('.stage-option').forEach((lbl) => {
          lbl.classList.toggle('is-selected', lbl.contains(radio));
        });
      });
    });
  }

  setVal('df-catatan', draft.catatanOperator || '');

  const backdrop = document.getElementById('draft-modal');
  if (!backdrop) return;
  backdrop.hidden = false;
  document.body.classList.add('modal-open');
  window.requestAnimationFrame(() => backdrop.classList.add('is-open'));
}

function closeDraftModal() {
  const backdrop = document.getElementById('draft-modal');
  if (!backdrop) return;
  backdrop.classList.remove('is-open');
  document.body.classList.remove('modal-open');
  window.setTimeout(() => {
    if (!backdrop.classList.contains('is-open')) backdrop.hidden = true;
  }, 210);
}

/* =========================================================================
 * TAB 3 — MODERASI ULASAN (`school_reviews`)
 * ========================================================================= */

function renderReviewsList() {
  const container = document.getElementById('admin-reviews-list');
  if (!container) return;

  const q = state.filters.reviewSearch.toLowerCase();
  const schoolFilter = state.filters.reviewSchool;
  const ratingFilter = state.filters.reviewRating;

  const filtered = state.reviews.filter((rev) => {
    if (schoolFilter && rev.idSchool !== schoolFilter) return false;
    if (ratingFilter && String(rev.rating) !== ratingFilter) return false;
    if (q) {
      const schoolName = state.schoolById.get(rev.idSchool)?.namaSekolah || rev.idSchool;
      const hay = `${rev.authorName} ${rev.komentar} ${rev.reviewerStatus} ${schoolName}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  setText('admin-reviews-summary', `${formatNumberId(filtered.length)} dari ${formatNumberId(state.reviews.length)} ulasan`);

  if (filtered.length === 0) {
    container.innerHTML = `
      <div style="text-align:center;color:var(--text-muted);padding:40px 16px;">
        ${state.reviews.length === 0 ? 'Belum ada ulasan sekolah yang masuk.' : 'Tidak ada ulasan yang cocok dengan filter.'}
      </div>
    `;
    return;
  }

  container.innerHTML = filtered.map((rev) => {
    const school = state.schoolById.get(rev.idSchool);
    const schoolName = school ? school.namaSekolah : (rev.idSchool || 'Sekolah tidak dikenal');
    const avatar = safeUrl(rev.authorPhotoUrl);
    const levelBadge = rev.authorRole === 'admin'
      ? '<span class="pill pill--accent">Operator Terverifikasi</span>'
      : `<span class="pill">Lv. ${rev.authorLevel} &middot; ${escapeHtml(rev.authorBadgeTitle)}</span>`;

    return `
      <article class="mod-review-row">
        <div class="mod-review-main">
          <div class="mod-review-meta">
            <div class="avatar-sm">
              ${avatar ? `<img src="${escapeHtml(avatar)}" alt="${escapeHtml(rev.authorName)}" loading="lazy">` : escapeHtml(getInitials(rev.authorName))}
            </div>
            <strong>${escapeHtml(rev.authorName)}</strong>
            <span class="table-sub">&middot; ${escapeHtml(rev.reviewerStatus)}</span>
            ${levelBadge}
          </div>
          <div class="mod-review-meta" style="margin-bottom:0;">
            ${renderStarsHtml(rev.rating, 14)}
            <span class="table-primary" style="font-size:13px;">${escapeHtml(schoolName)}</span>
            <span class="table-sub tabular" title="${escapeHtml(formatDateTimeId(rev.updatedAt))}">
              &middot; ${escapeHtml(formatRelativeTimeId(rev.updatedAt))}${rev.isEdited ? ' (diedit)' : ''}
            </span>
          </div>
          <p class="mod-review-comment">${escapeHtml(rev.komentar)}</p>
        </div>
        <button type="button" class="btn btn--danger-soft btn--sm" data-delete-review="${escapeHtml(rev.idReview)}">
          Hapus Ulasan
        </button>
      </article>
    `;
  }).join('');

  container.querySelectorAll('[data-delete-review]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const id = btn.getAttribute('data-delete-review');
      const rev = state.reviews.find((r) => r.idReview === id);
      if (!rev) return;
      const schoolName = state.schoolById.get(rev.idSchool)?.namaSekolah || rev.idSchool;
      openConfirmModal({
        title: 'Hapus Ulasan Pengguna?',
        message: `Ulasan bintang ${rev.rating} dari "${rev.authorName}" pada ${schoolName} akan dihapus permanen dari Firestore.`,
        confirmLabel: 'Hapus Ulasan',
        onConfirm: async () => {
          await deleteDoc(doc(db, COLLECTIONS.reviews, rev.idReview));
          showToast('Ulasan berhasil dihapus.', 'success');
        },
      });
    });
  });
}

/* =========================================================================
 * MODAL KONFIRMASI HAPUS REUSABLE & ESCAPE KEY
 * ========================================================================= */

function initConfirmModal() {
  const backdrop = document.getElementById('confirm-modal');
  const okBtn = document.getElementById('confirm-ok-btn');

  backdrop?.addEventListener('click', (event) => {
    if (event.target === backdrop || event.target.closest('[data-close-confirm-modal]')) {
      closeConfirmModal();
    }
  });

  okBtn?.addEventListener('click', async () => {
    if (typeof state.confirmAction !== 'function') {
      closeConfirmModal();
      return;
    }
    okBtn.disabled = true;
    const prevLabel = okBtn.textContent;
    okBtn.innerHTML = '<span class="spinner" aria-hidden="true"></span> Menghapus…';
    try {
      await state.confirmAction();
      closeConfirmModal();
    } catch (err) {
      console.error('Delete error:', err);
      showToast(`Gagal menghapus data: ${err.message || err.code}`, 'error');
    } finally {
      okBtn.disabled = false;
      okBtn.textContent = prevLabel;
    }
  });
}

function openConfirmModal({ title, message, confirmLabel = 'Hapus', onConfirm }) {
  setText('confirm-title', title);
  setText('confirm-message', message);
  setText('confirm-ok-btn', confirmLabel);
  state.confirmAction = onConfirm;

  const backdrop = document.getElementById('confirm-modal');
  if (!backdrop) return;
  backdrop.hidden = false;
  document.body.classList.add('modal-open');
  window.requestAnimationFrame(() => backdrop.classList.add('is-open'));
}

function closeConfirmModal() {
  const backdrop = document.getElementById('confirm-modal');
  state.confirmAction = null;
  if (!backdrop) return;
  backdrop.classList.remove('is-open');
  // Pertahankan modal-open jika ada modal lain yang masih terbuka
  const otherOpen = document.querySelector('#school-form-modal.is-open, #draft-modal.is-open');
  if (!otherOpen) document.body.classList.remove('modal-open');
  window.setTimeout(() => {
    if (!backdrop.classList.contains('is-open')) backdrop.hidden = true;
  }, 210);
}

function initGlobalKeys() {
  document.addEventListener('keydown', (event) => {
    if (event.key !== 'Escape') return;
    if (!document.getElementById('confirm-modal')?.hidden) {
      closeConfirmModal();
    } else if (!document.getElementById('draft-modal')?.hidden) {
      closeDraftModal();
    } else if (!document.getElementById('school-form-modal')?.hidden) {
      closeSchoolFormModal();
    }
  });
}
