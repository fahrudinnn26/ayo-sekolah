/**
 * Logika Portal Web Admin Ayo Sekolah (`docs/admin.html` — v2.3.1 Upgrade):
 * - Proteksi akses ketat khusus `role == 'admin'` (verifikasi `users/{uid}`, auto `signOut` non-admin)
 * - Profil Admin dinamis (real-time `users/{uid}`) + Slide-Over Drawer Edit Profil & Upload Avatar Cloudinary (`ayo_sekolah/avatars`)
 * - 5 Menu Sidebar dengan indikator aktif meluncur & live counter badges:
 *   1. Ringkasan & Analitik (default): 4 KPI count-up, 2 grafik Chart.js adaptif Light/Dark, Peta 24 Sekolah Leaflet, Aktivitas Terbaru
 *   2. Kelola Sekolah (`schools`): tabel no-wrap, Sinkronkan 24 Sekolah (`writeBatch`), Ekspor CSV, Slide-Over Drawer 3 tab
 *   3. Validasi Draf PPDB (`ppdb_registrations`): Ekspor CSV, filter tahap 1–4, Drawer dengan visual stepper 4 tahap & pratinjau berkas
 *   4. Pengguna & Peran (`users`): ringkasan peran, pencarian & filter, Ekspor CSV, Drawer detail + daftar profil anak Orang Tua
 *   5. Moderasi Ulasan (`school_reviews`): kartu ulasan modern, filter sekolah/rating, Ekspor CSV, hapus dengan konfirmasi
 *
 * Seluruh operasi baca/tulis 100% patuh terhadap `firestore.rules`.
 */

import {
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signOut,
  updateProfile,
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
  writeBatch,
} from 'https://www.gstatic.com/firebasejs/13.4.0/firebase-firestore.js';

import {
  auth,
  CLOUDINARY_CONFIG,
  COLLECTIONS,
  db,
  DEFAULT_PORTAL_URLS,
  isVerifiedCloudinaryUrl,
  JENJANG_OPTIONS,
  LAMPUNG_MAP_CENTER,
  LAMPUNG_REGIONS,
  MAP_LAYERS,
  PPDB_JALUR,
  PPDB_STAGES,
  QUERY_LIMITS,
} from './firebase-config.js';

import {
  animateCountUp,
  computeUserLevelInfo,
  escapeHtml,
  exportToCsv,
  formatDateId,
  formatDateTimeId,
  formatDecimalId,
  formatDistanceMeters,
  formatNumberId,
  formatRelativeTimeId,
  getStageInfo,
  initTheme,
  jenjangPillClass,
  labelForRole,
  normalizeDraft,
  normalizeReview,
  normalizeSchool,
  normalizeUser,
  renderAvatarHtml,
  renderStarsHtml,
  safeUrl,
  shortKabupaten,
  showToast,
} from './theme.js';

/* =========================================================================
 * State Global Portal Admin
 * ========================================================================= */

const state = {
  adminProfile: null,
  activeTab: 'overview', // 'overview' | 'schools' | 'drafts' | 'users' | 'reviews'
  authNotice: '',
  isManualSignIn: false,

  loaded: {
    schools: false,
    drafts: false,
    users: false,
    reviews: false,
  },

  schools: [],
  schoolById: new Map(),
  drafts: [],
  users: [],
  userById: new Map(),
  reviews: [],
  reviewStatsBySchool: new Map(),

  charts: {
    jenjangMode: 'count', // 'count' | 'quota'
    quotaMode: 'jalur',   // 'jalur' | 'stages'
  },
  activityFilter: 'all',  // 'all' | 'draft' | 'review'

  filters: {
    schoolSearch: '',
    schoolKab: '',
    schoolJenjang: '',
    draftSearch: '',
    draftStage: '',
    userSearch: '',
    userRole: '',
    reviewSearch: '',
    reviewSchool: '',
    reviewRating: '',
  },

  // Form sekolah drawer
  activeSchoolDrawerTab: 'identity',
  formGallery: [],
  formUploadingCount: 0,
  idCounter: 0,

  // Form profil admin drawer
  profileUploading: false,

  // Real-time listeners
  unsubscribers: [],

  // Confirm modal
  confirmAction: null,
  confirmBusyText: 'Memproses…',
};

// Leaflet & Chart.js instances
let overviewMap = null;
let overviewTileLayers = {};
let overviewActiveTile = null;
let overviewMarkersLayer = null;
let overviewLayerKey = 'osm';

let pickerMap = null;
let pickerTileLayers = {};
let pickerActiveTile = null;
let pickerMarker = null;
let pickerLayerKey = 'osm';

let jenjangChart = null;
let quotaChart = null;

const TAB_META = Object.freeze({
  overview: {
    title: 'Ringkasan',
    subtitle: 'Data sekolah, kuota jalur, peta sebaran, dan aktivitas terbaru',
  },
  schools: {
    title: 'Data Sekolah',
    subtitle: 'Tambah, ubah, atur koordinat gerbang, dan unggah foto fasilitas',
  },
  drafts: {
    title: 'Draf PPDB',
    subtitle: 'Periksa berkas latihan pendaftar dan kirim catatan operator',
  },
  users: {
    title: 'Pengguna',
    subtitle: 'Daftar akun siswa, orang tua, dan operator terdaftar',
  },
  reviews: {
    title: 'Ulasan',
    subtitle: 'Pantau rating sekolah dan hapus komentar yang tidak sesuai',
  },
});

const EXTRA_LIMITS = Object.freeze({
  drafts: 500,
  users: 500,
});

/* =========================================================================
 * Inisialisasi Aplikasi
 * ========================================================================= */

