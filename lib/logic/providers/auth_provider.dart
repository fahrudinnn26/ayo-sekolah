import 'dart:async';

import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:flutter/foundation.dart';

/// Alasan aktifnya sesi autentikasi saat pengguna memasuki beranda utama.
///
/// Digunakan untuk membedakan pengalaman awal secara adaptif:
/// - [appLaunch]: aplikasi baru dibuka dengan sesi tersimpan / mode Tamu.
/// - [freshRegister]: pengguna baru saja selesai mendaftar akun baru.
/// - [returningLogin]: akun yang sudah terdaftar masuk ulang lewat form Masuk.
enum AuthEntryReason {
  appLaunch,
  freshRegister,
  returningLogin,
}

/// State provider (`ChangeNotifier`) untuk memantau status autentikasi
/// multi-role, mengelola login/register/tamu/logout, serta sinkronisasi
/// daftar bookmark sekolah milik pengguna aktif.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    AuthService? authService,
    AuthEntryReason initialEntryReason = AuthEntryReason.appLaunch,
  })  : _authService = authService ?? AuthService(),
        _entryReason = initialEntryReason {
    if (_authService.isUsingLocalFallback) {
      _currentUser = _authService.currentLocalUser;
      _syncActiveChildSelection();
      _isInitializing = false;
    }
    _listenAuthStateChanges();
  }

  final AuthService _authService;

  StreamSubscription<AppUserModel?>? _authSubscription;
  AppUserModel? _currentUser;
  String? _activeChildId;
  AuthEntryReason _entryReason;
  int _sessionEntryNonce = 0;
  bool _isInitializing = true;
  bool _isLoading = false;
  bool _isAuthActionInProgress = false;
  bool _isDisposed = false;
  String? _errorMessage;

  /// Profil pengguna yang sedang aktif, atau `null` jika belum masuk.
  AppUserModel? get currentUser => _currentUser;

  /// Alasan aktifnya sesi masuk saat ini ([AuthEntryReason]).
  AuthEntryReason get entryReason => _entryReason;

  /// Penanda kenaikan setiap kali sesi masuk baru terbentuk (login/register/tamu).
  int get sessionEntryNonce => _sessionEntryNonce;

  /// `true` bila sesi aktif berasal dari pendaftaran akun baru (`register`).
  bool get isNewlyRegisteredSession =>
      _entryReason == AuthEntryReason.freshRegister;

  /// `true` bila sesi aktif berasal dari login ulang akun yang sudah ada (`login`).
  bool get justSignedInExistingAccount =>
      _entryReason == AuthEntryReason.returningLogin;

  /// Bernilai `true` selama pengecekan sesi autentikasi awal berlangsung.
  bool get isInitializing => _isInitializing;

  /// Bernilai `true` apabila pengguna sudah masuk (termasuk sebagai Tamu).
  bool get isAuthenticated => _currentUser != null;

  /// Bernilai `true` apabila pengguna aktif masuk sebagai Tamu.
  bool get isGuest => _currentUser?.isGuest ?? false;

  /// Bernilai `true` apabila pengguna aktif memiliki peran Admin / Operator.
  bool get isAdmin => _currentUser?.isAdmin ?? false;

  /// ID anak yang sedang aktif dipilih pada akun **Orang Tua / Wali**.
  /// Otomatis mengarah ke anak pertama bila `children` tidak kosong.
  String? get activeChildId => activeChild?.id;

  /// Profil anak yang sedang aktif dipilih pada akun **Orang Tua / Wali**,
  /// atau `null` bila bukan akun `orang_tua` / belum memiliki daftar anak.
  ChildProfileModel? get activeChild {
    final AppUserModel? user = _currentUser;
    if (user == null || !user.isOrangTua || user.children.isEmpty) {
      return null;
    }
    if (_activeChildId != null) {
      for (final ChildProfileModel child in user.children) {
        if (child.id == _activeChildId) return child;
      }
    }
    return user.children.first;
  }

  /// Memilih anak aktif berdasarkan [childId] (khusus akun `orang_tua`).
  void selectActiveChild(String childId) {
    final AppUserModel? user = _currentUser;
    final String trimmed = childId.trim();
    if (user == null || !user.isOrangTua || trimmed.isEmpty) return;
    final bool exists = user.children.any(
      (ChildProfileModel child) => child.id == trimmed,
    );
    if (!exists || _activeChildId == trimmed) return;
    _activeChildId = trimmed;
    _notifySafely();
  }

  void _syncActiveChildSelection({String? preferredChildId}) {
    final AppUserModel? user = _currentUser;
    if (user == null || !user.isOrangTua || user.children.isEmpty) {
      _activeChildId = null;
      return;
    }
    if (preferredChildId != null &&
        user.children.any((ChildProfileModel c) => c.id == preferredChildId)) {
      _activeChildId = preferredChildId;
      return;
    }
    if (_activeChildId != null &&
        user.children.any((ChildProfileModel c) => c.id == _activeChildId)) {
      return;
    }
    _activeChildId = user.children.first.id;
  }

  /// Bernilai `true` saat proses login, daftar, tamu, atau logout berlangsung.
  bool get isLoading => _isLoading;

  /// Pesan galat autentikasi terakhir dalam Bahasa Indonesia.
  String? get errorMessage => _errorMessage;

  /// Bernilai `true` jika berjalan pada mode fallback lokal in-memory.
  bool get isUsingLocalFallback => _authService.isUsingLocalFallback;

  /// Memeriksa apakah sekolah dengan [schoolId] ada di daftar bookmark user.
  bool isBookmarked(String schoolId) {
    final AppUserModel? user = _currentUser;
    if (user == null || user.isGuest) return false;
    return user.bookmarks.contains(schoolId);
  }

  void _listenAuthStateChanges() {
    try {
      _authSubscription = _authService.authStateChanges.listen(
        (AppUserModel? user) {
          if (_isDisposed) return;
          if (_isAuthActionInProgress) return;
          final String? previousUid = _currentUser?.uid;
          final bool changed = _currentUser != user || _isInitializing;
          _currentUser = user;
          if (user == null) {
            _entryReason = AuthEntryReason.appLaunch;
          } else if (previousUid != user.uid) {
            _entryReason = AuthEntryReason.appLaunch;
            _sessionEntryNonce += 1;
          }
          _syncActiveChildSelection();
          _isInitializing = false;
          if (changed) {
            _notifySafely();
          }
        },
        onError: (Object error) {
          if (_isDisposed) return;
          _isInitializing = false;
          _errorMessage = _extractErrorMessage(error);
          _notifySafely();
        },
      );
    } catch (error) {
      _isInitializing = false;
      _errorMessage = _extractErrorMessage(error);
    }

    if (!_authService.isUsingLocalFallback) {
      unawaited(_bootstrapInitialUser());
    }
  }

  Future<void> _bootstrapInitialUser() async {
    try {
      final AppUserModel? user = await _authService.getCurrentUser();
      if (_isDisposed || _isAuthActionInProgress) return;
      _currentUser = user;
      _syncActiveChildSelection();
    } catch (error) {
      if (_isDisposed) return;
      debugPrint('Inisialisasi sesi awal gagal: $error');
    } finally {
      if (!_isDisposed && _isInitializing) {
        _isInitializing = false;
        _notifySafely();
      }
    }
  }

  /// Masuk dengan [email] dan [password]. Mengembalikan `true` jika berhasil.
  Future<bool> login(String email, String password) async {
    if (_isLoading) return false;
    _startAuthAction();

    try {
      final AppUserModel user =
          await _authService.signInWithEmail(email, password);
      _currentUser = user;
      _entryReason = AuthEntryReason.returningLogin;
      _sessionEntryNonce += 1;
      _activeChildId = null;
      _syncActiveChildSelection();
      _isInitializing = false;
      return true;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Mendaftarkan akun baru dengan peran [role] (`orang_tua`, `siswa`, `admin`).
  /// Mengembalikan `true` jika berhasil.
  Future<bool> register({
    required String nama,
    required String email,
    required String password,
    required String role,
    String? accessCode,
  }) async {
    if (_isLoading) return false;
    _startAuthAction();

    try {
      final AppUserModel user = await _authService.registerWithEmail(
        nama: nama,
        email: email,
        password: password,
        role: role,
        accessCode: accessCode,
      );
      _currentUser = user;
      _entryReason = AuthEntryReason.freshRegister;
      _sessionEntryNonce += 1;
      _activeChildId = null;
      _syncActiveChildSelection();
      _isInitializing = false;
      return true;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Masuk sebagai Tamu (tanpa daftar akun). Mengembalikan `true` jika berhasil.
  Future<bool> loginAsGuest() async {
    if (_isLoading) return false;
    _startAuthAction();

    try {
      final AppUserModel guest = await _authService.signInAsGuest();
      _currentUser = guest;
      _entryReason = AuthEntryReason.appLaunch;
      _sessionEntryNonce += 1;
      _activeChildId = null;
      _isInitializing = false;
      return true;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Keluar dari akun aktif dan kembali ke status belum login (`currentUser = null`).
  Future<bool> logout() async {
    if (_isLoading) return false;
    _startAuthAction();

    try {
      await _authService.signOut();
      _currentUser = null;
      _entryReason = AuthEntryReason.appLaunch;
      _activeChildId = null;
      _isInitializing = false;
      return true;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Menambah atau menghapus [schoolId] pada daftar bookmark pengguna aktif.
  ///
  /// Mengembalikan `true` jika berhasil disimpan, atau `false` jika pengguna
  /// belum login / berstatus Tamu / terjadi galat saat menyinkronkan ke Cloud.
  Future<bool> toggleBookmark(String schoolId) async {
    final String trimmedId = schoolId.trim();
    final AppUserModel? user = _currentUser;
    if (trimmedId.isEmpty || user == null || user.isGuest) {
      return false;
    }

    final List<String> previousBookmarks = List<String>.from(user.bookmarks);
    final List<String> updatedBookmarks = List<String>.from(user.bookmarks);
    if (updatedBookmarks.contains(trimmedId)) {
      updatedBookmarks.remove(trimmedId);
    } else {
      updatedBookmarks.add(trimmedId);
    }

    _errorMessage = null;
    _currentUser = user.copyWith(bookmarks: updatedBookmarks);
    _notifySafely();

    try {
      final List<String> saved = await _authService.updateBookmarks(
        user.uid,
        updatedBookmarks,
      );
      if (!_isDisposed && _currentUser?.uid == user.uid) {
        _currentUser = _currentUser!.copyWith(bookmarks: saved);
        _notifySafely();
      }
      return true;
    } catch (error) {
      if (!_isDisposed && _currentUser?.uid == user.uid) {
        _currentUser = _currentUser!.copyWith(bookmarks: previousBookmarks);
        _errorMessage = _extractErrorMessage(error);
        _notifySafely();
      }
      return false;
    }
  }

  /// Memperbarui nama tampilan profil pengguna aktif di Firebase Auth,
  /// koleksi Firestore `users/{uid}`, serta state lokal [currentUser].
  /// Mengembalikan `true` jika berhasil.
  Future<bool> updateDisplayName(String newName) async {
    final AppUserModel? user = _currentUser;
    if (user == null || user.isGuest) {
      _errorMessage = 'Ubah nama profil hanya tersedia untuk akun terdaftar.';
      _notifySafely();
      return false;
    }
    if (_isLoading) return false;
    _startAuthAction();

    try {
      final String updatedName = await _authService.updateDisplayName(newName);
      if (!_isDisposed && _currentUser?.uid == user.uid) {
        _currentUser = _currentUser!.copyWith(nama: updatedName);
      }
      return true;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Memperbarui URL foto profil pengguna aktif di Firebase Auth (`photoURL`),
  /// dokumen Firestore `users/{uid}` (`photoUrl`), serta state [currentUser].
  /// Berikan string kosong (`''`) untuk menghapus foto profil.
  /// Mengembalikan `true` jika berhasil.
  Future<bool> updateProfilePhoto(String photoUrl) async {
    final AppUserModel? user = _currentUser;
    if (user == null || user.isGuest) {
      _errorMessage = 'Ganti foto profil hanya tersedia untuk akun terdaftar.';
      _notifySafely();
      return false;
    }
    if (_isLoading) return false;
    _startAuthAction();

    try {
      final String updatedUrl =
          await _authService.updateProfilePhoto(photoUrl);
      if (!_isDisposed && _currentUser?.uid == user.uid) {
        _currentUser = _currentUser!.copyWith(photoUrl: updatedUrl);
      }
      return true;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Memperbarui data akademik pribadi **Calon Siswa** pada Firestore
  /// `users/{uid}` (`SetOptions(merge: true)`) serta memperbarui [currentUser]
  /// seketika (dengan rollback aman jika gagal).
  Future<bool> updateStudentAcademicProfile({
    required String nisn,
    required String jenjangTujuan,
    required double nilaiRapor,
    required bool isAfirmasi,
    required bool isMutasi,
  }) async {
    final AppUserModel? user = _currentUser;
    if (user == null || user.isGuest) {
      _errorMessage = 'Data akademik hanya tersedia untuk akun terdaftar.';
      _notifySafely();
      return false;
    }
    if (_isLoading) return false;

    final AppUserModel previousUser = user;
    final String normalizedJenjang =
        ChildProfileModel.normalizeJenjang(jenjangTujuan);
    final double clampedRapor =
        nilaiRapor.isFinite ? nilaiRapor.clamp(0.0, 100.0) : 85.0;

    _isAuthActionInProgress = true;
    _isLoading = true;
    _errorMessage = null;
    _currentUser = user.copyWith(
      nisn: nisn.trim(),
      jenjangTujuan: normalizedJenjang,
      nilaiRapor: clampedRapor,
      isAfirmasi: isAfirmasi,
      isMutasi: isMutasi,
    );
    _notifySafely();

    try {
      await _authService.updateStudentAcademicProfile(
        nisn: nisn,
        jenjangTujuan: normalizedJenjang,
        nilaiRapor: nilaiRapor,
        isAfirmasi: isAfirmasi,
        isMutasi: isMutasi,
      );
      return true;
    } catch (error) {
      if (!_isDisposed && _currentUser?.uid == previousUser.uid) {
        _currentUser = previousUser;
      }
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Memperbarui titik lokasi rumah (`homeLat`, `homeLng`, `homeLabel`) pada
  /// Firestore `users/{uid}` (`SetOptions(merge: true)`) serta memperbarui
  /// state lokal [currentUser] seketika.
  Future<bool> updateHomeLocation({
    required double lat,
    required double lng,
    required String label,
  }) async {
    final AppUserModel? user = _currentUser;
    if (user == null || user.isGuest) {
      _errorMessage = 'Titik lokasi rumah hanya tersedia untuk akun terdaftar.';
      _notifySafely();
      return false;
    }
    if (_isLoading) return false;

    final AppUserModel previousUser = user;
    _isAuthActionInProgress = true;
    _isLoading = true;
    _errorMessage = null;
    if (lat.isFinite && lng.isFinite) {
      _currentUser = user.copyWith(
        homeLat: lat,
        homeLng: lng,
        homeLabel: label.trim(),
      );
    }
    _notifySafely();

    try {
      final String savedLabel = await _authService.updateHomeLocation(
        lat: lat,
        lng: lng,
        label: label,
      );
      if (!_isDisposed && _currentUser?.uid == previousUser.uid) {
        _currentUser = _currentUser!.copyWith(
          homeLat: lat,
          homeLng: lng,
          homeLabel: savedLabel,
        );
      }
      return true;
    } catch (error) {
      if (!_isDisposed && _currentUser?.uid == previousUser.uid) {
        _currentUser = previousUser;
      }
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Menambah atau mengubah profil anak [child] khusus akun **Orang Tua / Wali**
  /// (`role == 'orang_tua'`), menyimpannya ke Firestore `users/{uid}`, dan
  /// memperbarui state lokal [currentUser] serta [activeChild] seketika.
  Future<bool> saveChildProfile(ChildProfileModel child) async {
    final AppUserModel? user = _currentUser;
    if (user == null || !user.isOrangTua) {
      _errorMessage =
          'Manajemen daftar anak khusus untuk akun Orang Tua / Wali.';
      _notifySafely();
      return false;
    }
    if (_isLoading) return false;

    final AppUserModel previousUser = user;
    final String? previousActiveChildId = _activeChildId;
    final String resolvedId = child.id.trim().isNotEmpty
        ? child.id.trim()
        : 'child_${DateTime.now().microsecondsSinceEpoch}';
    final ChildProfileModel preparedChild = child.copyWith(id: resolvedId);

    final List<ChildProfileModel> optimisticList =
        List<ChildProfileModel>.from(user.children);
    final int existingIdx = optimisticList.indexWhere(
      (ChildProfileModel item) => item.id == preparedChild.id,
    );
    if (existingIdx >= 0) {
      optimisticList[existingIdx] = preparedChild;
    } else {
      optimisticList.add(preparedChild);
    }

    _isAuthActionInProgress = true;
    _isLoading = true;
    _errorMessage = null;
    _currentUser = user.copyWith(children: optimisticList);
    _syncActiveChildSelection(preferredChildId: preparedChild.id);
    _notifySafely();

    try {
      final List<ChildProfileModel> savedChildren =
          await _authService.saveChildProfile(
        preparedChild,
        existingChildren: previousUser.children,
      );
      if (!_isDisposed && _currentUser?.uid == previousUser.uid) {
        _currentUser = _currentUser!.copyWith(children: savedChildren);
        _syncActiveChildSelection(preferredChildId: preparedChild.id);
      }
      return true;
    } catch (error) {
      if (!_isDisposed && _currentUser?.uid == previousUser.uid) {
        _currentUser = previousUser;
        _activeChildId = previousActiveChildId;
        _syncActiveChildSelection();
      }
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Menghapus profil anak dengan [childId] khusus akun **Orang Tua / Wali**
  /// (`role == 'orang_tua'`) di Firestore `users/{uid}` dan state lokal.
  Future<bool> deleteChildProfile(String childId) async {
    final AppUserModel? user = _currentUser;
    if (user == null || !user.isOrangTua) {
      _errorMessage =
          'Manajemen daftar anak khusus untuk akun Orang Tua / Wali.';
      _notifySafely();
      return false;
    }
    if (_isLoading) return false;

    final String trimmedId = childId.trim();
    final AppUserModel previousUser = user;
    final String? previousActiveChildId = _activeChildId;
    final List<ChildProfileModel> optimisticList =
        List<ChildProfileModel>.from(user.children)
          ..removeWhere((ChildProfileModel item) => item.id == trimmedId);

    _isAuthActionInProgress = true;
    _isLoading = true;
    _errorMessage = null;
    _currentUser = user.copyWith(children: optimisticList);
    _syncActiveChildSelection();
    _notifySafely();

    try {
      final List<ChildProfileModel> savedChildren =
          await _authService.deleteChildProfile(
        trimmedId,
        existingChildren: previousUser.children,
      );
      if (!_isDisposed && _currentUser?.uid == previousUser.uid) {
        _currentUser = _currentUser!.copyWith(children: savedChildren);
        _syncActiveChildSelection();
      }
      return true;
    } catch (error) {
      if (!_isDisposed && _currentUser?.uid == previousUser.uid) {
        _currentUser = previousUser;
        _activeChildId = previousActiveChildId;
        _syncActiveChildSelection();
      }
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Mengirim email tautan reset kata sandi ke [email].
  /// Mengembalikan `true` jika berhasil dikirim.
  Future<bool> sendPasswordResetEmail(String email) async {
    if (_isLoading) return false;
    _startAuthAction();

    try {
      await _authService.sendPasswordResetEmail(email);
      return true;
    } catch (error) {
      _errorMessage = _extractErrorMessage(error);
      return false;
    } finally {
      _finishAuthAction();
    }
  }

  /// Menghapus pesan galat terakhir pada state provider.
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _notifySafely();
  }

  void _startAuthAction() {
    _isAuthActionInProgress = true;
    _isLoading = true;
    _errorMessage = null;
    _notifySafely();
  }

  void _finishAuthAction() {
    _isAuthActionInProgress = false;
    _isLoading = false;
    _notifySafely();
  }

  String _extractErrorMessage(Object error) {
    if (error is AuthServiceException) return error.message;
    return 'Terjadi kesalahan autentikasi: $error';
  }

  void _notifySafely() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    final StreamSubscription<AppUserModel?>? sub = _authSubscription;
    _authSubscription = null;
    if (sub != null) {
      unawaited(sub.cancel().catchError((Object _) {}));
    }
    super.dispose();
  }
}
