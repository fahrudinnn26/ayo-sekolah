import 'dart:async';

import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

/// State provider (`ChangeNotifier`) untuk memantau status koneksi internet
/// secara real-time di seluruh aplikasi Ayo Sekolah.
///
/// Mengekspos [isOnline] yang otomatis diperbarui setiap kali antarmuka
/// jaringan berubah maupun saat pengguna menekan tombol **"Cek Ulang"**.
class ConnectivityProvider extends ChangeNotifier {
  ConnectivityProvider({
    ConnectivityService? connectivityService,
    bool initialOnline = true,
  })  : _connectivityService = connectivityService ?? ConnectivityService(),
        _isOnline = initialOnline;

  final ConnectivityService _connectivityService;

  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isOnline;
  bool _isChecking = false;
  bool _isInitialized = false;
  bool _isDisposed = false;
  int _checkSequence = 0;

  /// Bernilai `true` apabila perangkat memiliki koneksi internet aktif.
  bool get isOnline => _isOnline;

  /// Bernilai `true` apabila perangkat sedang tidak terhubung ke internet.
  bool get isOffline => !_isOnline;

  /// Bernilai `true` saat verifikasi ulang koneksi internet sedang berjalan.
  bool get isChecking => _isChecking;

  /// Memulai pemantauan perubahan konektivitas real-time dan menjalankan
  /// pengecekan status awal secara aman (idempoten).
  Future<void> initialize() async {
    if (_isDisposed || _isInitialized) return;
    _isInitialized = true;

    try {
      _subscription = _connectivityService.onConnectivityChanged.listen(
        (List<ConnectivityResult> results) {
          if (_isDisposed) return;
          if (!ConnectivityService.hasActiveNetworkInterface(results)) {
            _checkSequence++;
            _updateState(isOnline: false, isChecking: false);
            return;
          }
          unawaited(checkConnection());
        },
        onError: (Object error, StackTrace stackTrace) {
          // Abaikan error platform channel (mis. MissingPluginException pada
          // lingkungan pengujian) agar aplikasi tidak crash.
        },
      );
    } catch (_) {
      // Tetap aman apabila stream platform tidak tersedia.
    }

    await checkConnection();
  }

  /// Memeriksa ulang status koneksi internet riil melalui [ConnectivityService].
  ///
  /// Menggunakan nomor urut internal agar hasil pengecekan lama yang lambat
  /// (mis. timeout DNS) tidak menimpa status perubahan jaringan yang lebih baru.
  Future<bool> checkConnection() async {
    if (_isDisposed) return _isOnline;

    final int requestToken = ++_checkSequence;
    if (!_isChecking) {
      _isChecking = true;
      _notifySafely();
    }

    bool connected;
    try {
      connected = await _connectivityService.hasInternetConnection();
    } catch (_) {
      connected = false;
    }

    if (_isDisposed || requestToken != _checkSequence) {
      return _isOnline;
    }

    _updateState(isOnline: connected, isChecking: false);
    return _isOnline;
  }

  void _updateState({
    required bool isOnline,
    required bool isChecking,
  }) {
    final bool changed = _isOnline != isOnline || _isChecking != isChecking;
    _isOnline = isOnline;
    _isChecking = isChecking;
    if (changed) {
      _notifySafely();
    }
  }

  void _notifySafely() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    final StreamSubscription<List<ConnectivityResult>>? sub = _subscription;
    _subscription = null;
    if (sub != null) {
      unawaited(sub.cancel().catchError((Object _) {}));
    }
    super.dispose();
  }
}