document.addEventListener('DOMContentLoaded', () => {
  initTheme();
  populateRegionSelects();
  initLoginForm();
  initSidebarAndTabs();
  initOverviewControls();
  initFilterControls();
  initActionButtons();
  initSchoolFormDrawer();
  initDraftDrawer();
  initUserDetailDrawer();
  initAdminProfileDrawer();
  initConfirmModal();
  initGlobalKeys();
  renderAllSkeletons();

  // Sinkronisasi warna grafik Chart.js saat tema Light/Dark berubah
  window.addEventListener('ayosekolah:themechange', () => {
    if (state.adminProfile) {
      renderAnalyticsCharts();
    }
  });

  window.addEventListener('resize', () => {
    window.requestAnimationFrame(updateSidebarIndicator);
  });

  window.addEventListener('beforeprint', () => {
    populatePrintReport();
  });

  watchAuthSession();
  document.documentElement.setAttribute('data-admin-ready', 'true');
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

function setText(id, value) {
  const el = document.getElementById(id);
  if (el) el.textContent = value;
}

function setVal(id, value) {
  const el = document.getElementById(id);
  if (el) el.value = value;
}

function todayStamp() {
  const now = new Date();
  const y = now.getFullYear();
  const m = String(now.getMonth() + 1).padStart(2, '0');
  const d = String(now.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

function syncBodyScrollLock() {
  const anyOpen = document.querySelector(
    '.drawer-backdrop.is-open, .modal-backdrop.is-open',
  );
  document.body.classList.toggle('modal-open', Boolean(anyOpen));
}

/* =========================================================================
 * Shimmer Loading Skeletons
 * ========================================================================= */

function tableSkeletonRows(cols, rows = 5) {
  let html = '';
  for (let r = 0; r < rows; r += 1) {
    html += '<tr>';
    for (let c = 0; c < cols; c += 1) {
      if (c === 0) {
        html += `
          <td>
            <div class="skeleton-row-cell">
              <div class="skeleton" style="width:44px;height:36px;border-radius:9px;flex-shrink:0;"></div>
              <div style="flex:1;display:flex;flex-direction:column;gap:6px;">
                <div class="skeleton skeleton-line" style="width:72%;"></div>
                <div class="skeleton skeleton-line" style="width:44%;height:9px;"></div>
              </div>
            </div>
          </td>
        `;
      } else {
        const w = c === cols - 1 ? 64 : (50 + ((r * 17 + c * 23) % 36));
        html += `<td><div class="skeleton skeleton-line" style="width:${w}%;${c === cols - 1 ? 'margin-left:auto;' : ''}"></div></td>`;
      }
    }
    html += '</tr>';
  }
  return html;
}

function renderAllSkeletons() {
  const sTbody = document.getElementById('admin-schools-tbody');
  if (sTbody && !state.loaded.schools) sTbody.innerHTML = tableSkeletonRows(6, 6);

  const dTbody = document.getElementById('admin-drafts-tbody');
  if (dTbody && !state.loaded.drafts) dTbody.innerHTML = tableSkeletonRows(8, 4);

  const uTbody = document.getElementById('admin-users-tbody');
  if (uTbody && !state.loaded.users) uTbody.innerHTML = tableSkeletonRows(6, 5);

  const rList = document.getElementById('admin-reviews-list');
  if (rList && !state.loaded.reviews) {
    rList.innerHTML = `
      <div class="skeleton" style="height:142px;"></div>
      <div class="skeleton" style="height:142px;"></div>
      <div class="skeleton" style="height:142px;"></div>
      <div class="skeleton" style="height:142px;"></div>
    `;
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

function watchAuthSession() {
  onAuthStateChanged(auth, async (user) => {
    if (!user) {
      stopRealtimeListeners();
      state.adminProfile = null;
      showView('login');
      if (state.authNotice) setAuthAlert(state.authNotice);
      return;
    }

    // Tolak sesi anonim (Tamu)
    if (user.isAnonymous) {
      state.authNotice =
        '<strong>Akses khusus Operator.</strong> Sesi Tamu tidak dapat membuka Portal Web Admin. Silakan masuk menggunakan akun <strong>Admin / Operator Sekolah</strong> atau gunakan <a href="./#unduh" style="text-decoration:underline;font-weight:700;">aplikasi Android Ayo Sekolah</a>.';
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
          `<strong>Akses ditolak (${escapeHtml(detectedLabel)}).</strong> Portal Web ini khusus untuk <strong>Admin / Operator Sekolah</strong>. Calon Siswa &amp; Orang Tua/Wali silakan gunakan <a href="./#unduh" style="text-decoration:underline;font-weight:700;">aplikasi Android Ayo Sekolah</a>.`;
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
      activateTab(state.activeTab || 'overview', { animate: false });

      window.requestAnimationFrame(() => {
        updateSidebarIndicator();
        ensureOverviewMap();
        renderAnalyticsCharts();
      });

      startRealtimeListeners(user.uid);

      if (state.isManualSignIn) {
        state.isManualSignIn = false;
        showToast(`Selamat datang kembali, ${state.adminProfile.nama}!`, 'success');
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
        submitBtn.textContent = 'Masuk';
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
  const avatarWrap = document.getElementById('admin-avatar-wrap');
  if (nameEl) {
    nameEl.textContent = profile.nama;
    nameEl.title = `${profile.nama} (${profile.email})`;
  }
  if (avatarWrap) {
    avatarWrap.innerHTML = renderAvatarHtml({
      name: profile.nama,
      photoUrl: profile.photoUrl,
      level: 5,
      isAdmin: true,
      sizeClass: 'avatar-sm',
      showRing: true,
    });
  }
}

/* =========================================================================
 * Sinkronisasi Real-Time Firestore (`schools`, `ppdb_registrations`, `users`, `school_reviews`)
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
    pill.innerHTML = '<span class="status-dot" aria-hidden="true"></span>Terhubung';
  } else {
    pill.className = 'pill pill--amber';
    pill.innerHTML = '<span class="status-dot status-dot--amber" aria-hidden="true"></span>Terputus';
  }
}

function startRealtimeListeners(adminUid) {
  stopRealtimeListeners();

  // 0. Listener profil Admin sendiri (agar perubahan foto di HP langsung tampil)
  const unsubSelf = onSnapshot(
    doc(db, COLLECTIONS.users, adminUid),
    (snap) => {
      if (!snap.exists()) return;
      const d = snap.data();
      const role = String(d?.role || '').trim().toLowerCase();
      if (role !== 'admin') {
        state.authNotice = '<strong>Hak akses Operator dicabut.</strong> Sesi Anda telah dihentikan secara otomatis.';
        safeSignOut();
        return;
      }
      if (state.adminProfile) {
        state.adminProfile.nama = String(d.nama || state.adminProfile.nama).trim();
        state.adminProfile.email = String(d.email || state.adminProfile.email).trim();
        state.adminProfile.photoUrl = String(d.photoUrl || '').trim();
        renderAdminIdentity();
      }
    },
    () => {
      // Jangan putuskan sesi hanya karena gangguan jaringan sementara
    },
  );

  // 1. Koleksi `schools`
  const schoolsQ = query(collection(db, COLLECTIONS.schools), limit(QUERY_LIMITS.schools));
  const unsubSchools = onSnapshot(
    schoolsQ,
    (snapshot) => {
      setLiveBadge(true);
      state.loaded.schools = true;
      const list = snapshot.docs.map((d) => normalizeSchool(d.data(), d.id));
      applySchools(list);
    },
    (error) => {
      console.error('Error listener schools:', error);
      state.loaded.schools = true;
      setLiveBadge(false);
      showToast('Gagal menyinkronkan data sekolah dari Firestore.', 'error');
    },
  );

  // 2. Koleksi `ppdb_registrations` (tanpa orderBy agar bebas composite index)
  const draftsQ = query(collection(db, COLLECTIONS.registrations), limit(EXTRA_LIMITS.drafts));
  const unsubDrafts = onSnapshot(
    draftsQ,
    (snapshot) => {
      setLiveBadge(true);
      state.loaded.drafts = true;
      state.drafts = snapshot.docs
        .map((d) => normalizeDraft(d.data(), d.id))
        .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
      onDataUpdated({ drafts: true });
    },
    (error) => {
      console.error('Error listener ppdb_registrations:', error);
      state.loaded.drafts = true;
      setLiveBadge(false);
      showToast('Gagal memuat draf PPDB. Pastikan akun memiliki peran admin.', 'error');
    },
  );

  // 3. Koleksi `users` (diizinkan oleh `firestore.rules` untuk Admin)
  const usersQ = query(collection(db, COLLECTIONS.users), limit(EXTRA_LIMITS.users));
  const unsubUsers = onSnapshot(
    usersQ,
    (snapshot) => {
      setLiveBadge(true);
      state.loaded.users = true;
      const roleRank = { admin: 0, orang_tua: 1, siswa: 2, tamu: 3 };
      state.users = snapshot.docs
        .map((d) => normalizeUser(d.data(), d.id))
        .sort((a, b) => {
          const ra = roleRank[a.role] ?? 9;
          const rb = roleRank[b.role] ?? 9;
          if (ra !== rb) return ra - rb;
          const ta = a.createdAt ? a.createdAt.getTime() : 0;
          const tb = b.createdAt ? b.createdAt.getTime() : 0;
          if (tb !== ta) return tb - ta;
          return a.nama.localeCompare(b.nama, 'id');
        });
      state.userById = new Map(state.users.map((u) => [u.uid, u]));
      onDataUpdated({ users: true });
    },
    (error) => {
      console.error('Error listener users:', error);
      state.loaded.users = true;
      setLiveBadge(false);
      showToast('Gagal memuat daftar pengguna dari Firestore.', 'error');
    },
  );

  // 4. Koleksi `school_reviews`
  const reviewsQ = query(collection(db, COLLECTIONS.reviews), limit(QUERY_LIMITS.reviews));
  const unsubReviews = onSnapshot(
    reviewsQ,
    (snapshot) => {
      setLiveBadge(true);
      state.loaded.reviews = true;
      state.reviews = snapshot.docs
        .map((d) => normalizeReview(d.data(), d.id))
        .sort((a, b) => b.updatedAt.getTime() - a.updatedAt.getTime());
      rebuildReviewStats();
      onDataUpdated({ reviews: true });
    },
    (error) => {
      console.error('Error listener school_reviews:', error);
      state.loaded.reviews = true;
      setLiveBadge(false);
      showToast('Gagal memuat ulasan sekolah dari Firestore.', 'error');
    },
  );

  state.unsubscribers.push(unsubSelf, unsubSchools, unsubDrafts, unsubUsers, unsubReviews);
}

async function manualRefreshData() {
  const btn = document.getElementById('refresh-data-btn');
  if (btn) btn.disabled = true;
  try {
    const [schoolsSnap, draftsSnap, usersSnap, reviewsSnap] = await Promise.all([
      getDocs(query(collection(db, COLLECTIONS.schools), limit(QUERY_LIMITS.schools))),
      getDocs(query(collection(db, COLLECTIONS.registrations), limit(EXTRA_LIMITS.drafts))),
      getDocs(query(collection(db, COLLECTIONS.users), limit(EXTRA_LIMITS.users))),
      getDocs(query(collection(db, COLLECTIONS.reviews), limit(QUERY_LIMITS.reviews))),
    ]);

    state.loaded = { schools: true, drafts: true, users: true, reviews: true };
    state.drafts = draftsSnap.docs
      .map((d) => normalizeDraft(d.data(), d.id))
      .sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());

    const roleRank = { admin: 0, orang_tua: 1, siswa: 2, tamu: 3 };
    state.users = usersSnap.docs
      .map((d) => normalizeUser(d.data(), d.id))
      .sort((a, b) => (roleRank[a.role] ?? 9) - (roleRank[b.role] ?? 9) || a.nama.localeCompare(b.nama, 'id'));
    state.userById = new Map(state.users.map((u) => [u.uid, u]));

    state.reviews = reviewsSnap.docs
      .map((d) => normalizeReview(d.data(), d.id))
      .sort((a, b) => b.updatedAt.getTime() - a.updatedAt.getTime());
    rebuildReviewStats();

    applySchools(schoolsSnap.docs.map((d) => normalizeSchool(d.data(), d.id)));
    onDataUpdated({ drafts: true, users: true, reviews: true });
    setLiveBadge(true);
    showToast('Data berhasil dimuat ulang.', 'success', 2400);
  } catch (err) {
    console.error('Refresh error:', err);
    setLiveBadge(false);
    showToast('Gagal menyegarkan data. Periksa koneksi internet Anda.', 'error');
  } finally {
    if (btn) btn.disabled = false;
  }
}

function rebuildReviewStats() {
  const stats = new Map();
  for (const rev of state.reviews) {
    if (!rev.idSchool) continue;
    if (!stats.has(rev.idSchool)) {
      stats.set(rev.idSchool, { sum: 0, count: 0, average: 0 });
    }
    const entry = stats.get(rev.idSchool);
    entry.sum += rev.rating;
    entry.count += 1;
    entry.average = entry.sum / entry.count;
  }
  state.reviewStatsBySchool = stats;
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
  onDataUpdated({ schools: true });
}

function onDataUpdated({ schools = false, drafts = false, users = false, reviews = false } = {}) {
  updateCountsAndKpis();
  if (schools || drafts) renderAnalyticsCharts();
  if (schools || reviews) renderOverviewMapMarkers({ fit: schools && !overviewMarkersLayer?.getLayers().length });
  if (drafts || reviews || schools) renderActivityFeed();
  if (schools) renderSchoolsTable();
  if (drafts) renderDraftsTable();
  if (users || drafts || reviews) renderUsersTable();
  if (reviews || schools) renderReviewsList();
  populatePrintReport();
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
  const totalSeats = state.schools.reduce((sum, s) => sum + s.totalKuota, 0);

  const verifiedSchools = state.schools.filter((s) => s.isPhotoVerified).length;
  const verifiedPct = totalSchools > 0 ? Math.round((verifiedSchools / totalSchools) * 100) : 0;
  const totalPhotos = state.schools.reduce(
    (sum, s) => sum + (s.galeriFasilitas.length || (s.fotoUtama ? 1 : 0)),
    0,
  );

  const totalDrafts = state.drafts.length;
  const waitingDrafts = state.drafts.filter((d) => d.statusSeleksi < 4).length;
  const readyDrafts = state.drafts.filter((d) => d.statusSeleksi === 3).length;
  const doneDrafts = state.drafts.filter((d) => d.statusSeleksi === 4).length;

  const totalUsers = state.users.length;
  const siswaCount = state.users.filter((u) => u.role === 'siswa').length;
  const ortuCount = state.users.filter((u) => u.role === 'orang_tua').length;
  const adminCount = state.users.filter((u) => u.role === 'admin').length;

  const totalReviews = state.reviews.length;
  const avgRating = totalReviews > 0
    ? state.reviews.reduce((sum, r) => sum + r.rating, 0) / totalReviews
    : 0;

  // Sidebar live counters
  setText('badge-count-schools', formatNumberId(totalSchools));
  const draftsBadge = document.getElementById('badge-count-drafts');
  if (draftsBadge) {
    draftsBadge.textContent = formatNumberId(totalDrafts);
    draftsBadge.classList.toggle('sidebar-count--alert', readyDrafts > 0 && state.activeTab !== 'drafts');
    draftsBadge.title = readyDrafts > 0 ? `${readyDrafts} siap verifikasi` : `${totalDrafts} total draf`;
  }
  setText('badge-count-users', formatNumberId(totalUsers));
  setText('badge-count-reviews', formatNumberId(totalReviews));

  // Animated KPI Count-Up (Tab 1)
  animateCountUp(document.getElementById('kpi-schools'), totalSchools, { duration: 700 });
  setText(
    'kpi-schools-sub',
    `${formatNumberId(uniqueRegions)} Kab/Kota · ${formatNumberId(totalSeats)} kursi`,
  );

  animateCountUp(document.getElementById('kpi-verified'), verifiedSchools, {
    duration: 720,
    suffix: totalSchools > 0 ? ` / ${formatNumberId(totalSchools)}` : '',
  });
  setText(
    'kpi-verified-sub',
    `${verifiedPct}% terverifikasi · ${formatNumberId(totalPhotos)} foto galeri`,
  );

  animateCountUp(document.getElementById('kpi-drafts'), totalDrafts, { duration: 740 });
  setText(
    'kpi-drafts-sub',
    `${formatNumberId(waitingDrafts)} menunggu · ${formatNumberId(doneDrafts)} selesai`,
  );

  animateCountUp(document.getElementById('kpi-users'), totalUsers, { duration: 760 });
  const ratingEl = document.getElementById('kpi-avg-rating');
  if (ratingEl) {
    if (totalReviews > 0) {
      animateCountUp(ratingEl, avgRating, { duration: 760, decimals: 1, prefix: '★ ' });
    } else {
      ratingEl.textContent = '—';
    }
  }
  setText('kpi-reviews-count', formatNumberId(totalReviews));

  // Tab 4 Role summary cards count-up
  animateCountUp(document.getElementById('role-count-all'), totalUsers, { duration: 550 });
  animateCountUp(document.getElementById('role-count-siswa'), siswaCount, { duration: 550 });
  animateCountUp(document.getElementById('role-count-ortu'), ortuCount, { duration: 550 });
  animateCountUp(document.getElementById('role-count-admin'), adminCount, { duration: 550 });
}

/* =========================================================================
 * Sidebar Sliding Indicator & Tab Crossfade Navigation
 * ========================================================================= */

function updateSidebarIndicator() {
  const nav = document.getElementById('sidebar-nav');
  const indicator = document.getElementById('sidebar-indicator');
  const activeBtn = nav?.querySelector('.sidebar-btn.is-active');
  if (!nav || !indicator || !activeBtn) return;

  const top = activeBtn.offsetTop;
  const height = activeBtn.offsetHeight;
  if (height <= 0) return;

  indicator.style.transform = `translateY(${top}px)`;
  indicator.style.height = `${height}px`;
  indicator.classList.add('is-ready');
}

function activateTab(tab, { animate = true } = {}) {
  if (!(tab in TAB_META)) return;
  state.activeTab = tab;

  document.querySelectorAll('[data-admin-tab]').forEach((b) => {
    const isActive = b.getAttribute('data-admin-tab') === tab;
    b.classList.toggle('is-active', isActive);
    b.setAttribute('aria-current', isActive ? 'page' : 'false');
  });

  ['overview', 'schools', 'drafts', 'users', 'reviews'].forEach((key) => {
    const section = document.getElementById(`tab-${key}`);
    if (!section) return;
    const isShow = key === tab;
    section.classList.toggle('hidden', !isShow);
    if (isShow && animate) {
      section.style.animation = 'none';
      void section.offsetWidth;
      section.style.animation = '';
    }
  });

  setText('admin-page-title', TAB_META[tab].title);
  setText('admin-page-subtitle', TAB_META[tab].subtitle);

  // Perbarui warna alert badge draf
  const readyDrafts = state.drafts.filter((d) => d.statusSeleksi === 3).length;
  document.getElementById('badge-count-drafts')?.classList.toggle(
    'sidebar-count--alert',
    readyDrafts > 0 && tab !== 'drafts',
  );

  window.requestAnimationFrame(updateSidebarIndicator);

  if (tab === 'overview') {
    window.setTimeout(() => {
      overviewMap?.invalidateSize();
      jenjangChart?.resize();
      quotaChart?.resize();
    }, 100);
  }
  populatePrintReport();
}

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
      if (!tab) return;
      activateTab(tab, { animate: true });
      closeSidebar();
    });
  });

  document.getElementById('refresh-data-btn')?.addEventListener('click', manualRefreshData);
}

/* =========================================================================
 * TAB 1 — RINGKASAN & ANALITIK (CHART.JS + PETA 24 SEKOLAH + AKTIVITAS)
 * ========================================================================= */

function initOverviewControls() {
  // Toggle mode grafik 1 (Jumlah sekolah vs Daya tampung)
  document.getElementById('chart-jenjang-toggle')?.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-jenjang-mode]');
    if (!btn) return;
    const mode = btn.getAttribute('data-jenjang-mode');
    if (mode !== 'count' && mode !== 'quota') return;
    state.charts.jenjangMode = mode;
    document.querySelectorAll('#chart-jenjang-toggle [data-jenjang-mode]').forEach((b) => {
      b.classList.toggle('is-active', b === btn);
    });
    setText(
      'chart-jenjang-title',
      mode === 'count' ? 'Sekolah per Jenjang' : 'Kursi per Jenjang',
    );
    setText(
      'chart-jenjang-sub',
      mode === 'count'
        ? 'Jumlah SD, SMP, SMA, dan SMK'
        : 'Total daya tampung tiap jenjang',
    );
    renderJenjangChart();
  });

  // Toggle mode grafik 2 (Kuota 4 Jalur vs Status Tahap Draf PPDB)
  document.getElementById('chart-quota-toggle')?.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-quota-mode]');
    if (!btn) return;
    const mode = btn.getAttribute('data-quota-mode');
    if (mode !== 'jalur' && mode !== 'stages') return;
    state.charts.quotaMode = mode;
    document.querySelectorAll('#chart-quota-toggle [data-quota-mode]').forEach((b) => {
      b.classList.toggle('is-active', b === btn);
    });
    setText(
      'chart-quota-title',
      mode === 'jalur' ? 'Kuota 4 Jalur' : 'Tahap Draf PPDB',
    );
    setText(
      'chart-quota-sub',
      mode === 'jalur'
        ? 'Total kursi Zonasi, Prestasi, Afirmasi, dan Mutasi'
        : 'Jumlah draf dari tahap 1 sampai 4',
    );
    renderQuotaChart();
  });

  // Filter aktivitas terbaru
  document.getElementById('activity-filter-pills')?.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-activity-filter]');
    if (!btn) return;
    const mode = btn.getAttribute('data-activity-filter');
    if (!mode) return;
    state.activityFilter = mode;
    document.querySelectorAll('#activity-filter-pills [data-activity-filter]').forEach((b) => {
      b.classList.toggle('is-active', b === btn);
    });
    renderActivityFeed();
  });

  // Layer switcher peta dashboard
  document.getElementById('overview-map-layers')?.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-overview-layer]');
    if (!btn || !overviewMap) return;
    const key = btn.getAttribute('data-overview-layer');
    if (!key || !overviewTileLayers[key] || key === overviewLayerKey) return;
    if (overviewActiveTile) overviewMap.removeLayer(overviewActiveTile);
    overviewActiveTile = overviewTileLayers[key];
    overviewActiveTile.addTo(overviewMap);
    overviewLayerKey = key;
    document.querySelectorAll('#overview-map-layers [data-overview-layer]').forEach((b) => {
      b.classList.toggle('is-active', b === btn);
    });
  });

  document.getElementById('overview-map-recenter')?.addEventListener('click', () => {
    fitOverviewMap();
  });
}

function getChartThemePalette() {
  const isDark = document.documentElement.getAttribute('data-theme') === 'dark';
  return {
    isDark,
    text: isDark ? '#A1A1AA' : '#3F3F46',
    muted: '#71717A',
    grid: isDark ? 'rgba(255, 255, 255, 0.08)' : 'rgba(0, 0, 0, 0.07)',
    surface: isDark ? '#0E0E10' : '#FFFFFF',
    tooltipBg: isDark ? '#0E0E10' : '#18181B',
    border: isDark ? '#242427' : 'rgba(0, 0, 0, 0.10)',
  };
}

function renderAnalyticsCharts() {
  if (typeof window.Chart === 'undefined') return;
  renderJenjangChart();
  renderQuotaChart();
}

