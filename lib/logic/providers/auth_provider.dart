import 'dart:async';

import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:flutter/foundation.dart';

/// State provider (`ChangeNotifier`) untuk memantau status autentikasi
/// multi-role, mengelola login/register/tamu/logout, serta sinkronisasi
/// daftar bookmark sekolah milik pengguna aktif.
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    AuthService? authService,
  }) : _authService = authService ?? AuthService() {
    if (_authService.isUsingLocalFallback) {
      _currentUser = _authService.currentLocalUser;
      _isInitializing = false;
    }
    _listenAuthStateChanges();
  }

  final AuthService _authService;

  StreamSubscription<AppUserModel?>? _authSubscription;
  AppUserModel? _currentUser;
  bool _isInitializing = true;
  bool _isLoading = false;
  bool _isAuthActionInProgress = false;
  bool _isDisposed = false;
  String? _errorMessage;

  /// Profil pengguna yang sedang aktif, atau `null` jika belum masuk.
  AppUserModel? get currentUser => _currentUser;

  /// Bernilai `true` selama pengecekan sesi autentikasi awal berlangsung.
  bool get isInitializing => _isInitializing;

  /// Bernilai `true` apabila pengguna sudah masuk (termasuk sebagai Tamu).
  bool get isAuthenticated => _currentUser != null;

  /// Bernilai `true` apabila pengguna aktif masuk sebagai Tamu.
  bool get isGuest => _currentUser?.isGuest ?? false;

  /// Bernilai `true` apabila pengguna aktif memiliki peran Admin / Operator.
  bool get isAdmin => _currentUser?.isAdmin ?? false;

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
          final bool changed = _currentUser != user || _isInitializing;
          _currentUser = user;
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
