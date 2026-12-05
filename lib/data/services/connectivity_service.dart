import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Fungsi lookup DNS yang dapat diinjeksi untuk kebutuhan pengujian.
typedef HostLookupCallback = Future<List<InternetAddress>> Function(String host);

/// Layanan deteksi status konektivitas jaringan & ketersediaan internet riil.
///
/// Menggabungkan `connectivity_plus` untuk mendengarkan perubahan antarmuka
/// jaringan secara real-time (Wi-Fi, seluler, ethernet, dsb.) dengan verifikasi
/// lookup DNS ringan (`InternetAddress.lookup('google.com')`) agar dapat
/// membedakan perangkat yang terhubung ke Wi-Fi/hotspot tanpa akses internet.
class ConnectivityService {
  ConnectivityService({
    Connectivity? connectivity,
    HostLookupCallback? hostLookup,
    this.lookupHost = 'google.com',
    this.lookupTimeout = const Duration(seconds: 3),
  })  : _connectivity = connectivity ?? Connectivity(),
        _hostLookup = hostLookup ?? InternetAddress.lookup;

  final Connectivity _connectivity;
  final HostLookupCallback _hostLookup;

  /// Host ringan yang digunakan untuk memverifikasi konektivitas internet riil.
  final String lookupHost;

  /// Batas waktu tunggu lookup DNS agar pengecekan tetap responsif.
  final Duration lookupTimeout;

  /// Stream mentah perubahan status antarmuka jaringan dari `connectivity_plus`.
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _connectivity.onConnectivityChanged;

  /// Stream status akses internet terverifikasi (`true` jika online, `false`
  /// jika offline atau Wi-Fi tanpa internet) yang hanya memancarkan perubahan.
  Stream<bool> get onStatusChanged {
    return _connectivity.onConnectivityChanged
        .asyncMap(
          (List<ConnectivityResult> results) =>
              _verifyInternetFromResults(results),
        )
        .distinct();
  }

  /// Mengambil daftar antarmuka jaringan aktif dari `connectivity_plus`.
  ///
  /// Mengembalikan `null` apabila plugin platform tidak tersedia (misalnya pada
  /// lingkungan pengujian widget tanpa mock MethodChannel).
  Future<List<ConnectivityResult>?> checkConnectivity() async {
    try {
      return await _connectivity.checkConnectivity();
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return const <ConnectivityResult>[ConnectivityResult.none];
    } catch (_) {
      return const <ConnectivityResult>[ConnectivityResult.none];
    }
  }

  /// Memeriksa apakah perangkat benar-benar memiliki akses internet aktif.
  ///
  /// 1. Mengecek status jaringan melalui `connectivity_plus`. Jika tidak ada
  ///    antarmuka aktif (`ConnectivityResult.none`), langsung mengembalikan
  ///    `false`.
  /// 2. Jika ada antarmuka aktif (Wi-Fi/seluler/ethernet), melakukan verifikasi
  ///    ringan via [InternetAddress.lookup] dengan batas waktu [lookupTimeout]
  ///    untuk mendeteksi kondisi Wi-Fi tanpa akses internet.
  Future<bool> hasInternetConnection() async {
    final List<ConnectivityResult>? results = await checkConnectivity();
    if (results == null) {
      // Plugin tidak terdaftar (mis. lingkungan flutter test tanpa channel).
      return true;
    }
    return _verifyInternetFromResults(results);
  }

  /// Helper untuk memeriksa apakah daftar [ConnectivityResult] memiliki minimal
  /// satu antarmuka jaringan aktif selain [ConnectivityResult.none].
  static bool hasActiveNetworkInterface(List<ConnectivityResult> results) {
    return results.isNotEmpty &&
        results.any(
          (ConnectivityResult result) => result != ConnectivityResult.none,
        );
  }

  Future<bool> _verifyInternetFromResults(
    List<ConnectivityResult> results,
  ) async {
    if (!hasActiveNetworkInterface(results)) {
      return false;
    }

    // `dart:io` InternetAddress.lookup tidak tersedia di platform Web.
    if (kIsWeb) {
      return true;
    }

    try {
      final List<InternetAddress> addresses =
          await _hostLookup(lookupHost).timeout(lookupTimeout);
      return addresses.isNotEmpty && addresses.first.rawAddress.isNotEmpty;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    } catch (_) {
      return false;
    }
  }
}