function renderJenjangChart() {
  const canvas = document.getElementById('chart-jenjang');
  if (!canvas || typeof window.Chart === 'undefined') return;

  const palette = getChartThemePalette();
  const isQuota = state.charts.jenjangMode === 'quota';
  const labels = [...JENJANG_OPTIONS];
  const values = labels.map((j) =>
    state.schools
      .filter((s) => s.jenjang.toUpperCase() === j)
      .reduce((acc, s) => acc + (isQuota ? s.totalKuota : 1), 0),
  );
  const colors = ['#EF4444', '#0EA5E9', '#10B981', '#8B5CF6'];

  if (jenjangChart) {
    jenjangChart.destroy();
    jenjangChart = null;
  }

  jenjangChart = new window.Chart(canvas.getContext('2d'), {
    type: isQuota ? 'bar' : 'doughnut',
    data: {
      labels,
      datasets: [
        {
          label: isQuota ? 'Total Kursi' : 'Jumlah Sekolah',
          data: values,
          backgroundColor: colors.map((c) => (isQuota ? `${c}CC` : c)),
          borderColor: isQuota ? colors : palette.surface,
          borderWidth: isQuota ? 1.5 : 3,
          borderRadius: isQuota ? 10 : 4,
          hoverOffset: isQuota ? 0 : 8,
        },
      ],
    },
    options: {
      responsive: true,
      maintainAspectRatio: false,
      animation: { duration: 520, easing: 'easeOutQuart' },
      cutout: isQuota ? undefined : '64%',
      plugins: {
        legend: {
          display: !isQuota,
          position: 'right',
          labels: {
            color: palette.text,
            usePointStyle: true,
            pointStyle: 'circle',
            padding: 16,
            font: { family: 'Plus Jakarta Sans, sans-serif', size: 12, weight: '600' },
            generateLabels: (chart) => {
              const data = chart.data;
              const sum = values.reduce((a, b) => a + b, 0) || 1;
              return data.labels.map((lbl, i) => ({
                text: `${lbl} — ${formatNumberId(values[i])} (${Math.round((values[i] / sum) * 100)}%)`,
                fillStyle: colors[i],
                strokeStyle: colors[i],
                fontColor: palette.text,
                index: i,
              }));
            },
          },
        },
        tooltip: {
          backgroundColor: palette.tooltipBg,
          borderColor: palette.border,
          borderWidth: 1,
          titleColor: '#FAFAFA',
          bodyColor: '#D4D4D8',
          padding: 10,
          cornerRadius: 10,
          callbacks: {
            label: (ctx) => {
              const v = Number(ctx.raw || 0);
              return isQuota
                ? ` ${formatNumberId(v)} kursi`
                : ` ${formatNumberId(v)} sekolah`;
            },
          },
        },
      },
      scales: isQuota
        ? {
            x: {
              grid: { display: false },
              ticks: { color: palette.text, font: { family: 'Plus Jakarta Sans, sans-serif', weight: '700' } },
            },
            y: {
              beginAtZero: true,
              grid: { color: palette.grid },
              ticks: { color: palette.muted, font: { family: 'Plus Jakarta Sans, sans-serif' } },
            },
          }
        : undefined,
    },
  });
}

function renderQuotaChart() {
  const canvas = document.getElementById('chart-quota');
  if (!canvas || typeof window.Chart === 'undefined') return;

  const palette = getChartThemePalette();
  const isStages = state.charts.quotaMode === 'stages';

  const labels = isStages
    ? ['Tahap 1 · Draf', 'Tahap 2 · Berkas', 'Tahap 3 · Siap Verif.', 'Tahap 4 · Selesai']
    : [...PPDB_JALUR];

  const values = isStages
    ? [1, 2, 3, 4].map((st) => state.drafts.filter((d) => d.statusSeleksi === st).length)
    : PPDB_JALUR.map((j) => state.schools.reduce((sum, s) => sum + Number(s.kuota[j] || 0), 0));

  const colors = isStages
    ? ['#71717A', '#F59E0B', '#0EA5E9', '#10B981']
    : ['#10B981', '#0EA5E9', '#F59E0B', '#8B5CF6'];

  const total = values.reduce((a, b) => a + b, 0);

  if (quotaChart) {
    quotaChart.destroy();
    quotaChart = null;
  }

  quotaChart = new window.Chart(canvas.getContext('2d'), {
    type: 'bar',
    data: {
      labels,
      datasets: [
        {
          label: isStages ? 'Jumlah Draf' : 'Total Kuota (Kursi)',
          data: values,
          backgroundColor: colors.map((c) => `${c}CC`),
          borderColor: colors,
          borderWidth: 1.5,
          borderRadius: 9,
          barThickness: 26,
        },
      ],
    },
    options: {
      indexAxis: 'y',
      responsive: true,
      maintainAspectRatio: false,
      animation: { duration: 520, easing: 'easeOutQuart' },
      plugins: {
        legend: { display: false },
        tooltip: {
          backgroundColor: palette.tooltipBg,
          borderColor: palette.border,
          borderWidth: 1,
          titleColor: '#FAFAFA',
          bodyColor: '#D4D4D8',
          padding: 10,
          cornerRadius: 10,
          callbacks: {
            label: (ctx) => {
              const v = Number(ctx.raw || 0);
              const pct = total > 0 ? Math.round((v / total) * 100) : 0;
              return isStages
                ? ` ${formatNumberId(v)} draf (${pct}%)`
                : ` ${formatNumberId(v)} kursi (${pct}%)`;
            },
          },
        },
      },
      scales: {
        x: {
          beginAtZero: true,
          grid: { color: palette.grid },
          ticks: {
            color: palette.muted,
            precision: 0,
            font: { family: 'Plus Jakarta Sans, sans-serif' },
          },
        },
        y: {
          grid: { display: false },
          ticks: {
            color: palette.text,
            font: { family: 'Plus Jakarta Sans, sans-serif', size: 12, weight: '600' },
          },
        },
      },
    },
  });
}

function ensureOverviewMap() {
  const el = document.getElementById('overview-map');
  if (!el || typeof window.L === 'undefined' || overviewMap) return;

  overviewMap = window.L.map(el, {
    center: [LAMPUNG_MAP_CENTER.lat, LAMPUNG_MAP_CENTER.lng],
    zoom: LAMPUNG_MAP_CENTER.zoom,
    scrollWheelZoom: false,
    zoomControl: true,
  });

  overviewMap.on('click', () => overviewMap.scrollWheelZoom.enable());
  el.addEventListener('mouseleave', () => overviewMap.scrollWheelZoom.disable());

  overviewTileLayers = {};
  for (const [key, cfg] of Object.entries(MAP_LAYERS)) {
    overviewTileLayers[key] = window.L.tileLayer(cfg.url, {
      attribution: cfg.attribution,
      maxZoom: cfg.maxZoom,
    });
  }
  overviewActiveTile = overviewTileLayers.osm;
  overviewActiveTile.addTo(overviewMap);
  overviewMarkersLayer = window.L.layerGroup().addTo(overviewMap);

  el.addEventListener('click', (event) => {
    const btn = event.target.closest('[data-overview-edit]');
    if (!btn) return;
    const id = btn.getAttribute('data-overview-edit');
    const school = state.schoolById.get(id);
    if (school) openSchoolFormDrawer(school);
  });

  if (state.schools.length > 0) {
    renderOverviewMapMarkers({ fit: true });
  }
}

function renderOverviewMapMarkers({ fit = false } = {}) {
  if (!overviewMap || !overviewMarkersLayer || typeof window.L === 'undefined') return;
  overviewMarkersLayer.clearLayers();

  for (const s of state.schools) {
    if (!Number.isFinite(s.latitude) || !Number.isFinite(s.longitude)) continue;
    if (s.latitude === 0 && s.longitude === 0) continue;

    const jMod = `school-pin--${String(s.jenjang || 'sma').toLowerCase()}`;
    const icon = window.L.divIcon({
      className: '',
      html: `<div class="school-pin school-pin--drop ${escapeHtml(jMod)}" title="${escapeHtml(s.namaSekolah)}"><span>${escapeHtml(s.jenjang)}</span></div>`,
      iconSize: [34, 34],
      iconAnchor: [17, 32],
      popupAnchor: [0, -28],
    });

    const photo = safeUrl(s.fotoUtama);
    const revStat = state.reviewStatsBySchool.get(s.idSchool);
    const ratingLine = revStat && revStat.count > 0
      ? `★ ${formatDecimalId(revStat.average, 1)} (${revStat.count} ulasan)`
      : 'Belum ada ulasan';

    const popupHtml = `
      <div class="map-popup">
        ${photo ? `<img class="map-popup__img" src="${escapeHtml(photo)}" alt="${escapeHtml(s.namaSekolah)}" loading="lazy">` : ''}
        <div class="map-popup__body">
          <h4 class="map-popup__title">${escapeHtml(s.namaSekolah)}</h4>
          <p class="map-popup__meta tabular">
            ${escapeHtml(s.jenjang)} &middot; Akred. ${escapeHtml(s.akreditasi)} &middot; ${formatNumberId(s.totalKuota)} kursi<br>
            ${escapeHtml(shortKabupaten(s.kabupaten))} &middot; ${escapeHtml(ratingLine)}
          </p>
          <button type="button" class="btn btn--primary map-popup__btn" data-overview-edit="${escapeHtml(s.idSchool)}">
            Edit Sekolah
          </button>
        </div>
      </div>
    `;

    window.L.marker([s.latitude, s.longitude], { icon })
      .bindPopup(popupHtml, { maxWidth: 260 })
      .addTo(overviewMarkersLayer);
  }

  if (fit) fitOverviewMap();
}

function fitOverviewMap() {
  if (!overviewMap || typeof window.L === 'undefined') return;
  const coords = state.schools
    .filter((s) => Number.isFinite(s.latitude) && Number.isFinite(s.longitude) && (s.latitude !== 0 || s.longitude !== 0))
    .map((s) => [s.latitude, s.longitude]);
  if (coords.length === 0) {
    overviewMap.setView([LAMPUNG_MAP_CENTER.lat, LAMPUNG_MAP_CENTER.lng], LAMPUNG_MAP_CENTER.zoom);
    return;
  }
  overviewMap.fitBounds(window.L.latLngBounds(coords), { padding: [36, 36], maxZoom: 12, animate: true });
}

function renderActivityFeed() {
  const container = document.getElementById('overview-activity-list');
  if (!container) return;

  const items = [];
  if (state.activityFilter === 'all' || state.activityFilter === 'draft') {
    for (const d of state.drafts.slice(0, 12)) {
      const stage = getStageInfo(d.statusSeleksi);
      items.push({
        type: 'draft',
        id: d.idRegistrasi,
        time: d.createdAt.getTime(),
        timeLabel: formatRelativeTimeId(d.createdAt),
        title: d.namaSiswa || 'Pendaftar',
        desc: `${d.namaSekolah || 'Sekolah'} · Jalur ${d.jalurPilihan} · Tahap ${stage.value}/4 (${stage.operatorLabel})`,
        badgeClass: stagePillClass(d.statusSeleksi),
        badgeText: d.statusSeleksi === 3 ? 'Perlu Verif.' : `Tahap ${stage.value}`,
      });
    }
  }

  if (state.activityFilter === 'all' || state.activityFilter === 'review') {
    for (const r of state.reviews.slice(0, 12)) {
      const schoolName = state.schoolById.get(r.idSchool)?.namaSekolah || r.idSchool;
      items.push({
        type: 'review',
        id: r.idReview,
        time: r.updatedAt.getTime(),
        timeLabel: formatRelativeTimeId(r.updatedAt),
        title: `${r.authorName} · ★${r.rating}`,
        desc: `${schoolName}: "${r.komentar}"`,
        badgeClass: 'pill pill--amber',
        badgeText: `${r.rating}★`,
      });
    }
  }

  items.sort((a, b) => b.time - a.time);
  const top = items.slice(0, 10);

  if (top.length === 0) {
    container.innerHTML = `
      <div class="empty-state" style="padding:36px 14px;">
        <p class="empty-state__title">Belum ada aktivitas</p>
        <p class="empty-state__desc">Draf PPDB dan ulasan baru akan muncul di sini.</p>
      </div>
    `;
    return;
  }

  container.innerHTML = top.map((item) => {
    const iconHtml = item.type === 'draft'
      ? `<div class="icon-badge icon-badge--indigo" style="width:34px;height:34px;border-radius:10px;" aria-hidden="true"><svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M9 11l3 3L22 4"/><path d="M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11"/></svg></div>`
      : `<div class="icon-badge icon-badge--amber" style="width:34px;height:34px;border-radius:10px;" aria-hidden="true"><svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"/></svg></div>`;

    return `
      <div class="activity-item" data-act-type="${escapeHtml(item.type)}" data-act-id="${escapeHtml(item.id)}" role="button" tabindex="0">
        ${iconHtml}
        <div class="activity-item__body">
          <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
            <span class="activity-item__title">${escapeHtml(item.title)}</span>
            <span class="${item.badgeClass}" style="padding:2px 7px;font-size:10.5px;">${escapeHtml(item.badgeText)}</span>
          </div>
          <div class="activity-item__desc">${escapeHtml(item.desc)}</div>
          <div class="activity-item__time tabular">${escapeHtml(item.timeLabel)}</div>
        </div>
      </div>
    `;
  }).join('');

  container.querySelectorAll('.activity-item').forEach((row) => {
    const open = () => {
      const type = row.getAttribute('data-act-type');
      const id = row.getAttribute('data-act-id');
      if (type === 'draft') {
        const d = state.drafts.find((x) => x.idRegistrasi === id);
        if (d) openDraftDrawer(d);
      } else {
        activateTab('reviews', { animate: true });
      }
    };
    row.addEventListener('click', open);
    row.addEventListener('keydown', (e) => {
      if (e.key === 'Enter' || e.key === ' ') {
        e.preventDefault();
        open();
      }
    });
  });
}

