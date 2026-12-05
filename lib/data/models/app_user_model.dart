import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Model data pengguna aplikasi **Ayo Sekolah** dengan dukungan multi-role
/// (`tamu`, `orang_tua`, `siswa`, `admin`) serta daftar bookmark sekolah.
class AppUserModel {
  const AppUserModel({
    required this.uid,
    required this.nama,
    required this.email,
    required this.role,
    this.photoUrl = '',
    this.bookmarks = const <String>[],
    required this.createdAt,
  });

  static const String roleTamu = 'tamu';
  static const String roleOrangTua = 'orang_tua';
  static const String roleSiswa = 'siswa';
  static const String roleAdmin = 'admin';

  /// Seluruh peran yang dikenali oleh aplikasi.
  static const List<String> allRoles = <String>[
    roleTamu,
    roleOrangTua,
    roleSiswa,
    roleAdmin,
  ];

  /// Daftar peran yang dapat dipilih pengguna pada formulir pendaftaran akun.
  static const List<String> registrableRoles = <String>[
    roleOrangTua,
    roleSiswa,
    roleAdmin,
  ];

  final String uid;
  final String nama;
  final String email;

  /// Peran akun: `'tamu'`, `'orang_tua'`, `'siswa'`, atau `'admin'`.
  final String role;

  /// URL foto profil pengguna (kosong `''` jika belum mengunggah foto).
  final String photoUrl;

  /// Daftar `idSchool` sekolah impian yang disimpan (bookmark) pengguna.
  final List<String> bookmarks;

  final DateTime createdAt;

  /// Bernilai `true` apabila pengguna memiliki URL foto profil aktif.
  bool get hasPhoto => photoUrl.trim().isNotEmpty;

  /// Bernilai `true` apabila pengguna masuk sebagai tamu (tanpa akun terdaftar).
  bool get isGuest => role == roleTamu;

  /// Bernilai `true` apabila pengguna memiliki peran Admin / Operator Sekolah.
  bool get isAdmin => role == roleAdmin;

  /// Label peran berbahasa Indonesia yang ramah dibaca pada UI.
  String get roleLabel => labelForRole(role);

  /// Inisial 1–2 huruf dari [nama] untuk avatar profil.
  String get initials {
    final List<String> parts = nama
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts[1].substring(0, 1)}'
        .toUpperCase();
  }

  /// Mengembalikan label peran Bahasa Indonesia untuk [role].
  static String labelForRole(String role) {
    switch (role) {
      case roleTamu:
        return 'Tamu';
      case roleOrangTua:
        return 'Orang Tua / Wali';
      case roleSiswa:
        return 'Calon Siswa';
      case roleAdmin:
        return 'Admin / Operator';
      default:
        return 'Pengguna';
    }
  }

  /// Menormalisasi nilai peran agar selalu berada pada himpunan yang valid.
  static String normalizeRole(String? rawRole, {String fallback = roleSiswa}) {
    final String trimmed = (rawRole ?? '').trim().toLowerCase();
    if (allRoles.contains(trimmed)) return trimmed;
    return fallback;
  }

  /// Membuat [AppUserModel] khusus untuk sesi Tamu (Firebase Anonymous Auth).
  factory AppUserModel.guest({
    required String uid,
    DateTime? createdAt,
  }) {
    return AppUserModel(
      uid: uid,
      nama: 'Tamu',
      email: '',
      role: roleTamu,
      bookmarks: const <String>[],
      createdAt: createdAt ?? DateTime.now(),
    );
  }

  /// Membuat [AppUserModel] dari [DocumentSnapshot] Cloud Firestore.
  factory AppUserModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    return AppUserModel.fromMap(data, documentId: doc.id);
  }

  /// Membuat [AppUserModel] dari [Map] key-value dengan fallback [documentId].
  factory AppUserModel.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final String rawUid = (map['uid'] as String?)?.trim() ?? '';
    final String resolvedUid = rawUid.isNotEmpty ? rawUid : (documentId ?? '');
    final String resolvedRole = normalizeRole(
      map['role'] as String?,
      fallback: roleSiswa,
    );
    final String rawNama = (map['nama'] as String?)?.trim() ?? '';
    final String resolvedNama = rawNama.isNotEmpty
        ? rawNama
        : (resolvedRole == roleTamu ? 'Tamu' : 'Pengguna');

    return AppUserModel(
      uid: resolvedUid,
      nama: resolvedNama,
      email: (map['email'] as String?)?.trim() ?? '',
      role: resolvedRole,
      photoUrl: (map['photoUrl'] as String?)?.trim() ?? '',
      bookmarks: _parseBookmarks(map['bookmarks']),
      createdAt: _parseDateTime(map['createdAt']),
    );
  }

  /// Mengonversi [AppUserModel] ke [Map] untuk disimpan pada koleksi `users`.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'nama': nama,
      'email': email,
      'role': role,
      'photoUrl': photoUrl.trim(),
      'bookmarks': _sanitizeBookmarks(bookmarks),
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Membuat salinan [AppUserModel] dengan beberapa properti yang diperbarui.
  AppUserModel copyWith({
    String? uid,
    String? nama,
    String? email,
    String? role,
    String? photoUrl,
    List<String>? bookmarks,
    DateTime? createdAt,
  }) {
    return AppUserModel(
      uid: uid ?? this.uid,
      nama: nama ?? this.nama,
      email: email ?? this.email,
      role: role ?? this.role,
      photoUrl: photoUrl != null ? photoUrl.trim() : this.photoUrl,
      bookmarks: bookmarks != null
          ? List<String>.unmodifiable(_sanitizeBookmarks(bookmarks))
          : this.bookmarks,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static List<String> _parseBookmarks(Object? raw) {
    if (raw is! Iterable<Object?>) return const <String>[];
    final List<String> parsed = <String>[];
    for (final Object? item in raw) {
      if (item is String) {
        final String trimmed = item.trim();
        if (trimmed.isNotEmpty && !parsed.contains(trimmed)) {
          parsed.add(trimmed);
        }
      }
    }
    return List<String>.unmodifiable(parsed);
  }

  static List<String> _sanitizeBookmarks(List<String> raw) {
    final List<String> sanitized = <String>[];
    for (final String item in raw) {
      final String trimmed = item.trim();
      if (trimmed.isNotEmpty && !sanitized.contains(trimmed)) {
        sanitized.add(trimmed);
      }
    }
    return sanitized;
  }

  static DateTime _parseDateTime(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return DateTime.now();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppUserModel &&
        other.uid == uid &&
        other.nama == nama &&
        other.email == email &&
        other.role == role &&
        other.photoUrl == photoUrl &&
        listEquals(other.bookmarks, bookmarks) &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(
        uid,
        nama,
        email,
        role,
        photoUrl,
        Object.hashAll(bookmarks),
        createdAt,
      );

  @override
  String toString() {
    return 'AppUserModel(uid: $uid, nama: $nama, email: $email, '
        'role: $role, hasPhoto: $hasPhoto, bookmarks: ${bookmarks.length})';
  }
}
