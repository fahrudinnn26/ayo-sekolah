import 'dart:async';
import 'dart:io';

import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Exception khusus layanan autentikasi dengan pesan berbahasa Indonesia
/// yang siap ditampilkan langsung ke antarmuka pengguna.
class AuthServiceException implements Exception {
  const AuthServiceException(this.message, {this.code});

  final String message;
  final String? code;

  @override
  String toString() => message;
}

/// Layanan autentikasi multi-role berbasis `firebase_auth` & `cloud_firestore`
/// (koleksi `users`), dilengkapi mode fallback lokal in-memory yang aman saat
/// `Firebase.apps.isEmpty` (misalnya pada pengujian widget/unit lokal).
class AuthService {
  AuthService({
    FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
    this.forceLocalFallback = false,
    AppUserModel? initialLocalUser,
  })  : _injectedAuth = firebaseAuth,
        _injectedFirestore = firestore,
        _localCurrentUser = initialLocalUser {
    if (initialLocalUser != null && !initialLocalUser.isGuest) {
      _localProfilesByUid[initialLocalUser.uid] = initialLocalUser;
      if (initialLocalUser.email.isNotEmpty) {
        _localUidByEmail[initialLocalUser.email.toLowerCase()] =
            initialLocalUser.uid;
      }
    }
  }

  /// Konstanta kode akses pendaftaran akun Admin / Operator Sekolah.
  static const String operatorAccessCode = 'OPERATOR2026';

  /// Nama koleksi Cloud Firestore untuk menyimpan profil & bookmark pengguna.
  static const String usersCollection = 'users';

  final FirebaseAuth? _injectedAuth;
  final FirebaseFirestore? _injectedFirestore;

  /// Jika `true`, seluruh operasi autentikasi & profil memakai penyimpanan
  /// lokal in-memory meskipun Firebase sudah diinisialisasi.
  final bool forceLocalFallback;

  // Penyimpanan & stream in-memory untuk mode fallback lokal.
  final Map<String, AppUserModel> _localProfilesByUid =
      <String, AppUserModel>{};
  final Map<String, String> _localUidByEmail = <String, String>{};
  final Map<String, String> _localPasswordByUid = <String, String>{};
  final StreamController<AppUserModel?> _localAuthController =
      StreamController<AppUserModel?>.broadcast();
  AppUserModel? _localCurrentUser;
  int _localUserCounter = 0;

  /// Catatan email reset kata sandi pada mode fallback lokal (untuk pengujian).
  @visibleForTesting
  final List<String> localSentPasswordResetEmails = <String>[];

  // Cache sementara untuk mencegah race condition antara authStateChanges
  // dan penulisan dokumen Firestore saat registrasi akun baru.
  final Map<String, AppUserModel> _pendingProfilesByUid =
      <String, AppUserModel>{};

  /// Bernilai `true` apabila layanan berjalan pada mode fallback lokal.
  bool get isUsingLocalFallback {
    if (forceLocalFallback) return true;
    if (_injectedAuth != null) return false;
    try {
      return Firebase.apps.isEmpty;
    } catch (_) {
      return true;
    }
  }

  /// Mengembalikan pengguna lokal aktif saat ini (hanya untuk fallback lokal).
  AppUserModel? get currentLocalUser =>
      isUsingLocalFallback ? _localCurrentUser : null;

  FirebaseAuth? get _auth {
    if (isUsingLocalFallback) return null;
    return _injectedAuth ?? FirebaseAuth.instance;
  }

  FirebaseFirestore? get _db {
    if (isUsingLocalFallback) return null;
    return _injectedFirestore ?? FirebaseFirestore.instance;
  }

  /// Stream perubahan status autentikasi yang sudah dipetakan menjadi
  /// [AppUserModel] (atau `null` ketika belum masuk / keluar akun).
  Stream<AppUserModel?> get authStateChanges {
    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      return _localAuthController.stream;
    }