/* =========================================================================
 * Filter & Tombol Aksi Global (Ekspor CSV & Sinkronkan 24 Sekolah)
 * ========================================================================= */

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

  const userRoleSelect = document.getElementById('admin-user-role');
  document.getElementById('admin-user-search')?.addEventListener('input', (e) => {
    state.filters.userSearch = e.target.value.trim();
    renderUsersTable();
  });
  userRoleSelect?.addEventListener('change', (e) => {
    setUserRoleFilter(e.target.value);
  });
  document.getElementById('role-summary-grid')?.addEventListener('click', (e) => {
    const card = e.target.closest('[data-role-card]');
    if (!card) return;
    setUserRoleFilter(card.getAttribute('data-role-card') || '');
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

function setUserRoleFilter(role) {
  state.filters.userRole = role;
  const select = document.getElementById('admin-user-role');
  if (select && select.value !== role) select.value = role;
  document.querySelectorAll('#role-summary-grid [data-role-card]').forEach((card) => {
    card.classList.toggle('is-active', (card.getAttribute('data-role-card') || '') === role);
  });
  renderUsersTable();
}

function initActionButtons() {
  document.querySelectorAll('[data-print-report]').forEach((btn) => {
    btn.addEventListener('click', triggerPrintReport);
  });
  document.getElementById('sync-schools-btn')?.addEventListener('click', promptSyncFallbackSchools);
  document.getElementById('export-schools-csv-btn')?.addEventListener('click', exportSchoolsCsv);
  document.getElementById('export-drafts-csv-btn')?.addEventListener('click', exportDraftsCsv);
  document.getElementById('export-users-csv-btn')?.addEventListener('click', exportUsersCsv);
  document.getElementById('export-reviews-csv-btn')?.addEventListener('click', exportReviewsCsv);
}

/* =========================================================================
 * Cetak Rekap Laporan A4 (PDF) — Hemat Tinta & Adaptif Sesuai Tab Aktif
 * ========================================================================= */

function formatPrintTimestamp(date = new Date()) {
  try {
    const formatted = new Intl.DateTimeFormat('id-ID', {
      day: 'numeric',
      month: 'long',
      year: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
    }).format(date);
    return `${formatted} WIB`;
  } catch {
    return formatDateTimeId(date);
  }
}

function getActivePrintScopeInfo() {
  switch (state.activeTab) {
    case 'schools': {
      const filtered = getFilteredSchools();
      const parts = [];
      if (state.filters.schoolKab) parts.push(shortKabupaten(state.filters.schoolKab));
      if (state.filters.schoolJenjang) parts.push(`Jenjang ${state.filters.schoolJenjang}`);
      if (state.filters.schoolSearch) parts.push(`Cari "${state.filters.schoolSearch}"`);
      return {
        scope: `Laporan: Data Sekolah Negeri (${formatNumberId(filtered.length)} dari ${formatNumberId(state.schools.length)} sekolah)`,
        filter: parts.length > 0 ? parts.join(' · ') : 'Semua wilayah & jenjang',
      };
    }
    case 'drafts': {
      const filtered = getFilteredDrafts();
      const parts = [];
      if (state.filters.draftStage) {
        const st = getStageInfo(Number(state.filters.draftStage));
        parts.push(`Tahap ${st.value} (${st.operatorLabel})`);
      }
      if (state.filters.draftSearch) parts.push(`Cari "${state.filters.draftSearch}"`);
      return {
        scope: `Laporan: Validasi Draf Simulasi PPDB (${formatNumberId(filtered.length)} dari ${formatNumberId(state.drafts.length)} draf)`,
        filter: parts.length > 0 ? parts.join(' · ') : 'Semua tahap (1–4)',
      };
    }
    case 'users': {
      const filtered = getFilteredUsers();
      const parts = [];
      if (state.filters.userRole) parts.push(`Peran ${labelForRole(state.filters.userRole)}`);
      if (state.filters.userSearch) parts.push(`Cari "${state.filters.userSearch}"`);
      return {
        scope: `Laporan: Pengguna & Peran (${formatNumberId(filtered.length)} dari ${formatNumberId(state.users.length)} akun)`,
        filter: parts.length > 0 ? parts.join(' · ') : 'Semua peran pengguna',
      };
    }
    case 'reviews': {
      const filtered = getFilteredReviews();
      const parts = [];
      if (state.filters.reviewSchool) {
        const sName = state.schoolById.get(state.filters.reviewSchool)?.namaSekolah || state.filters.reviewSchool;
        parts.push(sName);
      }
      if (state.filters.reviewRating) parts.push(`Rating ${state.filters.reviewRating}★`);
      if (state.filters.reviewSearch) parts.push(`Cari "${state.filters.reviewSearch}"`);
      return {
        scope: `Laporan: Moderasi Ulasan Sekolah (${formatNumberId(filtered.length)} dari ${formatNumberId(state.reviews.length)} ulasan)`,
        filter: parts.length > 0 ? parts.join(' · ') : 'Semua sekolah & rating',
      };
    }
    default:
      return {
        scope: 'Laporan: Ringkasan Statistik & Rekap Sekolah Negeri',
        filter: 'Seluruh Provinsi Lampung (15 Kab/Kota)',
      };
  }
}

function renderOverviewPrintTables() {
  const jenjangTbody = document.getElementById('print-overview-jenjang-tbody');
  if (jenjangTbody) {
    let sumCount = 0;
    let sumZ = 0;
    let sumP = 0;
    let sumA = 0;
    let sumM = 0;
    let sumTotal = 0;

    const rowsHtml = JENJANG_OPTIONS.map((jenjang) => {
      const group = state.schools.filter((s) => s.jenjang.toUpperCase() === jenjang);
      const cnt = group.length;
      const z = group.reduce((acc, s) => acc + Number(s.kuota.Zonasi || 0), 0);
      const p = group.reduce((acc, s) => acc + Number(s.kuota.Prestasi || 0), 0);
      const a = group.reduce((acc, s) => acc + Number(s.kuota.Afirmasi || 0), 0);
      const m = group.reduce((acc, s) => acc + Number(s.kuota.Mutasi || 0), 0);
      const tot = group.reduce((acc, s) => acc + Number(s.totalKuota || 0), 0);
      sumCount += cnt;
      sumZ += z;
      sumP += p;
      sumA += a;
      sumM += m;
      sumTotal += tot;

      return `
        <tr>
          <td><strong>${escapeHtml(jenjang)}</strong></td>
          <td>${formatNumberId(cnt)}</td>
          <td>${formatNumberId(z)}</td>
          <td>${formatNumberId(p)}</td>
          <td>${formatNumberId(a)}</td>
          <td>${formatNumberId(m)}</td>
          <td><strong>${formatNumberId(tot)}</strong></td>
        </tr>
      `;
    }).join('');

    jenjangTbody.innerHTML = `${rowsHtml}
      <tr class="print-table__total-row">
        <td>Total</td>
        <td>${formatNumberId(sumCount)}</td>
        <td>${formatNumberId(sumZ)}</td>
        <td>${formatNumberId(sumP)}</td>
        <td>${formatNumberId(sumA)}</td>
        <td>${formatNumberId(sumM)}</td>
        <td>${formatNumberId(sumTotal)}</td>
      </tr>
    `;
  }

  const stagesTbody = document.getElementById('print-overview-stages-tbody');
  if (stagesTbody) {
    const totalDrafts = state.drafts.length;
    const rowsHtml = PPDB_STAGES.map((st) => {
      const cnt = state.drafts.filter((d) => d.statusSeleksi === st.value).length;
      const pct = totalDrafts > 0 ? `${Math.round((cnt / totalDrafts) * 100)}%` : '0%';
      return `
        <tr>
          <td><strong>Tahap ${st.value}</strong></td>
          <td>${escapeHtml(st.operatorLabel)}</td>
          <td>${formatNumberId(cnt)}</td>
          <td>${pct}</td>
        </tr>
      `;
    }).join('');

    stagesTbody.innerHTML = `${rowsHtml}
      <tr class="print-table__total-row">
        <td colspan="2">Total Draf Masuk</td>
        <td>${formatNumberId(totalDrafts)}</td>
        <td>${totalDrafts > 0 ? '100%' : '0%'}</td>
      </tr>
    `;
  }

  const schoolsTbody = document.getElementById('print-overview-schools-tbody');
  if (schoolsTbody) {
    if (state.schools.length === 0) {
      schoolsTbody.innerHTML = '<tr><td colspan="8" style="text-align:center;">Belum ada data sekolah.</td></tr>';
    } else {
      schoolsTbody.innerHTML = state.schools.map((s, idx) => {
        const rev = state.reviewStatsBySchool.get(s.idSchool);
        const ratingLabel = rev && rev.count > 0
          ? `${formatDecimalId(rev.average, 1)} (${rev.count})`
          : '—';
        return `
          <tr>
            <td class="tabular">${idx + 1}</td>
            <td><strong>${escapeHtml(s.namaSekolah)}</strong></td>
            <td class="mono tabular">${escapeHtml(s.npsn || '—')}</td>
            <td>${escapeHtml(s.jenjang)}</td>
            <td>${escapeHtml(s.akreditasi || '—')}</td>
            <td>${escapeHtml(shortKabupaten(s.kabupaten))}</td>
            <td class="tabular">${formatNumberId(s.totalKuota)}</td>
            <td class="tabular">${escapeHtml(ratingLabel)}</td>
          </tr>
        `;
      }).join('');
    }
  }
}

function renderReviewsPrintTable(filteredList = getFilteredReviews()) {
  const tbody = document.getElementById('admin-reviews-print-tbody');
  if (!tbody) return;

  if (filteredList.length === 0) {
    tbody.innerHTML = '<tr><td colspan="6" style="text-align:center;">Belum ada ulasan sekolah yang sesuai filter.</td></tr>';
    return;
  }

  tbody.innerHTML = filteredList.map((rev, idx) => {
    const schoolName = state.schoolById.get(rev.idSchool)?.namaSekolah || rev.idSchool || '—';
    const roleMeta = rev.authorRole === 'admin'
      ? 'Operator Terverifikasi'
      : `Lv. ${rev.authorLevel} · ${rev.reviewerStatus}`;
    return `
      <tr>
        <td class="tabular">${idx + 1}</td>
        <td><strong>${escapeHtml(schoolName)}</strong></td>
        <td>
          <div class="table-primary">${escapeHtml(rev.authorName)}</div>
          <div class="table-sub">${escapeHtml(roleMeta)}</div>
        </td>
        <td class="tabular">${rev.rating}/5</td>
        <td>${escapeHtml(rev.komentar)}</td>
        <td class="tabular">${escapeHtml(formatDateTimeId(rev.updatedAt))}${rev.isEdited ? ' (diedit)' : ''}</td>
      </tr>
    `;
  }).join('');
}

function populatePrintReport() {
  const scopeInfo = getActivePrintScopeInfo();
  const operatorLabel = state.adminProfile
    ? `${state.adminProfile.nama}${state.adminProfile.email ? ` (${state.adminProfile.email})` : ''}`
    : 'Operator Sekolah';

  setText('print-report-scope', scopeInfo.scope);
  setText('print-report-date', formatPrintTimestamp(new Date()));
  setText('print-report-operator', operatorLabel);
  setText('print-report-filter', scopeInfo.filter);

  const totalSchools = state.schools.length;
  const uniqueRegions = new Set(state.schools.map((s) => s.kabupaten.toLowerCase()).filter(Boolean)).size;
  const totalSeats = state.schools.reduce((sum, s) => sum + s.totalKuota, 0);
  const verifiedSchools = state.schools.filter((s) => s.isPhotoVerified).length;
  const totalDrafts = state.drafts.length;
  const doneDrafts = state.drafts.filter((d) => d.statusSeleksi === 4).length;
  const totalUsers = state.users.length;
  const totalReviews = state.reviews.length;
  const avgRating = totalReviews > 0
    ? formatDecimalId(state.reviews.reduce((sum, r) => sum + r.rating, 0) / totalReviews, 1)
    : '—';

  setText('print-stat-schools', `${formatNumberId(totalSchools)} sekolah`);
  setText('print-stat-schools-sub', `${formatNumberId(uniqueRegions)} Kab/Kota Lampung`);
  setText('print-stat-seats', `${formatNumberId(totalSeats)} kursi`);
  setText('print-stat-seats-sub', `${formatNumberId(verifiedSchools)}/${formatNumberId(totalSchools)} foto terverifikasi`);
  setText('print-stat-drafts', `${formatNumberId(totalDrafts)} draf`);
  setText('print-stat-drafts-sub', `${formatNumberId(doneDrafts)} terverifikasi selesai`);
  setText('print-stat-users', `${formatNumberId(totalUsers)} akun`);
  setText('print-stat-reviews-sub', `${formatNumberId(totalReviews)} ulasan · rating ${avgRating}`);

  renderOverviewPrintTables();
  renderReviewsPrintTable();
}

function triggerPrintReport() {
  populatePrintReport();
  if (typeof window.print === 'function') {
    window.print();
  }
}

function promptSyncFallbackSchools() {
  openConfirmModal({
    title: 'Sinkronkan 24 Sekolah?',
    message:
      'Menyamakan data 24 sekolah negeri Lampung (termasuk 79 foto asli) dari schools-fallback.json ke Firestore. Sekolah tambahan yang Anda buat tidak akan dihapus.',
    confirmLabel: 'Sinkronkan',
    busyText: 'Menyinkronkan…',
    variant: 'primary',
    extraHtml: `
      <label class="checkbox-row">
        <input type="checkbox" id="sync-overwrite-chk" checked>
        <span>
          <strong style="color:var(--text);">Timpa koordinat &amp; foto bawaan v2.3.1</strong><br>
          <span>Jika tidak dicentang, hanya sekolah baru atau yang belum punya foto terverifikasi yang diperbarui.</span>
        </span>
      </label>
    `,
    onConfirm: async () => {
      const overwriteAll = Boolean(document.getElementById('sync-overwrite-chk')?.checked);
      const res = await fetch('./data/schools-fallback.json', { cache: 'no-cache' });
      if (!res.ok) throw new Error(`Gagal membaca schools-fallback.json (HTTP ${res.status}).`);
      const rawList = await res.json();
      if (!Array.isArray(rawList) || rawList.length === 0) {
        throw new Error('Berkas schools-fallback.json kosong atau tidak valid.');
      }

      const batch = writeBatch(db);
      let written = 0;

      for (const raw of rawList) {
        const s = normalizeSchool(raw, raw.idSchool);
        if (!s.idSchool) continue;
        const existing = state.schoolById.get(s.idSchool);

        if (!overwriteAll && existing && existing.isPhotoVerified && existing.galeriFasilitas.length >= 3) {
          continue;
        }

        const payload = {
          idSchool: s.idSchool,
          namaSekolah: s.namaSekolah,
          jenjang: s.jenjang,
          status: s.status,
          akreditasi: s.akreditasi,
          kabupaten: s.kabupaten,
          kecamatan: s.kecamatan,
          npsn: s.npsn,
          latitude: s.latitude,
          longitude: s.longitude,
          kontakWa: existing?.kontakWa || s.kontakWa || '',
          kuota: s.kuota,
          passingGrade: s.passingGrade,
          fasilitas: s.fasilitas,
          urlPortalPpdb: s.urlPortalPpdb,
          websiteResmi: s.websiteResmi,
          alamatPosko: s.alamatPosko,
          fotoUtama: s.fotoUtama,
          galeriFasilitas: s.galeriFasilitas,
          isPhotoVerified: isVerifiedCloudinaryUrl(s.fotoUtama),
        };
        batch.set(doc(db, COLLECTIONS.schools, s.idSchool), payload, { merge: true });
        written += 1;
      }

      if (written === 0) {
        showToast('Seluruh 24 sekolah sudah terverifikasi dan sinkron.', 'info');
        return;
      }

      await batch.commit();
      showToast(`${written} sekolah resmi berhasil disinkronkan ke Firestore.`, 'success', 4200);
    },
  });
}

function exportSchoolsCsv() {
  const list = getFilteredSchools();
  if (list.length === 0) {
    showToast('Tidak ada data sekolah untuk diekspor.', 'warning');
    return;
  }
  const headers = [
    'ID Dokumen', 'NPSN', 'Nama Sekolah', 'Jenjang', 'Status', 'Akreditasi',
    'Kabupaten / Kota', 'Kecamatan', 'Total Kuota', 'Zonasi', 'Prestasi',
    'Afirmasi', 'Mutasi', 'Passing Grade', 'Latitude', 'Longitude',
    'Foto Terverifikasi', 'Jumlah Foto Galeri', 'Rating Rata-Rata', 'Jumlah Ulasan',
    'Portal PPDB', 'Website Resmi', 'Alamat Posko',
  ];
  const rows = list.map((s) => {
    const rev = state.reviewStatsBySchool.get(s.idSchool);
    return [
      s.idSchool, s.npsn, s.namaSekolah, s.jenjang, s.status, s.akreditasi,
      s.kabupaten, s.kecamatan, s.totalKuota,
      s.kuota.Zonasi || 0, s.kuota.Prestasi || 0, s.kuota.Afirmasi || 0, s.kuota.Mutasi || 0,
      s.passingGrade > 0 ? s.passingGrade.toFixed(1) : '0',
      s.latitude.toFixed(6), s.longitude.toFixed(6),
      s.isPhotoVerified ? 'Ya' : 'Belum', s.galeriFasilitas.length,
      rev && rev.count > 0 ? rev.average.toFixed(2) : '', rev?.count || 0,
      s.urlPortalPpdb, s.websiteResmi, s.alamatPosko,
    ];
  });
  const fname = exportToCsv(`rekap-sekolah-lampung-${todayStamp()}.csv`, headers, rows);
  showToast(`Berhasil mengunduh ${fname} (${list.length} baris).`, 'success');
}

function exportDraftsCsv() {
  const list = getFilteredDrafts();
  if (list.length === 0) {
    showToast('Tidak ada draf PPDB untuk diekspor.', 'warning');
    return;
  }
  const headers = [
    'ID Registrasi', 'Nama Siswa', 'NISN', 'Sekolah Tujuan', 'Jalur Pilihan',
    'Rata-Rata Rapor', 'Jarak (meter)', 'Status Tahap', 'Label Tahap',
    'Catatan Operator', 'Validator', 'Tanggal Dibuat',
  ];
  const rows = list.map((d) => {
    const st = getStageInfo(d.statusSeleksi);
    return [
      d.idRegistrasi, d.namaSiswa, d.nisn, d.namaSekolah, d.jalurPilihan,
      d.rataRataRapor.toFixed(2), Math.round(d.jarakMeter || 0),
      d.statusSeleksi, st.operatorLabel, d.catatanOperator, d.validatedBy,
      formatDateTimeId(d.createdAt),
    ];
  });
  const fname = exportToCsv(`rekap-draf-ppdb-${todayStamp()}.csv`, headers, rows);
  showToast(`Berhasil mengunduh ${fname} (${list.length} baris).`, 'success');
}

function exportUsersCsv() {
  const list = getFilteredUsers();
  if (list.length === 0) {
    showToast('Tidak ada data pengguna untuk diekspor.', 'warning');
    return;
  }
  const headers = [
    'UID', 'Nama', 'Email', 'Peran', 'Level', 'XP',
    'NISN (Siswa)', 'Jenjang Tujuan', 'Nilai Rapor', 'Afirmasi', 'Mutasi',
    'Jumlah Anak (Ortu)', 'Lokasi Rumah', 'Koordinat Rumah', 'Jumlah Bookmark', 'Tanggal Daftar',
  ];
  const rows = list.map((u) => {
    const counts = getUserActivityCounts(u.uid);
    const lv = computeUserLevelInfo(u, counts);
    return [
      u.uid, u.nama, u.email, labelForRole(u.role),
      lv.isAdmin ? 'Operator Terverifikasi' : `Lv. ${lv.level} (${lv.title})`, lv.xp,
      u.role === 'siswa' ? u.nisn : '',
      u.role === 'siswa' ? u.jenjangTujuan : '',
      u.role === 'siswa' && u.nilaiRapor !== null ? u.nilaiRapor.toFixed(1) : '',
      u.role === 'siswa' ? (u.isAfirmasi ? 'Ya' : 'Tidak') : '',
      u.role === 'siswa' ? (u.isMutasi ? 'Ya' : 'Tidak') : '',
      u.role === 'orang_tua' ? u.children.length : 0,
      u.homeLabel || (u.hasHomeLocation ? 'Tersimpan' : ''),
      u.hasHomeLocation ? `${u.homeLat.toFixed(6)}, ${u.homeLng.toFixed(6)}` : '',
      u.bookmarks.length,
      u.createdAt ? formatDateTimeId(u.createdAt) : '',
    ];
  });
  const fname = exportToCsv(`rekap-pengguna-${todayStamp()}.csv`, headers, rows);
  showToast(`Berhasil mengunduh ${fname} (${list.length} akun).`, 'success');
}

function exportReviewsCsv() {
  const list = getFilteredReviews();
  if (list.length === 0) {
    showToast('Tidak ada ulasan untuk diekspor.', 'warning');
    return;
  }
  const headers = [
    'ID Ulasan', 'Sekolah', 'Nama Pengulas', 'Status Pengulas', 'Level', 'Lencana',
    'Rating', 'Komentar', 'Diedit', 'Waktu Diperbarui',
  ];
  const rows = list.map((r) => [
    r.idReview,
    state.schoolById.get(r.idSchool)?.namaSekolah || r.idSchool,
    r.authorName, r.reviewerStatus, r.authorLevel, r.authorBadgeTitle,
    r.rating, r.komentar, r.isEdited ? 'Ya' : 'Tidak',
    formatDateTimeId(r.updatedAt),
  ]);
  const fname = exportToCsv(`rekap-ulasan-${todayStamp()}.csv`, headers, rows);
  showToast(`Berhasil mengunduh ${fname} (${list.length} ulasan).`, 'success');
}

/* =========================================================================
 * TAB 2 — KELOLA SEKOLAH (`schools`) — TABEL NO-WRAP
 * ========================================================================= */

function getFilteredSchools() {
  const q = state.filters.schoolSearch.toLowerCase();
  const kab = state.filters.schoolKab.toLowerCase();
  const jenjang = state.filters.schoolJenjang.toUpperCase();

  return state.schools.filter((s) => {
    if (kab && s.kabupaten.toLowerCase() !== kab) return false;
    if (jenjang && s.jenjang.toUpperCase() !== jenjang) return false;
    if (q) {
      const hay = `${s.namaSekolah} ${s.npsn} ${s.kecamatan} ${s.kabupaten}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });
}

function renderSchoolsTable() {
  const tbody = document.getElementById('admin-schools-tbody');
  if (!tbody) return;
  if (!state.loaded.schools) {
    tbody.innerHTML = tableSkeletonRows(6, 6);
    return;
  }

  const filtered = getFilteredSchools();
  if (filtered.length === 0) {
    tbody.innerHTML = `
      <tr>
        <td colspan="6" style="text-align:center;color:var(--text-muted);padding:42px 16px;">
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
      ? '<span class="pill pill--accent">Terverifikasi</span>'
      : '<span class="pill pill--amber">Belum terverif.</span>';
    const pgLabel = s.passingGrade > 0 ? `PG ${formatDecimalId(s.passingGrade, 1)}` : 'Non-nilai';
    const revStat = state.reviewStatsBySchool.get(s.idSchool);
    const revMini = revStat && revStat.count > 0
      ? ` · ★ ${formatDecimalId(revStat.average, 1)}`
      : '';

    return `
      <tr>
        <td>
          <div class="table-school-cell">
            ${
              thumb
                ? `<img src="${escapeHtml(thumb)}" alt="" class="table-thumb" loading="lazy">`
                : '<div class="table-thumb table-thumb--empty">N/A</div>'
            }
            <div style="min-width:0;">
              <div class="table-primary">${escapeHtml(s.namaSekolah)}</div>
              <div class="table-sub mono tabular">NPSN ${escapeHtml(s.npsn || '—')}${escapeHtml(revMini)}</div>
            </div>
          </div>
        </td>
        <td class="cell-nowrap">
          <div class="badge-group">
            <span class="${jenjangPillClass(s.jenjang)}">${escapeHtml(s.jenjang)}</span>
            <span class="pill">Akred. ${escapeHtml(s.akreditasi || '—')}</span>
          </div>
          <div class="table-sub" style="margin-top:4px;">${escapeHtml(s.status || 'Negeri')}</div>
        </td>
        <td class="cell-nowrap">
          <div class="table-primary">${escapeHtml(shortKabupaten(s.kabupaten))}</div>
          <div class="table-sub">${s.kecamatan ? `Kec. ${escapeHtml(s.kecamatan)}` : '—'}</div>
        </td>
        <td class="tabular cell-nowrap">
          <div class="table-primary">${formatNumberId(s.totalKuota)} kursi</div>
          <div class="table-sub">${escapeHtml(pgLabel)}</div>
        </td>
        <td class="cell-nowrap">
          ${verifiedBadge}
          <div class="table-sub tabular" style="margin-top:4px;">${formatNumberId(photoCount)} foto galeri</div>
        </td>
        <td style="text-align:right;" class="cell-nowrap no-print">
          <div class="table-actions">
            <button type="button" class="btn btn--secondary btn--xs" data-edit-school="${escapeHtml(s.idSchool)}">Edit</button>
            <button type="button" class="btn btn--danger-soft btn--xs" data-delete-school="${escapeHtml(s.idSchool)}">Hapus</button>
          </div>
        </td>
      </tr>
    `;
  }).join('');

  tbody.querySelectorAll('[data-edit-school]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const school = state.schoolById.get(btn.getAttribute('data-edit-school'));
      if (school) openSchoolFormDrawer(school);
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
        busyText: 'Menghapus…',
        variant: 'danger',
        onConfirm: async () => {
          await deleteDoc(doc(db, COLLECTIONS.schools, school.idSchool));
          showToast(`"${school.namaSekolah}" berhasil dihapus.`, 'success');
        },
      });
    });
  });
}

/* =========================================================================
 * SLIDE-OVER DRAWER: TAMBAH / EDIT SEKOLAH (3 TAB + LEAFLET + CLOUDINARY)
 * ========================================================================= */

function setSchoolDrawerTab(tabKey) {
  state.activeSchoolDrawerTab = tabKey;
  document.querySelectorAll('#sf-drawer-tabs [data-sf-tab]').forEach((b) => {
    const active = b.getAttribute('data-sf-tab') === tabKey;
    b.classList.toggle('is-active', active);
    b.setAttribute('aria-selected', String(active));
  });
  ['identity', 'map', 'media'].forEach((k) => {
    document.getElementById(`sf-pane-${k}`)?.classList.toggle('hidden', k !== tabKey);
  });

  if (tabKey === 'map') {
    const lat = Number.parseFloat(document.getElementById('sf-lat')?.value || String(LAMPUNG_MAP_CENTER.lat));
    const lng = Number.parseFloat(document.getElementById('sf-lng')?.value || String(LAMPUNG_MAP_CENTER.lng));
    const safeLat = Number.isFinite(lat) ? lat : LAMPUNG_MAP_CENTER.lat;
    const safeLng = Number.isFinite(lng) ? lng : LAMPUNG_MAP_CENTER.lng;
    const isEdit = Boolean((document.getElementById('sf-id')?.value || '').trim());
    window.requestAnimationFrame(() => {
      ensurePickerMap(safeLat, safeLng, isEdit ? 15 : 12);
      window.setTimeout(() => pickerMap?.invalidateSize(), 120);
    });
  }
}