    return auth.authStateChanges().asyncMap((User? firebaseUser) async {
      if (firebaseUser == null) return null;
      return _resolveProfileForFirebaseUser(firebaseUser);
    });
  }

  /// Membaca sesi pengguna yang sedang aktif saat aplikasi dibuka.
  Future<AppUserModel?> getCurrentUser() async {
    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      return _localCurrentUser;
    }

    final User? firebaseUser = auth.currentUser;
    if (firebaseUser == null) return null;
    return _resolveProfileForFirebaseUser(firebaseUser);
  }

  /// Masuk dengan [email] dan [password] lalu mengambil dokumen `users/{uid}`
  /// dari Firestore. Jika dokumen profil belum ada, fallback profil dasar akan
  /// dibuat dan disimpan otomatis.
  Future<AppUserModel> signInWithEmail(String email, String password) async {
    final String normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty || !normalizedEmail.contains('@')) {
      throw const AuthServiceException(
        'Format alamat email tidak valid.',
        code: 'invalid-email',
      );
    }
    if (password.isEmpty) {
      throw const AuthServiceException(
        'Password wajib diisi.',
        code: 'missing-password',
      );
    }

    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      return _signInLocal(normalizedEmail, password);
    }

    try {
      final UserCredential credential = await auth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final User? firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw const AuthServiceException(
          'Gagal membaca sesi akun setelah login. Silakan coba lagi.',
        );
      }

      AppUserModel? profile = await fetchUserProfile(firebaseUser.uid);
      if (profile == null) {
        profile = _buildFallbackProfile(firebaseUser, email: normalizedEmail);
        await _saveUserProfileSafely(profile);
      }
      return profile;
    } on AuthServiceException {
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(
        mapFirebaseAuthError(error),
        code: error.code,
      );
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        mapFirestoreError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Periksa koneksi internet Anda lalu coba lagi.',
        code: 'network-request-failed',
      );
    } on TimeoutException {
      throw const AuthServiceException(
        'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        code: 'timeout',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal masuk ke akun. Silakan coba beberapa saat lagi.',
      );
    }
  }

  /// Mendaftarkan akun baru menggunakan Email & Password dan menyimpan profil
  /// lengkap ke koleksi Firestore `users/{uid}`.
  ///
  /// Jika [role] adalah `'admin'`, [accessCode] wajib sesuai dengan
  /// [operatorAccessCode] (`OPERATOR2026`).
  Future<AppUserModel> registerWithEmail({
    required String nama,
    required String email,
    required String password,
    required String role,
    String? accessCode,
  }) async {
    final String trimmedNama = nama.trim();
    final String normalizedEmail = email.trim();
    final String normalizedRole = role.trim().toLowerCase();

    if (trimmedNama.length < 2) {
      throw const AuthServiceException(
        'Nama lengkap minimal terdiri dari 2 karakter.',
        code: 'invalid-name',
      );
    }
    if (normalizedEmail.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw const AuthServiceException(
        'Format alamat email tidak valid.',
        code: 'invalid-email',
      );
    }
    if (password.length < 6) {
      throw const AuthServiceException(
        'Password terlalu lemah. Gunakan minimal 6 karakter.',
        code: 'weak-password',
      );
    }
    if (!AppUserModel.registrableRoles.contains(normalizedRole)) {
      throw const AuthServiceException(
        'Peran pengguna tidak valid. Pilih Orang Tua, Siswa, atau Admin.',
        code: 'invalid-role',
      );
    }
    if (normalizedRole == AppUserModel.roleAdmin &&
        (accessCode ?? '').trim() != operatorAccessCode) {
      throw const AuthServiceException(
        'Kode akses operator tidak valid. Periksa kembali kode akses Anda.',
        code: 'invalid-access-code',
      );
    }

    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      return _registerLocal(
        nama: trimmedNama,
        email: normalizedEmail,
        password: password,
        role: normalizedRole,
      );
    }

    String? createdUid;
    try {
      final UserCredential credential =
          await auth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );
      final User? firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw const AuthServiceException(
          'Akun gagal dibuat. Silakan coba lagi.',
        );
      }

      createdUid = firebaseUser.uid;
      final AppUserModel newUser = AppUserModel(
        uid: firebaseUser.uid,
        nama: trimmedNama,
        email: normalizedEmail,
        role: normalizedRole,
        bookmarks: const <String>[],
        createdAt: DateTime.now(),
      );
      _pendingProfilesByUid[firebaseUser.uid] = newUser;

      try {
        await firebaseUser.updateDisplayName(trimmedNama);
      } catch (error) {
        debugPrint('Gagal memperbarui displayName FirebaseAuth: $error');
      }

      final FirebaseFirestore? db = _db;
      if (db != null) {
        await db
            .collection(usersCollection)
            .doc(newUser.uid)
            .set(newUser.toMap());
      }

      return newUser;
    } on AuthServiceException {
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(
        mapFirebaseAuthError(error),
        code: error.code,
      );
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        mapFirestoreError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Periksa koneksi internet Anda lalu coba lagi.',
        code: 'network-request-failed',
      );
    } on TimeoutException {
      throw const AuthServiceException(
        'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        code: 'timeout',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal mendaftarkan akun baru. Silakan coba beberapa saat lagi.',
      );
    } finally {
      if (createdUid != null) {
        _pendingProfilesByUid.remove(createdUid);
      }
    }
  }

  /// Masuk sebagai Tamu menggunakan `FirebaseAuth.instance.signInAnonymously()`
  /// dan mengembalikan [AppUserModel] dengan `role: 'tamu'` dan `nama: 'Tamu'`.
  Future<AppUserModel> signInAsGuest() async {
    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      _localUserCounter += 1;
      final AppUserModel guest = AppUserModel.guest(
        uid: 'local_guest_$_localUserCounter',
      );
      _localCurrentUser = guest;
      _emitLocalUser(guest);
      return guest;
    }

    try {
      final UserCredential credential = await auth.signInAnonymously();
      final User? firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw const AuthServiceException(
          'Gagal membuat sesi tamu. Silakan coba lagi.',
        );
      }
      return AppUserModel.guest(uid: firebaseUser.uid);
    } on AuthServiceException {
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(
        mapFirebaseAuthError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Periksa koneksi internet Anda lalu coba lagi.',
        code: 'network-request-failed',
      );
    } on TimeoutException {
      throw const AuthServiceException(
        'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        code: 'timeout',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal masuk sebagai tamu. Silakan coba beberapa saat lagi.',
      );
    }
  }

  /// Keluar dari sesi akun saat ini (termasuk sesi tamu).
  Future<void> signOut() async {
    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      _localCurrentUser = null;
      _emitLocalUser(null);
      return;
    }

    try {
      await auth.signOut();
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(
        mapFirebaseAuthError(error),
        code: error.code,
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal keluar dari akun. Silakan coba lagi.',
      );
    }
  }

  /// Mengambil dokumen profil pengguna `users/{uid}` dari Cloud Firestore
  /// (atau penyimpanan lokal pada mode fallback). Mengembalikan `null` jika
  /// dokumen tidak ditemukan.
  Future<AppUserModel?> fetchUserProfile(String uid) async {
    final String trimmedUid = uid.trim();
    if (trimmedUid.isEmpty) return null;

    final AppUserModel? pending = _pendingProfilesByUid[trimmedUid];
    if (pending != null) return pending;

    final FirebaseFirestore? db = _db;
    if (db == null) {
      return _localProfilesByUid[trimmedUid];
    }

    try {
      final DocumentSnapshot<Map<String, dynamic>> doc =
          await db.collection(usersCollection).doc(trimmedUid).get();
      if (!doc.exists) return null;
      return AppUserModel.fromFirestore(doc);
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        mapFirestoreError(error),
        code: error.code,
      );
    }
  }

  /// Memperbarui daftar `bookmarks` (`idSchool`) pada dokumen `users/{uid}`.
  Future<List<String>> updateBookmarks(
    String uid,
    List<String> bookmarks,
  ) async {
    final String trimmedUid = uid.trim();
    if (trimmedUid.isEmpty) {
      throw const AuthServiceException('UID pengguna tidak valid.');
    }

    final List<String> sanitized = <String>[];
    for (final String id in bookmarks) {
      final String trimmedId = id.trim();
      if (trimmedId.isNotEmpty && !sanitized.contains(trimmedId)) {
        sanitized.add(trimmedId);
      }
    }

    final FirebaseFirestore? db = _db;
    if (db == null) {
      final AppUserModel? existing = _localProfilesByUid[trimmedUid];
      if (existing != null) {
        final AppUserModel updated = existing.copyWith(bookmarks: sanitized);
        _localProfilesByUid[trimmedUid] = updated;
        if (_localCurrentUser?.uid == trimmedUid) {
          _localCurrentUser = updated;
        }
      } else if (_localCurrentUser?.uid == trimmedUid) {
        _localCurrentUser = _localCurrentUser!.copyWith(bookmarks: sanitized);
      }
      return List<String>.unmodifiable(sanitized);
    }

    try {
      await db.collection(usersCollection).doc(trimmedUid).set(
        <String, dynamic>{'bookmarks': sanitized},
        SetOptions(merge: true),
      );
      return List<String>.unmodifiable(sanitized);
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        mapFirestoreError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Gagal menyimpan sekolah favorit.',
        code: 'network-request-failed',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal memperbarui daftar bookmark sekolah.',
      );
    }
  }

  /// Memperbarui nama tampilan profil pengguna aktif di Firebase Auth
  /// (`displayName`) dan field `nama` pada dokumen Firestore `users/{uid}`
  /// (atau penyimpanan lokal pada mode fallback).
  Future<String> updateDisplayName(String newName) async {
    final String trimmedName = newName.trim();
    if (trimmedName.isEmpty) {
      throw const AuthServiceException(
        'Nama profil tidak boleh kosong.',
        code: 'invalid-name',
      );
    }
    if (trimmedName.length < 2) {
      throw const AuthServiceException(
        'Nama profil minimal terdiri dari 2 karakter.',
        code: 'invalid-name',
      );
    }

    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      final AppUserModel? localUser = _localCurrentUser;
      if (localUser == null || localUser.isGuest) {
        throw const AuthServiceException(
          'Ubah nama profil hanya tersedia untuk akun terdaftar.',
          code: 'guest-not-allowed',
        );
      }
      final AppUserModel updated = localUser.copyWith(nama: trimmedName);
      _localCurrentUser = updated;
      _localProfilesByUid[updated.uid] = updated;
      _emitLocalUser(updated);
      return trimmedName;
    }

    final User? firebaseUser = auth.currentUser;
    if (firebaseUser == null || firebaseUser.isAnonymous) {
      throw const AuthServiceException(
        'Ubah nama profil hanya tersedia untuk akun terdaftar.',
        code: 'guest-not-allowed',
      );
    }

    try {
      await firebaseUser.updateDisplayName(trimmedName);
      final FirebaseFirestore? db = _db;
      if (db != null) {
        await db.collection(usersCollection).doc(firebaseUser.uid).set(
          <String, dynamic>{'nama': trimmedName},
          SetOptions(merge: true),
        );
      }
      return trimmedName;
    } on AuthServiceException {
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(
        mapFirebaseAuthError(error),
        code: error.code,
      );
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        mapFirestoreError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Periksa koneksi internet Anda lalu coba lagi.',
        code: 'network-request-failed',
      );
    } on TimeoutException {
      throw const AuthServiceException(
        'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        code: 'timeout',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal memperbarui nama profil. Silakan coba beberapa saat lagi.',
      );
    }
  }

  /// Memperbarui foto profil pengguna aktif pada Firebase Auth (`photoURL`)
  /// dan field `photoUrl` pada dokumen Firestore `users/{uid}` menggunakan
  /// `SetOptions(merge: true)` (atau penyimpanan lokal pada mode fallback).
  ///
  /// Berikan string kosong (`''`) untuk menghapus foto profil.
  Future<String> updateProfilePhoto(String photoUrl) async {
    final String trimmedUrl = photoUrl.trim();
    if (trimmedUrl.isNotEmpty) {
      final Uri? parsed = Uri.tryParse(trimmedUrl);
      final bool isValid = parsed != null &&
          parsed.host.isNotEmpty &&
          (parsed.scheme == 'http' || parsed.scheme == 'https');
      if (!isValid) {
        throw const AuthServiceException(
          'URL foto profil tidak valid.',
          code: 'invalid-photo-url',
        );
      }
    }

    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      final AppUserModel? localUser = _localCurrentUser;
      if (localUser == null || localUser.isGuest) {
        throw const AuthServiceException(
          'Ganti foto profil hanya tersedia untuk akun terdaftar.',
          code: 'guest-not-allowed',
        );
      }
      final AppUserModel updated = localUser.copyWith(photoUrl: trimmedUrl);
      _localCurrentUser = updated;
      _localProfilesByUid[updated.uid] = updated;
      _emitLocalUser(updated);
      return trimmedUrl;
    }

    final User? firebaseUser = auth.currentUser;
    if (firebaseUser == null || firebaseUser.isAnonymous) {
      throw const AuthServiceException(
        'Ganti foto profil hanya tersedia untuk akun terdaftar.',
        code: 'guest-not-allowed',
      );
    }

    try {
      await firebaseUser.updatePhotoURL(
        trimmedUrl.isEmpty ? null : trimmedUrl,
      );
      final FirebaseFirestore? db = _db;
      if (db != null) {
        await db.collection(usersCollection).doc(firebaseUser.uid).set(
          <String, dynamic>{'photoUrl': trimmedUrl},
          SetOptions(merge: true),
        );
      }
      return trimmedUrl;
    } on AuthServiceException {
      rethrow;
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(
        mapFirebaseAuthError(error),
        code: error.code,
      );
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        mapFirestoreError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Periksa koneksi internet Anda lalu coba lagi.',
        code: 'network-request-failed',
      );
    } on TimeoutException {
      throw const AuthServiceException(
        'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        code: 'timeout',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal memperbarui foto profil. Silakan coba beberapa saat lagi.',
      );
    }
  }

  /// Memperbarui data akademik pribadi **Calon Siswa** (`nisn`,
  /// `jenjangTujuan`, `nilaiRapor`, `isAfirmasi`, `isMutasi`) pada dokumen
  /// Firestore `users/{uid}` (`SetOptions(merge: true)`) atau fallback lokal.
  Future<void> updateStudentAcademicProfile({
    required String nisn,
    required String jenjangTujuan,
    required double nilaiRapor,
    required bool isAfirmasi,
    required bool isMutasi,
  }) async {
    final String trimmedNisn = nisn.trim();
    if (trimmedNisn.isNotEmpty && !RegExp(r'^\d{10}$').hasMatch(trimmedNisn)) {
      throw const AuthServiceException(
        'NISN harus terdiri dari tepat 10 digit angka (atau kosongkan dulu).',
        code: 'invalid-nisn',
      );
    }
    if (!nilaiRapor.isFinite || nilaiRapor < 0.0 || nilaiRapor > 100.0) {
      throw const AuthServiceException(
        'Nilai rapor harus berada di antara 0 hingga 100.',
        code: 'invalid-rapor',
      );
    }
    final String normalizedJenjang =
        ChildProfileModel.normalizeJenjang(jenjangTujuan);
    final double clampedRapor = nilaiRapor.clamp(0.0, 100.0);

    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      final AppUserModel? localUser = _localCurrentUser;
      if (localUser == null || localUser.isGuest) {
        throw const AuthServiceException(
          'Data akademik hanya tersedia untuk akun terdaftar.',
          code: 'guest-not-allowed',
        );
      }
      final AppUserModel updated = localUser.copyWith(
        nisn: trimmedNisn,
        jenjangTujuan: normalizedJenjang,
        nilaiRapor: clampedRapor,
        isAfirmasi: isAfirmasi,
        isMutasi: isMutasi,
      );
      _localCurrentUser = updated;
      _localProfilesByUid[updated.uid] = updated;
      _emitLocalUser(updated);
      return;
    }

    final User? firebaseUser = auth.currentUser;
    if (firebaseUser == null || firebaseUser.isAnonymous) {
      throw const AuthServiceException(
        'Data akademik hanya tersedia untuk akun terdaftar.',
        code: 'guest-not-allowed',
      );
    }

    try {
      final FirebaseFirestore? db = _db;
      if (db != null) {
        await db.collection(usersCollection).doc(firebaseUser.uid).set(
          <String, dynamic>{
            'nisn': trimmedNisn,
            'jenjangTujuan': normalizedJenjang,
            'nilaiRapor': clampedRapor,
            'isAfirmasi': isAfirmasi,
            'isMutasi': isMutasi,
          },
          SetOptions(merge: true),
        );
      }
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        mapFirestoreError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Gagal menyimpan data akademik.',
        code: 'network-request-failed',
      );
    } on TimeoutException {
      throw const AuthServiceException(
        'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        code: 'timeout',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal menyimpan data akademik siswa. Silakan coba lagi.',
      );
    }
  }

  /// Memperbarui titik lokasi rumah tersimpan (`homeLat`, `homeLng`,
  /// `homeLabel`) pada dokumen Firestore `users/{uid}`
  /// (`SetOptions(merge: true)`) atau penyimpanan lokal fallback.
  Future<String> updateHomeLocation({
    required double lat,
    required double lng,
    required String label,
  }) async {
    if (!lat.isFinite || lat < -90.0 || lat > 90.0) {
      throw const AuthServiceException(
        'Koordinat lintang (latitude) tidak valid.',
        code: 'invalid-coordinates',
      );
    }
    if (!lng.isFinite || lng < -180.0 || lng > 180.0) {
      throw const AuthServiceException(
        'Koordinat bujur (longitude) tidak valid.',
        code: 'invalid-coordinates',
      );
    }
    final String trimmedLabel = label.trim();
    final String resolvedLabel = trimmedLabel.isNotEmpty
        ? trimmedLabel
        : LampungRegions.findNearestKabupaten(lat, lng);

    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      final AppUserModel? localUser = _localCurrentUser;
      if (localUser == null || localUser.isGuest) {
        throw const AuthServiceException(
          'Titik lokasi rumah hanya tersedia untuk akun terdaftar.',
          code: 'guest-not-allowed',
        );
      }
      final AppUserModel updated = localUser.copyWith(
        homeLat: lat,
        homeLng: lng,
        homeLabel: resolvedLabel,
      );
      _localCurrentUser = updated;
      _localProfilesByUid[updated.uid] = updated;
      _emitLocalUser(updated);
      return resolvedLabel;
    }

    final User? firebaseUser = auth.currentUser;
    if (firebaseUser == null || firebaseUser.isAnonymous) {
      throw const AuthServiceException(
        'Titik lokasi rumah hanya tersedia untuk akun terdaftar.',
        code: 'guest-not-allowed',
      );
    }

    try {
      final FirebaseFirestore? db = _db;
      if (db != null) {
        await db.collection(usersCollection).doc(firebaseUser.uid).set(
          <String, dynamic>{
            'homeLat': lat,
            'homeLng': lng,
            'homeLabel': resolvedLabel,
          },
          SetOptions(merge: true),
        );
      }
      return resolvedLabel;
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        mapFirestoreError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Gagal menyimpan titik lokasi rumah.',
        code: 'network-request-failed',
      );
    } on TimeoutException {
      throw const AuthServiceException(
        'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        code: 'timeout',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal menyimpan titik lokasi rumah. Silakan coba lagi.',
      );
    }
  }

  /// Menambah atau memperbarui [child] pada daftar `children` milik akun
  /// **Orang Tua / Wali** (`role == 'orang_tua'`) di Firestore `users/{uid}`
  /// (`SetOptions(merge: true)`) atau penyimpanan lokal fallback.
  Future<List<ChildProfileModel>> saveChildProfile(
    ChildProfileModel child, {
    List<ChildProfileModel>? existingChildren,
  }) async {
    final String trimmedNama = child.nama.trim();
    if (trimmedNama.length < 2) {
      throw const AuthServiceException(
        'Nama anak minimal terdiri dari 2 karakter.',
        code: 'invalid-child-name',
      );
    }
    final String trimmedNisn = child.nisn.trim();
    if (trimmedNisn.isNotEmpty && !RegExp(r'^\d{10}$').hasMatch(trimmedNisn)) {
      throw const AuthServiceException(
        'NISN anak harus tepat 10 digit angka (atau kosongkan dulu).',
        code: 'invalid-nisn',
      );
    }
    if (!child.nilaiRapor.isFinite ||
        child.nilaiRapor < 0.0 ||
        child.nilaiRapor > 100.0) {
      throw const AuthServiceException(
        'Nilai rapor anak harus berada di antara 0 hingga 100.',
        code: 'invalid-rapor',
      );
    }

    final String resolvedId = child.id.trim().isNotEmpty
        ? child.id.trim()
        : 'child_${DateTime.now().microsecondsSinceEpoch}';
    final ChildProfileModel sanitizedChild = child.copyWith(
      id: resolvedId,
      nama: trimmedNama,
      nisn: trimmedNisn,
      jenjangTujuan: ChildProfileModel.normalizeJenjang(child.jenjangTujuan),
      nilaiRapor: child.nilaiRapor.clamp(0.0, 100.0),
    );

    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      final AppUserModel? localUser = _localCurrentUser;
      if (localUser == null || !localUser.isOrangTua) {
        throw const AuthServiceException(
          'Manajemen daftar anak khusus untuk akun Orang Tua / Wali.',
          code: 'role-not-allowed',
        );
      }
      final List<ChildProfileModel> nextList =
          List<ChildProfileModel>.from(existingChildren ?? localUser.children);
      final int idx = nextList.indexWhere(
        (ChildProfileModel item) => item.id == sanitizedChild.id,
      );
      if (idx >= 0) {
        nextList[idx] = sanitizedChild;
      } else {
        if (nextList.length >= 15) {
          throw const AuthServiceException(
            'Maksimal 15 profil anak dapat disimpan pada satu akun.',
            code: 'children-limit-reached',
          );
        }
        nextList.add(sanitizedChild);
      }
      final AppUserModel updated = localUser.copyWith(children: nextList);
      _localCurrentUser = updated;
      _localProfilesByUid[updated.uid] = updated;
      _emitLocalUser(updated);
      return List<ChildProfileModel>.unmodifiable(nextList);
    }

    final User? firebaseUser = auth.currentUser;
    if (firebaseUser == null || firebaseUser.isAnonymous) {
      throw const AuthServiceException(
        'Manajemen daftar anak khusus untuk akun Orang Tua / Wali.',
        code: 'role-not-allowed',
      );
    }

    try {
      List<ChildProfileModel> baseList;
      if (existingChildren != null) {
        baseList = List<ChildProfileModel>.from(existingChildren);
      } else {
        final AppUserModel? profile = await fetchUserProfile(firebaseUser.uid);
        if (profile != null && !profile.isOrangTua) {
          throw const AuthServiceException(
            'Manajemen daftar anak khusus untuk akun Orang Tua / Wali.',
            code: 'role-not-allowed',
          );
        }
        baseList = List<ChildProfileModel>.from(
          profile?.children ?? const <ChildProfileModel>[],
        );
      }

      final int idx = baseList.indexWhere(
        (ChildProfileModel item) => item.id == sanitizedChild.id,
      );
      if (idx >= 0) {
        baseList[idx] = sanitizedChild;
      } else {
        if (baseList.length >= 15) {
          throw const AuthServiceException(
            'Maksimal 15 profil anak dapat disimpan pada satu akun.',
            code: 'children-limit-reached',
          );
        }
        baseList.add(sanitizedChild);
      }

      final FirebaseFirestore? db = _db;
      if (db != null) {
        await db.collection(usersCollection).doc(firebaseUser.uid).set(
          <String, dynamic>{
            'children': baseList
                .map((ChildProfileModel item) => item.toMap())
                .toList(),
          },
          SetOptions(merge: true),
        );
      }
      return List<ChildProfileModel>.unmodifiable(baseList);
    } on AuthServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        mapFirestoreError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Gagal menyimpan profil anak.',
        code: 'network-request-failed',
      );
    } on TimeoutException {
      throw const AuthServiceException(
        'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        code: 'timeout',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal menyimpan profil anak. Silakan coba lagi.',
      );
    }
  }

  /// Menghapus profil anak dengan [childId] dari akun **Orang Tua / Wali**
  /// (`role == 'orang_tua'`) di Firestore `users/{uid}`
  /// (`SetOptions(merge: true)`) atau penyimpanan lokal fallback.
  Future<List<ChildProfileModel>> deleteChildProfile(
    String childId, {
    List<ChildProfileModel>? existingChildren,
  }) async {
    final String trimmedId = childId.trim();
    if (trimmedId.isEmpty) {
      throw const AuthServiceException(
        'ID profil anak tidak valid.',
        code: 'invalid-child-id',
      );
    }

    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      final AppUserModel? localUser = _localCurrentUser;
      if (localUser == null || !localUser.isOrangTua) {
        throw const AuthServiceException(
          'Manajemen daftar anak khusus untuk akun Orang Tua / Wali.',
          code: 'role-not-allowed',
        );
      }
      final List<ChildProfileModel> nextList =
          List<ChildProfileModel>.from(existingChildren ?? localUser.children)
            ..removeWhere((ChildProfileModel item) => item.id == trimmedId);
      final AppUserModel updated = localUser.copyWith(children: nextList);
      _localCurrentUser = updated;
      _localProfilesByUid[updated.uid] = updated;
      _emitLocalUser(updated);
      return List<ChildProfileModel>.unmodifiable(nextList);
    }

    final User? firebaseUser = auth.currentUser;
    if (firebaseUser == null || firebaseUser.isAnonymous) {
      throw const AuthServiceException(
        'Manajemen daftar anak khusus untuk akun Orang Tua / Wali.',
        code: 'role-not-allowed',
      );
    }

    try {
      List<ChildProfileModel> baseList;
      if (existingChildren != null) {
        baseList = List<ChildProfileModel>.from(existingChildren);
      } else {
        final AppUserModel? profile = await fetchUserProfile(firebaseUser.uid);
        if (profile != null && !profile.isOrangTua) {
          throw const AuthServiceException(
            'Manajemen daftar anak khusus untuk akun Orang Tua / Wali.',
            code: 'role-not-allowed',
          );
        }
        baseList = List<ChildProfileModel>.from(
          profile?.children ?? const <ChildProfileModel>[],
        );
      }

      baseList.removeWhere((ChildProfileModel item) => item.id == trimmedId);

      final FirebaseFirestore? db = _db;
      if (db != null) {
        await db.collection(usersCollection).doc(firebaseUser.uid).set(
          <String, dynamic>{
            'children': baseList
                .map((ChildProfileModel item) => item.toMap())
                .toList(),
          },
          SetOptions(merge: true),
        );
      }
      return List<ChildProfileModel>.unmodifiable(baseList);
    } on AuthServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      throw AuthServiceException(
        mapFirestoreError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Gagal menghapus profil anak.',
        code: 'network-request-failed',
      );
    } on TimeoutException {
      throw const AuthServiceException(
        'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        code: 'timeout',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal menghapus profil anak. Silakan coba lagi.',
      );
    }
  }

  /// Mengirim tautan reset kata sandi ke [email] menggunakan Firebase Auth
  /// dengan penanganan error Bahasa Indonesia yang jelas.
  Future<void> sendPasswordResetEmail(String email) async {
    final String normalizedEmail = email.trim();
    if (normalizedEmail.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedEmail)) {
      throw const AuthServiceException(
        'Format alamat email tidak valid.',
        code: 'invalid-email',
      );
    }

    final FirebaseAuth? auth = _auth;
    if (auth == null) {
      localSentPasswordResetEmails.add(normalizedEmail);
      return;
    }

    try {
      await auth.sendPasswordResetEmail(email: normalizedEmail);
    } on FirebaseAuthException catch (error) {
      throw AuthServiceException(
        mapFirebaseAuthError(error),
        code: error.code,
      );
    } on SocketException {
      throw const AuthServiceException(
        'Jaringan bermasalah. Periksa koneksi internet Anda lalu coba lagi.',
        code: 'network-request-failed',
      );
    } on TimeoutException {
      throw const AuthServiceException(
        'Koneksi ke server melebihi batas waktu. Silakan coba lagi.',
        code: 'timeout',
      );
    } catch (_) {
      throw const AuthServiceException(
        'Gagal mengirim email reset kata sandi. Silakan coba lagi.',
      );
    }
  }

  /// Memetakan kode error `FirebaseAuthException` ke pesan Bahasa Indonesia
  /// yang jelas bagi pengguna.
  static String mapFirebaseAuthError(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Format alamat email tidak valid.';
      case 'missing-email':
        return 'Alamat email wajib diisi terlebih dahulu.';
      case 'requires-recent-login':
        return 'Demi keamanan, silakan masuk ulang terlebih dahulu lalu coba lagi.';
      case 'weak-password':
        return 'Password terlalu lemah. Gunakan minimal 6 karakter.';
      case 'email-already-in-use':
        return 'Email sudah terdaftar. Silakan masuk atau gunakan email lain.';
      case 'user-not-found':
        return 'Akun tidak ditemukan. Periksa email Anda atau daftar akun baru.';
      case 'wrong-password':
        return 'Password yang Anda masukkan salah.';
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Email atau password salah, atau akun tidak ditemukan.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan. Hubungi operator sekolah.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan login. Tunggu beberapa saat lalu coba lagi.';
      case 'network-request-failed':
        return 'Jaringan bermasalah. Periksa koneksi internet Anda lalu coba lagi.';
      case 'operation-not-allowed':
        return 'Metode autentikasi ini belum diaktifkan di Firebase Console.';
      case 'channel-error':
        return 'Mohon lengkapi email dan password terlebih dahulu.';
      default:
        return 'Autentikasi gagal (${error.code}). Silakan coba lagi.';
    }
  }

  /// Memetakan kode error `FirebaseException` (Firestore) ke pesan Bahasa Indonesia.
  static String mapFirestoreError(FirebaseException error) {
    switch (error.code) {
      case 'unavailable':
        return 'Layanan sedang tidak dapat dijangkau. Periksa jaringan Anda.';
      case 'permission-denied':
        return 'Akses ke data profil ditolak oleh aturan keamanan.';
      case 'deadline-exceeded':
        return 'Koneksi ke server terlalu lama. Silakan coba lagi.';
      default:
        return 'Gagal menyinkronkan profil pengguna (${error.code}).';
    }
  }

  /// Mendaftarkan akun preset ke penyimpanan lokal (berguna untuk pengujian).
  @visibleForTesting
  void seedLocalAccount({
    required AppUserModel user,
    required String password,
  }) {
    _localProfilesByUid[user.uid] = user;
    if (user.email.isNotEmpty) {
      _localUidByEmail[user.email.toLowerCase()] = user.uid;
    }
    _localPasswordByUid[user.uid] = password;
  }

  /// Menutup stream lokal apabila layanan tidak lagi dipakai.
  void dispose() {
    if (!_localAuthController.isClosed) {
      unawaited(_localAuthController.close());
    }
  }

  AppUserModel _signInLocal(String normalizedEmail, String password) {
    final String? uid = _localUidByEmail[normalizedEmail.toLowerCase()];
    if (uid == null) {
      throw const AuthServiceException(
        'Akun tidak ditemukan. Periksa email Anda atau daftar akun baru.',
        code: 'user-not-found',
      );
    }
    final String? savedPassword = _localPasswordByUid[uid];
    if (savedPassword != null && savedPassword != password) {
      throw const AuthServiceException(
        'Password yang Anda masukkan salah.',
        code: 'wrong-password',
      );
    }
    final AppUserModel profile = _localProfilesByUid[uid]!;
    _localCurrentUser = profile;
    _emitLocalUser(profile);
    return profile;
  }

  AppUserModel _registerLocal({
    required String nama,
    required String email,
    required String password,
    required String role,
  }) {
    final String emailKey = email.toLowerCase();
    if (_localUidByEmail.containsKey(emailKey)) {
      throw const AuthServiceException(
        'Email sudah terdaftar. Silakan masuk atau gunakan email lain.',
        code: 'email-already-in-use',
      );
    }

    _localUserCounter += 1;
    final String uid = 'local_user_$_localUserCounter';
    final AppUserModel newUser = AppUserModel(
      uid: uid,
      nama: nama,
      email: email,
      role: role,
      bookmarks: const <String>[],
      createdAt: DateTime.now(),
    );
    _localProfilesByUid[uid] = newUser;
    _localUidByEmail[emailKey] = uid;
    _localPasswordByUid[uid] = password;
    _localCurrentUser = newUser;
    _emitLocalUser(newUser);
    return newUser;
  }

  Future<AppUserModel> _resolveProfileForFirebaseUser(User firebaseUser) async {
    if (firebaseUser.isAnonymous) {
      return AppUserModel.guest(
        uid: firebaseUser.uid,
        createdAt: firebaseUser.metadata.creationTime,
      );
    }

    final AppUserModel? pending = _pendingProfilesByUid[firebaseUser.uid];
    if (pending != null) return pending;

    try {
      final AppUserModel? existing = await fetchUserProfile(firebaseUser.uid);
      if (existing != null) return existing;
    } catch (error) {
      debugPrint('Gagal mengambil profil users/${firebaseUser.uid}: $error');
    }

    return _buildFallbackProfile(firebaseUser);
  }

  AppUserModel _buildFallbackProfile(User firebaseUser, {String? email}) {
    final String resolvedEmail =
        (firebaseUser.email ?? email ?? '').trim();
    final String displayName = (firebaseUser.displayName ?? '').trim();
    final String fallbackName = displayName.isNotEmpty
        ? displayName
        : (resolvedEmail.contains('@')
            ? resolvedEmail.split('@').first
            : 'Pengguna');

    return AppUserModel(
      uid: firebaseUser.uid,
      nama: fallbackName,
      email: resolvedEmail,
      role: AppUserModel.roleOrangTua,
      photoUrl: (firebaseUser.photoURL ?? '').trim(),
      bookmarks: const <String>[],
      createdAt: firebaseUser.metadata.creationTime ?? DateTime.now(),
    );
  }

  Future<void> _saveUserProfileSafely(AppUserModel profile) async {
    final FirebaseFirestore? db = _db;
    if (db == null) return;
    try {
      await db
          .collection(usersCollection)
          .doc(profile.uid)
          .set(profile.toMap(), SetOptions(merge: true));
    } catch (error) {
      debugPrint('Gagal menyimpan fallback profil users/${profile.uid}: $error');
    }
  }

  void _emitLocalUser(AppUserModel? user) {
    if (!_localAuthController.isClosed) {
      _localAuthController.add(user);
    }
  }
}