function initSchoolFormDrawer() {
  const backdrop = document.getElementById('school-form-drawer');
  const form = document.getElementById('school-form');

  document.getElementById('add-school-btn')?.addEventListener('click', () => {
    openSchoolFormDrawer(null);
  });

  backdrop?.addEventListener('click', (event) => {
    if (event.target === backdrop || event.target.closest('[data-close-school-drawer]')) {
      closeSchoolFormDrawer();
    }
  });

  document.getElementById('sf-drawer-tabs')?.addEventListener('click', (event) => {
    const btn = event.target.closest('[data-sf-tab]');
    if (!btn) return;
    const key = btn.getAttribute('data-sf-tab');
    if (key) setSchoolDrawerTab(key);
  });

  ['sf-kuota-zonasi', 'sf-kuota-prestasi', 'sf-kuota-afirmasi', 'sf-kuota-mutasi'].forEach((id) => {
    document.getElementById(id)?.addEventListener('input', updateFormTotalKuota);
  });

  const syncManualCoords = () => {
    const lat = Number.parseFloat(document.getElementById('sf-lat')?.value || '');
    const lng = Number.parseFloat(document.getElementById('sf-lng')?.value || '');
    if (Number.isFinite(lat) && Number.isFinite(lng) && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180) {
      updatePickerMarker(lat, lng, { pan: true });
    }
  };
  document.getElementById('sf-lat')?.addEventListener('change', syncManualCoords);
  document.getElementById('sf-lng')?.addEventListener('change', syncManualCoords);

  document.getElementById('sf-center-region-btn')?.addEventListener('click', () => {
    const kab = document.getElementById('sf-kabupaten')?.value || '';
    const region = LAMPUNG_REGIONS.find((r) => r.nama === kab) || LAMPUNG_REGIONS[0];
    setFormCoords(region.lat, region.lng, { zoom: 12 });
    showToast(`Peta dipusatkan ke ${shortKabupaten(region.nama)}.`, 'info', 2000);
  });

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

  document.getElementById('sf-fac-file')?.addEventListener('change', async (event) => {
    const file = event.target.files?.[0];
    event.target.value = '';
    if (file) await handleFacilityPhotoUpload(file);
  });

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
      iconSize: [36, 36],
      iconAnchor: [18, 18],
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
  setVal('sf-lat', Number(lat).toFixed(6));
  setVal('sf-lng', Number(lng).toFixed(6));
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

function readNonNegativeInt(id) {
  const raw = Number.parseInt(document.getElementById(id)?.value || '0', 10);
  return Number.isFinite(raw) && raw > 0 ? raw : 0;
}

function updateFormTotalKuota() {
  const sum =
    readNonNegativeInt('sf-kuota-zonasi') +
    readNonNegativeInt('sf-kuota-prestasi') +
    readNonNegativeInt('sf-kuota-afirmasi') +
    readNonNegativeInt('sf-kuota-mutasi');
  setText('sf-total-kuota', `Total: ${formatNumberId(sum)} kursi`);
}

function openSchoolFormDrawer(existingSchool) {
  const isEdit = Boolean(existingSchool);
  setText('school-drawer-title', isEdit ? `Edit ${existingSchool.namaSekolah}` : 'Tambah Sekolah Baru');
  setText(
    'school-drawer-subtitle',
    isEdit
      ? `ID: ${existingSchool.idSchool} · Langsung tersinkron ke Android.`
      : 'Data disimpan langsung ke Firestore (schools).',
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
  setVal('sf-passing-grade', existingSchool ? Number(existingSchool.passingGrade).toFixed(1) : '80.0');
  updateFormTotalKuota();

  setVal('sf-portal', existingSchool?.urlPortalPpdb || '');
  setVal('sf-website', existingSchool?.websiteResmi || '');
  setVal('sf-wa', existingSchool?.kontakWa || '');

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

  const defaultRegion =
    LAMPUNG_REGIONS.find((r) => r.nama === (existingSchool?.kabupaten || LAMPUNG_REGIONS[0].nama)) ||
    LAMPUNG_REGIONS[0];
  const hasCoords = existingSchool && (existingSchool.latitude !== 0 || existingSchool.longitude !== 0);
  setCoordInputs(
    hasCoords ? existingSchool.latitude : defaultRegion.lat,
    hasCoords ? existingSchool.longitude : defaultRegion.lng,
  );

  setSchoolDrawerTab('identity');

  const backdrop = document.getElementById('school-form-drawer');
  const form = document.getElementById('school-form');
  if (form) form.scrollTop = 0;
  if (!backdrop) return;

  backdrop.hidden = false;
  window.requestAnimationFrame(() => {
    backdrop.classList.add('is-open');
    syncBodyScrollLock();
  });
}

function closeSchoolFormDrawer() {
  const backdrop = document.getElementById('school-form-drawer');
  if (!backdrop) return;
  backdrop.classList.remove('is-open');
  syncBodyScrollLock();
  window.setTimeout(() => {
    if (!backdrop.classList.contains('is-open')) backdrop.hidden = true;
  }, 360);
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
  const count = state.formGallery.length;
  setText('sf-gallery-count', `${formatNumberId(count)} foto`);
  setText('sf-tab-gallery-badge', formatNumberId(count));
  if (!grid) return;

  if (count === 0) {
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
          <div class="gallery-admin-card__desc">${escapeHtml(item.keterangan || 'Tanpa keterangan')}</div>
          <button type="button" class="btn btn--danger-soft btn--xs" style="margin-top:auto;" data-remove-gal="${idx}">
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
    throw new Error('Ukuran foto melebihi batas maksimal 10 MB.');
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
    state.formGallery.push({ nama: facilityName, fotoUrl: url, keterangan: facilityDesc });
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
    setSchoolDrawerTab('identity');
    showToast('Lengkapi Nama Sekolah, NPSN, Kecamatan, dan Alamat Posko PPDB.', 'warning');
    return;
  }

  if (!Number.isFinite(latitude) || !Number.isFinite(longitude) || latitude < -90 || latitude > 90 || longitude < -180 || longitude > 180) {
    setSchoolDrawerTab('map');
    showToast('Koordinat latitude/longitude tidak valid. Pilih titik pada peta.', 'warning');
    return;
  }

  if (!fotoUtama || !safeUrl(fotoUtama)) {
    setSchoolDrawerTab('media');
    setPhotoError('Foto utama gedung sekolah wajib diunggah sebelum menyimpan.');
    showToast('Foto utama gedung wajib diunggah.', 'warning');
    return;
  }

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
    closeSchoolFormDrawer();
    showToast(
      existingId ? `Perubahan "${namaSekolah}" berhasil disimpan.` : `"${namaSekolah}" berhasil ditambahkan.`,
      'success',
    );
  } catch (err) {
    console.error('Gagal menyimpan sekolah:', err);
    showToast(`Gagal menyimpan: ${err.message || err.code || 'periksa izin Firestore'}`, 'error');
  } finally {
    if (submitBtn) {
      submitBtn.disabled = false;
      submitBtn.textContent = 'Simpan Data Sekolah';
    }
  }
}

/* =========================================================================
 * TAB 3 — VALIDASI DRAF PPDB (`ppdb_registrations`) + VISUAL STEPPER DRAWER
 * ========================================================================= */

function stagePillClass(stage) {
  switch (Number(stage)) {
    case 4: return 'pill pill--accent';
    case 3: return 'pill pill--sky';
    case 2: return 'pill pill--amber';
    default: return 'pill';
  }
}

function getFilteredDrafts() {
  const q = state.filters.draftSearch.toLowerCase();
  const stageFilter = state.filters.draftStage;

  return state.drafts.filter((d) => {
    if (stageFilter && String(d.statusSeleksi) !== stageFilter) return false;
    if (q) {
      const hay = `${d.namaSiswa} ${d.nisn} ${d.namaSekolah} ${d.jalurPilihan} ${d.catatanOperator}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });
}

function renderDraftsTable() {
  const tbody = document.getElementById('admin-drafts-tbody');
  if (!tbody) return;
  if (!state.loaded.drafts) {
    tbody.innerHTML = tableSkeletonRows(8, 4);
    return;
  }

  const filtered = getFilteredDrafts();
  setText('admin-drafts-summary', `${formatNumberId(filtered.length)} / ${formatNumberId(state.drafts.length)} draf`);

  if (filtered.length === 0) {
    tbody.innerHTML = `
      <tr>
        <td colspan="8" style="text-align:center;color:var(--text-muted);padding:42px 16px;">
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
      : '<span class="table-sub">Belum ada catatan</span>';

    return `
      <tr>
        <td class="cell-nowrap">
          <div class="table-primary">${escapeHtml(d.namaSiswa || '—')}</div>
          <div class="table-sub tabular">${escapeHtml(formatRelativeTimeId(d.createdAt))}</div>
        </td>
        <td class="mono tabular cell-nowrap">${escapeHtml(d.nisn || '—')}</td>
        <td class="cell-nowrap">
          <div class="table-primary">${escapeHtml(d.namaSekolah || '—')}</div>
          <div class="table-sub tabular">Jarak ${escapeHtml(formatDistanceMeters(d.jarakMeter))}</div>
        </td>
        <td class="cell-nowrap"><span class="pill">${escapeHtml(d.jalurPilihan)}</span></td>
        <td class="tabular cell-nowrap" style="font-weight:800;">${formatDecimalId(d.rataRataRapor, 1)}</td>
        <td class="cell-nowrap">
          <span class="${stagePillClass(d.statusSeleksi)} tabular">
            ${stage.value}/4 &middot; ${escapeHtml(stage.operatorLabel)}
          </span>
        </td>
        <td>${noteHtml}</td>
        <td style="text-align:right;" class="cell-nowrap no-print">
          <div class="table-actions">
            <button type="button" class="btn btn--soft btn--xs" data-verify-draft="${escapeHtml(d.idRegistrasi)}">Verifikasi</button>
            <button type="button" class="btn btn--danger-soft btn--xs" data-delete-draft="${escapeHtml(d.idRegistrasi)}">Hapus</button>
          </div>
        </td>
      </tr>
    `;
  }).join('');

  tbody.querySelectorAll('[data-verify-draft]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const draft = state.drafts.find((d) => d.idRegistrasi === btn.getAttribute('data-verify-draft'));
      if (draft) openDraftDrawer(draft);
    });
  });

  tbody.querySelectorAll('[data-delete-draft]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const draft = state.drafts.find((d) => d.idRegistrasi === btn.getAttribute('data-delete-draft'));
      if (!draft) return;
      openConfirmModal({
        title: 'Hapus Draf Simulasi?',
        message: `Draf milik "${draft.namaSiswa}" (NISN ${draft.nisn}) untuk ${draft.namaSekolah} akan dihapus permanen dari Firestore.`,
        confirmLabel: 'Hapus Draf',
        busyText: 'Menghapus…',
        variant: 'danger',
        onConfirm: async () => {
          await deleteDoc(doc(db, COLLECTIONS.registrations, draft.idRegistrasi));
          showToast(`Draf "${draft.namaSiswa}" telah dihapus.`, 'success');
        },
      });
    });
  });
}

function initDraftDrawer() {
  const backdrop = document.getElementById('draft-drawer');
  const form = document.getElementById('draft-form');

  backdrop?.addEventListener('click', (event) => {
    if (event.target === backdrop || event.target.closest('[data-close-draft-drawer]')) {
      closeDraftDrawer();
    }
  });

  document.getElementById('df-quick-notes')?.addEventListener('click', (e) => {
    const btn = e.target.closest('[data-quick-note]');
    if (!btn) return;
    const note = btn.getAttribute('data-quick-note') || '';
    const textarea = document.getElementById('df-catatan');
    if (textarea) {
      textarea.value = note;
      textarea.focus();
    }
  });

  form?.addEventListener('submit', async (event) => {
    event.preventDefault();
    const id = (document.getElementById('df-id')?.value || '').trim();
    const stageVal = Math.min(4, Math.max(1, Number.parseInt(document.getElementById('df-stage-value')?.value || '1', 10)));
    const catatan = (document.getElementById('df-catatan')?.value || '').trim();
    const validator = state.adminProfile?.nama || state.adminProfile?.email || state.adminProfile?.uid || '';
    if (!id) return;

    const btn = document.getElementById('df-submit-btn');
    if (btn) {
      btn.disabled = true;
      btn.innerHTML = '<span class="spinner" aria-hidden="true"></span> Menyimpan…';
    }

    try {
      const payload = {
        statusSeleksi: stageVal,
        catatanOperator: catatan ? catatan : deleteField(),
      };
      if (validator) payload.validatedBy = validator;

      await updateDoc(doc(db, COLLECTIONS.registrations, id), payload);
      closeDraftDrawer();
      showToast('Status dan catatan verifikasi tersimpan.', 'success');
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

function updateDraftStageUi(stageVal, draft) {
  const safeStage = Math.min(4, Math.max(1, Number(stageVal) || 1));
  setVal('df-stage-value', String(safeStage));

  // Visual 4-stage stepper
  const stepper = document.getElementById('df-visual-stepper');
  if (stepper) {
    const shortLabels = ['Draf', 'Berkas', 'Siap Verif.', 'Selesai'];
    stepper.innerHTML = PPDB_STAGES.map((st, idx) => {
      const isCompleted = st.value < safeStage;
      const isCurrent = st.value === safeStage;
      const cls = isCurrent ? 'is-current' : isCompleted ? 'is-completed' : '';
      const circleContent = isCompleted
        ? '<svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.8" stroke-linecap="round" stroke-linejoin="round"><path d="M20 6 9 17l-5-5"/></svg>'
        : String(st.value);
      return `
        <button type="button" class="stepper-node ${cls}" data-step-pick="${st.value}" aria-pressed="${isCurrent}">
          <span class="stepper-circle tabular">${circleContent}</span>
          <span class="stepper-label">${escapeHtml(shortLabels[idx] || st.operatorLabel)}</span>
        </button>
      `;
    }).join('');

    stepper.querySelectorAll('[data-step-pick]').forEach((btn) => {
      btn.addEventListener('click', () => {
        const picked = Number.parseInt(btn.getAttribute('data-step-pick') || '1', 10);
        updateDraftStageUi(picked, draft);
      });
    });
  }

  // Pratinjau kelengkapan berkas
  const checklist = document.getElementById('df-checklist');
  if (checklist && draft) {
    const extraDoc = draft.jalurPilihan === 'Afirmasi'
      ? 'Bukti KIP / PKH / DTKS'
      : draft.jalurPilihan === 'Mutasi'
        ? 'SK Pindah Tugas Orang Tua'
        : draft.jalurPilihan === 'Prestasi'
          ? 'Piagam / Sertifikat Lomba'
          : 'Surat Pernyataan Domisili';

    const docs = [
      { label: 'NISN 10 Digit Valid', ready: /^[0-9]{10}$/.test(draft.nisn) },
      { label: 'Nilai Rapor Tercatat', ready: draft.rataRataRapor > 0 || safeStage >= 2 },
      { label: 'Kartu Keluarga & Akta', ready: safeStage >= 2 },
      { label: extraDoc, ready: safeStage >= 3 },
    ];
    const readyCount = docs.filter((x) => x.ready).length;
    const badge = document.getElementById('df-checklist-badge');
    if (badge) {
      badge.textContent = `${readyCount}/4 siap`;
      badge.className = readyCount === 4 ? 'pill pill--accent tabular' : 'pill pill--amber tabular';
    }
    checklist.innerHTML = docs.map((item) => `
      <div class="checklist-item ${item.ready ? 'is-ready' : ''}">
        <svg width="15" height="15" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" style="flex-shrink:0;" aria-hidden="true">
          ${item.ready ? '<path d="M20 6 9 17l-5-5"/>' : '<circle cx="12" cy="12" r="9"/>'}
        </svg>
        <span>${escapeHtml(item.label)}</span>
      </div>
    `).join('');
  }

  // Radio cards sinkron
  document.querySelectorAll('#df-stage-options .stage-option').forEach((lbl) => {
    const radio = lbl.querySelector('input[type="radio"]');
    const isSel = Number(radio?.value) === safeStage;
    if (radio) radio.checked = isSel;
    lbl.classList.toggle('is-selected', isSel);
  });
}

function openDraftDrawer(draft) {
  setVal('df-id', draft.idRegistrasi);
  setText('draft-drawer-title', `Verifikasi: ${draft.namaSiswa}`);
  setText('draft-drawer-subtitle', `${draft.namaSekolah} · Jalur ${draft.jalurPilihan}`);

  const school = state.schoolById.get(draft.idSchool);
  const owner = draft.userId ? state.userById.get(draft.userId) : null;
  const distStatus = draft.jarakMeter <= 0
    ? ''
    : draft.jarakMeter <= 800
      ? ' · Sangat Dekat'
      : draft.jarakMeter <= 1500
        ? ' · Cukup Dekat'
        : ' · Jarak Jauh';
  const pgHint = school && school.passingGrade > 0
    ? ` (PG ${formatDecimalId(school.passingGrade, 1)})`
    : '';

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
        <span class="meta-item__val tabular">${formatDecimalId(draft.rataRataRapor, 2)}${escapeHtml(pgHint)}</span>
      </div>
      <div>
        <span class="meta-item__label">Jarak ke Sekolah</span>
        <span class="meta-item__val tabular">${escapeHtml(formatDistanceMeters(draft.jarakMeter))}${escapeHtml(distStatus)}</span>
      </div>
      <div>
        <span class="meta-item__label">Akun Pengirim</span>
        <span class="meta-item__val">${escapeHtml(owner ? `${owner.nama} (${labelForRole(owner.role)})` : (draft.userId ? draft.userId.slice(0, 12) + '…' : '—'))}</span>
      </div>
      <div>
        <span class="meta-item__label">Validator Terakhir</span>
        <span class="meta-item__val">${escapeHtml(draft.validatedBy || 'Belum divalidasi')}</span>
      </div>
    `;
  }

  const optionsWrap = document.getElementById('df-stage-options');
  if (optionsWrap) {
    optionsWrap.innerHTML = PPDB_STAGES.map((stage) => `
      <label class="stage-option">
        <input type="radio" name="df-stage" value="${stage.value}">
        <span>
          <span class="stage-option__title tabular">Tahap ${stage.value} &middot; ${escapeHtml(stage.operatorLabel)}</span>
          <span class="stage-option__desc">${escapeHtml(stage.description)}</span>
        </span>
      </label>
    `).join('');

    optionsWrap.querySelectorAll('input[name="df-stage"]').forEach((radio) => {
      radio.addEventListener('change', () => {
        updateDraftStageUi(Number.parseInt(radio.value, 10), draft);
      });
    });
  }

  updateDraftStageUi(draft.statusSeleksi, draft);
  setVal('df-catatan', draft.catatanOperator || '');

  const backdrop = document.getElementById('draft-drawer');
  if (!backdrop) return;
  backdrop.hidden = false;
  window.requestAnimationFrame(() => {
    backdrop.classList.add('is-open');
    syncBodyScrollLock();
  });
}

function closeDraftDrawer() {
  const backdrop = document.getElementById('draft-drawer');
  if (!backdrop) return;
  backdrop.classList.remove('is-open');
  syncBodyScrollLock();
  window.setTimeout(() => {
    if (!backdrop.classList.contains('is-open')) backdrop.hidden = true;
  }, 360);
}

/* =========================================================================
 * TAB 4 — PENGGUNA & PERAN (`users`) + DETAIL DRAWER
 * ========================================================================= */

function getUserActivityCounts(uid) {
  const reviewCount = state.reviews.filter((r) => r.userId === uid).length;
  const draftCount = state.drafts.filter((d) => d.userId === uid).length;
  return { reviewCount, draftCount };
}

function rolePillClass(role) {
  switch (role) {
    case 'admin': return 'pill pill--accent';
    case 'orang_tua': return 'pill pill--violet';
    case 'siswa': return 'pill pill--sky';
    default: return 'pill';
  }
}

function getFilteredUsers() {
  const q = state.filters.userSearch.toLowerCase();
  const roleFilter = state.filters.userRole;

  return state.users.filter((u) => {
    if (roleFilter && u.role !== roleFilter) return false;
    if (q) {
      const childHay = u.children.map((c) => `${c.nama} ${c.nisn}`).join(' ');
      const hay = `${u.nama} ${u.email} ${u.nisn} ${u.homeLabel} ${childHay} ${labelForRole(u.role)}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });
}

function renderUsersTable() {
  const tbody = document.getElementById('admin-users-tbody');
  if (!tbody) return;
  if (!state.loaded.users) {
    tbody.innerHTML = tableSkeletonRows(6, 5);
    return;
  }

  const filtered = getFilteredUsers();
  setText('admin-users-summary', `${formatNumberId(filtered.length)} / ${formatNumberId(state.users.length)} akun`);

  if (filtered.length === 0) {
    tbody.innerHTML = `
      <tr>
        <td colspan="6" style="text-align:center;color:var(--text-muted);padding:42px 16px;">
          ${state.users.length === 0 ? 'Belum ada dokumen pengguna di Firestore.' : 'Tidak ada pengguna yang cocok dengan filter.'}
        </td>
      </tr>
    `;
    return;
  }

  tbody.innerHTML = filtered.map((u) => {
    const counts = getUserActivityCounts(u.uid);
    const lv = computeUserLevelInfo(u, counts);
    const isSelf = state.adminProfile?.uid === u.uid;

    let profileHtml = '<span class="table-sub">—</span>';
    if (u.role === 'admin') {
      profileHtml = '<span class="pill pill--accent">Akses Penuh Operator</span>';
    } else if (u.role === 'orang_tua') {
      const cnt = u.children.length;
      profileHtml = cnt > 0
        ? `<div class="table-primary tabular">${formatNumberId(cnt)} profil anak</div>
           <div class="table-sub">${escapeHtml(u.children.slice(0, 2).map((c) => c.nama).join(', '))}${cnt > 2 ? ` +${cnt - 2}` : ''}</div>`
        : '<span class="table-sub">Belum menambah anak</span>';
    } else if (u.role === 'siswa') {
      if (u.hasStudentAcademicProfile) {
        const parts = [
          u.jenjangTujuan,
          u.nilaiRapor !== null ? `Rapor ${formatDecimalId(u.nilaiRapor, 1)}` : '',
        ].filter(Boolean);
        profileHtml = `
          <div class="table-primary tabular">${escapeHtml(parts.join(' · ') || 'Lengkap')}</div>
          <div class="table-sub mono tabular">${u.nisn ? `NISN ${escapeHtml(u.nisn)}` : 'NISN belum diisi'}</div>
        `;
      } else {
        profileHtml = '<span class="table-sub">Data akademik kosong</span>';
      }
    }

    const homeHtml = u.hasHomeLocation
      ? `<span class="pill pill--accent">Tersimpan</span>
         <div class="table-sub" style="margin-top:4px;max-width:170px;overflow:hidden;text-overflow:ellipsis;" title="${escapeHtml(u.homeLabel)}">${escapeHtml(u.homeLabel || `${u.homeLat.toFixed(3)}, ${u.homeLng.toFixed(3)}`)}</div>`
      : '<span class="table-sub">Belum diatur</span>';

    return `
      <tr class="is-clickable" data-open-user="${escapeHtml(u.uid)}">
        <td>
          <div class="table-school-cell">
            ${renderAvatarHtml({
              name: u.nama,
              photoUrl: u.photoUrl,
              level: lv.level,
              isAdmin: lv.isAdmin,
              sizeClass: 'avatar-sm',
            })}
            <div style="min-width:0;">
              <div class="table-primary">
                ${escapeHtml(u.nama)}
                ${isSelf ? '<span class="pill pill--accent" style="margin-left:5px;padding:1px 6px;font-size:10px;">Anda</span>' : ''}
              </div>
              <div class="table-sub">${escapeHtml(u.email || 'Tanpa email')}</div>
            </div>
          </div>
        </td>
        <td class="cell-nowrap">
          <div class="badge-group">
            <span class="${rolePillClass(u.role)}">${escapeHtml(labelForRole(u.role))}</span>
          </div>
          <div class="table-sub tabular" style="margin-top:4px;">
            ${lv.isAdmin ? 'Operator Terverifikasi' : `Lv. ${lv.level} · ${escapeHtml(lv.title)} (${lv.xp} XP)`}
          </div>
        </td>
        <td class="cell-nowrap">${profileHtml}</td>
        <td class="cell-nowrap">${homeHtml}</td>
        <td class="tabular cell-nowrap">
          <div class="table-primary">${formatNumberId(u.bookmarks.length)} sekolah</div>
          <div class="table-sub">${counts.draftCount} draf &middot; ${counts.reviewCount} ulasan</div>
        </td>
        <td style="text-align:right;" class="cell-nowrap no-print">
          <button type="button" class="btn btn--secondary btn--xs" data-open-user-btn="${escapeHtml(u.uid)}">
            Detail
          </button>
        </td>
      </tr>
    `;
  }).join('');

  tbody.querySelectorAll('[data-open-user]').forEach((row) => {
    row.addEventListener('click', () => {
      const uid = row.getAttribute('data-open-user');
      const user = state.userById.get(uid);
      if (user) openUserDetailDrawer(user);
    });
  });
}

function initUserDetailDrawer() {
  const backdrop = document.getElementById('user-detail-drawer');
  backdrop?.addEventListener('click', (event) => {
    if (event.target === backdrop || event.target.closest('[data-close-user-drawer]')) {
      closeUserDetailDrawer();
    }
  });
}

function openUserDetailDrawer(user) {
  const counts = getUserActivityCounts(user.uid);
  const lv = computeUserLevelInfo(user, counts);
  const userDrafts = state.drafts.filter((d) => d.userId === user.uid);
  const userReviews = state.reviews.filter((r) => r.userId === user.uid);

  setText('user-drawer-title', user.nama);
  setText('user-drawer-subtitle', `${labelForRole(user.role)} · UID ${user.uid}`);

  const body = document.getElementById('user-drawer-body');
  if (!body) return;

  // Seksi spesifik peran
  let roleSpecificHtml = '';
  if (user.role === 'orang_tua') {
    const childrenHtml = user.children.length > 0
      ? `<div style="display:flex;flex-direction:column;gap:10px;">
           ${user.children.map((c, idx) => `
             <div class="child-card">
               <div class="child-card__top">
                 <span class="child-card__name">${idx + 1}. ${escapeHtml(c.nama)}</span>
                 <span class="${jenjangPillClass(c.jenjangTujuan)}">${escapeHtml(c.jenjangTujuan)}</span>
               </div>
               <div class="child-card__meta tabular">
                 <span class="mono">NISN: <strong>${escapeHtml(c.nisn || '—')}</strong></span>
                 <span>Rapor: <strong>${formatDecimalId(c.nilaiRapor, 1)}</strong></span>
                 ${c.isAfirmasi ? '<span class="pill pill--amber">Afirmasi</span>' : ''}
                 ${c.isMutasi ? '<span class="pill pill--indigo">Mutasi</span>' : ''}
               </div>
             </div>
           `).join('')}
         </div>`
      : '<p class="field__hint">Akun Orang Tua ini belum mendaftarkan profil anak.</p>';

    roleSpecificHtml = `
      <div class="detail-block">
        <h3 class="detail-block__title">Daftar Profil Anak (${formatNumberId(user.children.length)})</h3>
        ${childrenHtml}
      </div>
    `;
  } else if (user.role === 'siswa') {
    roleSpecificHtml = `
      <div class="detail-block">
        <h3 class="detail-block__title">Data Akademik Calon Siswa</h3>
        <div class="draft-summary-grid" style="margin-bottom:0;">
          <div>
            <span class="meta-item__label">NISN</span>
            <span class="meta-item__val mono tabular">${escapeHtml(user.nisn || 'Belum diisi')}</span>
          </div>
          <div>
            <span class="meta-item__label">Jenjang Tujuan</span>
            <span class="meta-item__val"><span class="${jenjangPillClass(user.jenjangTujuan)}">${escapeHtml(user.jenjangTujuan)}</span></span>
          </div>
          <div>
            <span class="meta-item__label">Nilai Rapor</span>
            <span class="meta-item__val tabular">${user.nilaiRapor !== null ? formatDecimalId(user.nilaiRapor, 2) : 'Belum diisi'}</span>
          </div>
          <div>
            <span class="meta-item__label">Syarat Jalur Khusus</span>
            <span class="meta-item__val">
              <span class="badge-group" style="flex-wrap:wrap;">
                ${user.isAfirmasi ? '<span class="pill pill--amber">Afirmasi</span>' : ''}
                ${user.isMutasi ? '<span class="pill pill--indigo">Mutasi</span>' : ''}
                ${!user.isAfirmasi && !user.isMutasi ? '<span class="table-sub">Tidak ada</span>' : ''}
              </span>
            </span>
          </div>
        </div>
      </div>
    `;
  }

  // Titik lokasi rumah
  const homeMapsUrl = user.hasHomeLocation
    ? `https://www.google.com/maps/search/?api=1&query=${encodeURIComponent(`${user.homeLat},${user.homeLng}`)}`
    : '';
  const homeBlock = `
    <div class="detail-block">
      <h3 class="detail-block__title">Titik Lokasi Rumah</h3>
      ${
        user.hasHomeLocation
          ? `<div style="display:flex;align-items:center;justify-content:space-between;gap:12px;flex-wrap:wrap;padding:12px 14px;border-radius:12px;background:var(--bg);border:1px solid var(--border);">
               <div>
                 <div style="font-size:13.5px;font-weight:700;">${escapeHtml(user.homeLabel || 'Rumah Tersimpan')}</div>
                 <div class="table-sub mono tabular">${user.homeLat.toFixed(6)}, ${user.homeLng.toFixed(6)}</div>
               </div>
               <a href="${escapeHtml(homeMapsUrl)}" target="_blank" rel="noopener" class="btn btn--secondary btn--xs">Buka Maps &nearr;</a>
             </div>`
          : '<p class="field__hint">Pengguna belum menyimpan titik koordinat rumah.</p>'
      }
    </div>
  `;

  // Bookmarks
  const bookmarkTags = user.bookmarks.length > 0
    ? `<div class="facility-tags">
         ${user.bookmarks.map((id) => {
           const name = state.schoolById.get(id)?.namaSekolah || id;
           return `<span class="facility-tag">${escapeHtml(name)}</span>`;
         }).join('')}
       </div>`
    : '<p class="field__hint">Belum ada sekolah yang disimpan ke favorit.</p>';

  // Drafts milik pengguna
  const draftsHtml = userDrafts.length > 0
    ? `<div style="display:flex;flex-direction:column;gap:8px;">
         ${userDrafts.map((d) => {
           const st = getStageInfo(d.statusSeleksi);
           return `
             <div style="display:flex;align-items:center;justify-content:space-between;gap:10px;padding:10px 12px;border-radius:11px;background:var(--bg);border:1px solid var(--border);flex-wrap:wrap;">
               <div>
                 <div style="font-size:13px;font-weight:700;">${escapeHtml(d.namaSiswa)} &rarr; ${escapeHtml(d.namaSekolah)}</div>
                 <div class="table-sub tabular">Jalur ${escapeHtml(d.jalurPilihan)} &middot; Rapor ${formatDecimalId(d.rataRataRapor, 1)} &middot; Tahap ${st.value}/4</div>
               </div>
               <button type="button" class="btn btn--soft btn--xs" data-jump-draft="${escapeHtml(d.idRegistrasi)}">Verifikasi</button>
             </div>
           `;
         }).join('')}
       </div>`
    : '<p class="field__hint">Belum pernah membuat draf simulasi PPDB.</p>';

  body.innerHTML = `
    <div class="user-detail-hero">
      ${renderAvatarHtml({
        name: user.nama,
        photoUrl: user.photoUrl,
        level: lv.level,
        isAdmin: lv.isAdmin,
        sizeClass: 'avatar-lg',
      })}
      <div style="min-width:0;flex:1;">
        <div style="font-size:17px;font-weight:800;letter-spacing:-0.02em;">${escapeHtml(user.nama)}</div>
        <div class="table-sub" style="margin-top:2px;">${escapeHtml(user.email || 'Tanpa alamat email')}</div>
        <div class="badge-group" style="margin-top:8px;flex-wrap:wrap;">
          <span class="${rolePillClass(user.role)}">${escapeHtml(labelForRole(user.role))}</span>
          <span class="${lv.pillClass}">${lv.isAdmin ? 'Lv. 5 · Operator Terverifikasi' : `Lv. ${lv.level} · ${escapeHtml(lv.title)}`}</span>
        </div>
      </div>
    </div>

    ${
      !lv.isAdmin && user.role !== 'tamu'
        ? `<div class="bar-row" style="margin-bottom:16px;">
             <div class="bar-row__top tabular">
               <span class="bar-row__label">Progres XP Aktivitas Nyata</span>
               <span class="bar-row__val">${formatNumberId(lv.xp)} XP${lv.nextLevelXp ? ` / ${formatNumberId(lv.nextLevelXp)} XP` : ' (Maksimal)'}</span>
             </div>
             <div class="bar-track"><div class="bar-fill" style="width:${lv.progress}%"></div></div>
           </div>`
        : ''
    }

    <div class="detail-metrics tabular">
      <div class="detail-metric">
        <span class="detail-metric__label">Bookmark</span>
        <div class="detail-metric__val">${formatNumberId(user.bookmarks.length)}</div>
      </div>
      <div class="detail-metric">
        <span class="detail-metric__label">Draf PPDB</span>
        <div class="detail-metric__val">${formatNumberId(userDrafts.length)}</div>
      </div>
      <div class="detail-metric">
        <span class="detail-metric__label">Ulasan</span>
        <div class="detail-metric__val">${formatNumberId(userReviews.length)}</div>
      </div>
    </div>

    <div class="field__hint tabular" style="margin-bottom:4px;">
      Terdaftar: <strong>${escapeHtml(user.createdAt ? formatDateId(user.createdAt, { long: true }) : 'Tidak tercatat')}</strong>
    </div>

    ${roleSpecificHtml}
    ${homeBlock}

    <div class="detail-block">
      <h3 class="detail-block__title">Sekolah Favorit / Bookmark (${formatNumberId(user.bookmarks.length)})</h3>
      ${bookmarkTags}
    </div>

    <div class="detail-block">
      <h3 class="detail-block__title">Draf Simulasi PPDB (${formatNumberId(userDrafts.length)})</h3>
      ${draftsHtml}
    </div>
  `;

  body.querySelectorAll('[data-jump-draft]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const id = btn.getAttribute('data-jump-draft');
      const d = state.drafts.find((x) => x.idRegistrasi === id);
      if (d) {
        closeUserDetailDrawer();
        window.setTimeout(() => openDraftDrawer(d), 220);
      }
    });
  });

  body.scrollTop = 0;
  const backdrop = document.getElementById('user-detail-drawer');
  if (!backdrop) return;
  backdrop.hidden = false;
  window.requestAnimationFrame(() => {
    backdrop.classList.add('is-open');
    syncBodyScrollLock();
  });
}

function closeUserDetailDrawer() {
  const backdrop = document.getElementById('user-detail-drawer');
  if (!backdrop) return;
  backdrop.classList.remove('is-open');
  syncBodyScrollLock();
  window.setTimeout(() => {
    if (!backdrop.classList.contains('is-open')) backdrop.hidden = true;
  }, 360);
}

/* =========================================================================
 * SLIDE-OVER DRAWER: EDIT PROFIL ADMIN (FIRESTORE `users/{uid}` + CLOUDINARY)
 * ========================================================================= */

function initAdminProfileDrawer() {
  const backdrop = document.getElementById('admin-profile-drawer');
  const form = document.getElementById('admin-profile-form');
  const fileInput = document.getElementById('ap-photo-file');
  const urlInput = document.getElementById('ap-photo-url');
  const nameInput = document.getElementById('ap-nama');

  document.getElementById('open-admin-profile-btn')?.addEventListener('click', openAdminProfileDrawer);

  backdrop?.addEventListener('click', (event) => {
    if (event.target === backdrop || event.target.closest('[data-close-profile-drawer]')) {
      closeAdminProfileDrawer();
    }
  });

  const refreshPreview = () => {
    renderAdminProfilePreview(
      (nameInput?.value || state.adminProfile?.nama || 'Operator').trim(),
      (urlInput?.value || '').trim(),
    );
  };

  urlInput?.addEventListener('input', refreshPreview);
  nameInput?.addEventListener('input', refreshPreview);

  document.getElementById('ap-remove-photo-btn')?.addEventListener('click', () => {
    if (urlInput) urlInput.value = '';
    refreshPreview();
    showToast('Foto profil dikosongkan. Klik Simpan Profil untuk menerapkan.', 'info', 2600);
  });

  fileInput?.addEventListener('change', async (event) => {
    const file = event.target.files?.[0];
    event.target.value = '';
    if (!file) return;

    const indicator = document.getElementById('ap-uploading');
    const submitBtn = document.getElementById('ap-submit-btn');
    state.profileUploading = true;
    indicator?.classList.remove('hidden');
    if (submitBtn) submitBtn.disabled = true;

    try {
      const url = await uploadToCloudinary(file, CLOUDINARY_CONFIG.avatarsFolder);
      if (url.length > 1024) {
        throw new Error('URL foto melebihi batas 1.024 karakter.');
      }
      setVal('ap-photo-url', url);
      refreshPreview();
      showToast('Avatar berhasil diunggah ke Cloudinary! Klik Simpan Profil.', 'success');
    } catch (err) {
      showToast(err.message || 'Gagal mengunggah avatar.', 'error');
    } finally {
      state.profileUploading = false;
      indicator?.classList.add('hidden');
      if (submitBtn) submitBtn.disabled = false;
    }
  });

  form?.addEventListener('submit', async (event) => {
    event.preventDefault();
    if (!state.adminProfile || !auth.currentUser) return;
    if (state.profileUploading) {
      showToast('Tunggu unggahan foto profil selesai.', 'warning');
      return;
    }

    const nama = (nameInput?.value || '').trim();
    const rawPhoto = (urlInput?.value || '').trim();
    const photoUrl = rawPhoto ? safeUrl(rawPhoto) : '';

    if (!nama) {
      showToast('Nama tampilan operator wajib diisi.', 'warning');
      return;
    }
    if (rawPhoto && !photoUrl) {
      showToast('URL foto profil tidak valid (gunakan tautan https://).', 'warning');
      return;
    }
    if (photoUrl.length > 1024) {
      showToast('URL foto profil melebihi 1.024 karakter.', 'warning');
      return;
    }

    const submitBtn = document.getElementById('ap-submit-btn');
    if (submitBtn) {
      submitBtn.disabled = true;
      submitBtn.innerHTML = '<span class="spinner" aria-hidden="true"></span> Menyimpan…';
    }

    try {
      // Patuh 100% pada `firestore.rules` baris 79–85: `request.auth.uid == userId`, `role == 'admin'`, `photoUrl <= 1024`
      await setDoc(
        doc(db, COLLECTIONS.users, state.adminProfile.uid),
        {
          uid: state.adminProfile.uid,
          nama,
          email: state.adminProfile.email,
          role: 'admin',
          photoUrl,
        },
        { merge: true },
      );

      // Sinkronkan juga ke Firebase Auth agar 100% konsisten dengan aplikasi Android
      try {
        await updateProfile(auth.currentUser, {
          displayName: nama,
          photoURL: photoUrl || '',
        });
      } catch {
        // Firestore adalah sumber kebenaran utama; abaikan kegagalan non-kritis Auth
      }

      state.adminProfile.nama = nama;
      state.adminProfile.photoUrl = photoUrl;
      renderAdminIdentity();
      closeAdminProfileDrawer();
      showToast('Profil berhasil diperbarui.', 'success');
    } catch (err) {
      console.error('Gagal memperbarui profil admin:', err);
      showToast(`Gagal menyimpan profil: ${err.message || err.code}`, 'error');
    } finally {
      if (submitBtn) {
        submitBtn.disabled = false;
        submitBtn.textContent = 'Simpan Profil';
      }
    }
  });
}

function renderAdminProfilePreview(name, photoUrl) {
  const wrap = document.getElementById('ap-avatar-preview-wrap');
  if (!wrap) return;
  wrap.innerHTML = renderAvatarHtml({
    name,
    photoUrl,
    level: 5,
    isAdmin: true,
    sizeClass: 'avatar-xl',
    showRing: true,
  });
}

function openAdminProfileDrawer() {
  if (!state.adminProfile) return;
  setVal('ap-nama', state.adminProfile.nama);
  setVal('ap-email', state.adminProfile.email);
  setVal('ap-photo-url', state.adminProfile.photoUrl || '');
  renderAdminProfilePreview(state.adminProfile.nama, state.adminProfile.photoUrl || '');

  const backdrop = document.getElementById('admin-profile-drawer');
  if (!backdrop) return;
  backdrop.hidden = false;
  window.requestAnimationFrame(() => {
    backdrop.classList.add('is-open');
    syncBodyScrollLock();
  });
}

function closeAdminProfileDrawer() {
  const backdrop = document.getElementById('admin-profile-drawer');
  if (!backdrop) return;
  backdrop.classList.remove('is-open');
  syncBodyScrollLock();
  window.setTimeout(() => {
    if (!backdrop.classList.contains('is-open')) backdrop.hidden = true;
  }, 360);
}

/* =========================================================================
 * TAB 5 — MODERASI ULASAN (`school_reviews`)
 * ========================================================================= */

function getFilteredReviews() {
  const q = state.filters.reviewSearch.toLowerCase();
  const schoolFilter = state.filters.reviewSchool;
  const ratingFilter = state.filters.reviewRating;

  return state.reviews.filter((rev) => {
    if (schoolFilter && rev.idSchool !== schoolFilter) return false;
    if (ratingFilter && String(rev.rating) !== ratingFilter) return false;
    if (q) {
      const schoolName = state.schoolById.get(rev.idSchool)?.namaSekolah || rev.idSchool;
      const hay = `${rev.authorName} ${rev.komentar} ${rev.reviewerStatus} ${schoolName}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });
}

function renderReviewsList() {
  const container = document.getElementById('admin-reviews-list');
  if (!container) return;
  if (!state.loaded.reviews) return;

  const filtered = getFilteredReviews();
  setText('admin-reviews-summary', `${formatNumberId(filtered.length)} / ${formatNumberId(state.reviews.length)} ulasan`);
  renderReviewsPrintTable(filtered);

  if (filtered.length === 0) {
    container.innerHTML = `
      <div style="grid-column:1 / -1;text-align:center;color:var(--text-muted);padding:44px 16px;">
        ${state.reviews.length === 0 ? 'Belum ada ulasan sekolah yang masuk.' : 'Tidak ada ulasan yang cocok dengan filter.'}
      </div>
    `;
    return;
  }

  container.innerHTML = filtered.map((rev) => {
    const school = state.schoolById.get(rev.idSchool);
    const schoolName = school ? school.namaSekolah : (rev.idSchool || 'Sekolah tidak dikenal');
    const isAdminAuthor = rev.authorRole === 'admin';
    const levelBadge = isAdminAuthor
      ? '<span class="pill pill--accent">Operator Terverifikasi</span>'
      : `<span class="pill">Lv. ${rev.authorLevel} &middot; ${escapeHtml(rev.authorBadgeTitle)}</span>`;

    return `
      <article class="mod-review-row">
        <div class="mod-review-main">
          <div class="mod-review-head">
            <div class="review-author">
              ${renderAvatarHtml({
                name: rev.authorName,
                photoUrl: rev.authorPhotoUrl,
                level: rev.authorLevel,
                isAdmin: isAdminAuthor,
                sizeClass: 'avatar-sm',
              })}
              <div style="min-width:0;">
                <div class="review-author__name">${escapeHtml(rev.authorName)}</div>
                <div class="review-author__sub">${escapeHtml(rev.reviewerStatus)}</div>
              </div>
            </div>
            <div style="text-align:right;flex-shrink:0;">
              ${renderStarsHtml(rev.rating, 14)}
              <div class="review-author__sub tabular" title="${escapeHtml(formatDateTimeId(rev.updatedAt))}">
                ${escapeHtml(formatRelativeTimeId(rev.updatedAt))}${rev.isEdited ? ' (diedit)' : ''}
              </div>
            </div>
          </div>

          <div class="mod-review-meta">
            ${levelBadge}
            ${school ? `<span class="${jenjangPillClass(school.jenjang)}">${escapeHtml(school.jenjang)}</span>` : ''}
            <span class="table-primary" style="font-size:12.5px;">${escapeHtml(schoolName)}</span>
          </div>

          <p class="mod-review-comment">${escapeHtml(rev.komentar)}</p>
        </div>

        <div class="mod-review-foot">
          <span class="table-sub mono tabular">ID: ${escapeHtml(rev.idReview.slice(0, 22))}${rev.idReview.length > 22 ? '…' : ''}</span>
          <button type="button" class="btn btn--danger-soft btn--xs" data-delete-review="${escapeHtml(rev.idReview)}">
            Hapus Ulasan
          </button>
        </div>
      </article>
    `;
  }).join('');

  container.querySelectorAll('[data-delete-review]').forEach((btn) => {
    btn.addEventListener('click', () => {
      const rev = state.reviews.find((r) => r.idReview === btn.getAttribute('data-delete-review'));
      if (!rev) return;
      const schoolName = state.schoolById.get(rev.idSchool)?.namaSekolah || rev.idSchool;
      openConfirmModal({
        title: 'Hapus Ulasan Pengguna?',
        message: `Ulasan bintang ${rev.rating} dari "${rev.authorName}" pada ${schoolName} akan dihapus permanen dari Cloud Firestore.`,
        confirmLabel: 'Hapus Ulasan',
        busyText: 'Menghapus…',
        variant: 'danger',
        onConfirm: async () => {
          await deleteDoc(doc(db, COLLECTIONS.reviews, rev.idReview));
          showToast('Ulasan berhasil dihapus.', 'success');
        },
      });
    });
  });
}

/* =========================================================================
 * MODAL KONFIRMASI REUSABLE & ESCAPE KEY HANDLER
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
    okBtn.innerHTML = `<span class="spinner" aria-hidden="true"></span> ${escapeHtml(state.confirmBusyText)}`;
    try {
      await state.confirmAction();
      closeConfirmModal();
    } catch (err) {
      console.error('Confirm action error:', err);
      showToast(`Gagal memproses aksi: ${err.message || err.code}`, 'error');
    } finally {
      okBtn.disabled = false;
      okBtn.textContent = prevLabel;
    }
  });
}

function openConfirmModal({
  title,
  message,
  confirmLabel = 'Konfirmasi',
  busyText = 'Memproses…',
  variant = 'danger',
  extraHtml = '',
  onConfirm,
}) {
  setText('confirm-title', title);
  setText('confirm-message', message);

  const extraEl = document.getElementById('confirm-extra');
  if (extraEl) {
    if (extraHtml) {
      extraEl.innerHTML = extraHtml;
      extraEl.classList.remove('hidden');
    } else {
      extraEl.innerHTML = '';
      extraEl.classList.add('hidden');
    }
  }

  const okBtn = document.getElementById('confirm-ok-btn');
  if (okBtn) {
    okBtn.textContent = confirmLabel;
    okBtn.className = variant === 'primary'
      ? 'btn btn--primary btn--sm'
      : 'btn btn--danger btn--sm';
  }

  state.confirmBusyText = busyText;
  state.confirmAction = onConfirm;

  const backdrop = document.getElementById('confirm-modal');
  if (!backdrop) return;
  backdrop.hidden = false;
  window.requestAnimationFrame(() => {
    backdrop.classList.add('is-open');
    syncBodyScrollLock();
  });
}

function closeConfirmModal() {
  const backdrop = document.getElementById('confirm-modal');
  state.confirmAction = null;
  if (!backdrop) return;
  backdrop.classList.remove('is-open');
  syncBodyScrollLock();
  window.setTimeout(() => {
    if (!backdrop.classList.contains('is-open')) backdrop.hidden = true;
  }, 240);
}

function initGlobalKeys() {
  document.addEventListener('keydown', (event) => {
    if (event.key !== 'Escape') return;
    if (!document.getElementById('confirm-modal')?.hidden) {
      closeConfirmModal();
    } else if (!document.getElementById('admin-profile-drawer')?.hidden) {
      closeAdminProfileDrawer();
    } else if (!document.getElementById('user-detail-drawer')?.hidden) {
      closeUserDetailDrawer();
    } else if (!document.getElementById('draft-drawer')?.hidden) {
      closeDraftDrawer();
    } else if (!document.getElementById('school-form-drawer')?.hidden) {
      closeSchoolFormDrawer();
    }
  });
}
