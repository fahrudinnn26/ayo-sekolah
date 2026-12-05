import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Model data profil anak yang didampingi oleh akun **Orang Tua / Wali**
/// (`role == 'orang_tua'`).
class ChildProfileModel {
  const ChildProfileModel({
    required this.id,
    required this.nama,
    this.nisn = '',
    this.jenjangTujuan = defaultJenjangTujuan,
    this.nilaiRapor = defaultNilaiRapor,
    this.isAfirmasi = false,
    this.isMutasi = false,
  });

  static const String defaultJenjangTujuan = 'SMA';
  static const double defaultNilaiRapor = 85.0;

  /// Daftar jenjang tujuan pendidikan yang valid.
  static const List<String> validJenjang = <String>[
    'SD',
    'SMP',
    'SMA',
    'SMK',
  ];

  final String id;
  final String nama;
  final String nisn;

  /// Jenjang sekolah tujuan: `'SD'`, `'SMP'`, `'SMA'`, atau `'SMK'`.
  final String jenjangTujuan;

  /// Rata-rata nilai rapor dalam rentang `0.0` hingga `100.0`.
  final double nilaiRapor;

  /// Kepemilikan syarat jalur Afirmasi (KIP/PKH/DTKS aktif).
  final bool isAfirmasi;

  /// Kepemilikan syarat jalur Mutasi (surat pindah tugas orang tua).
  final bool isMutasi;

  /// Menormalisasi nilai jenjang agar selalu valid (`SD`/`SMP`/`SMA`/`SMK`).
  static String normalizeJenjang(
    String? raw, {
    String fallback = defaultJenjangTujuan,
  }) {
    final String upper = (raw ?? '').trim().toUpperCase();
    if (validJenjang.contains(upper)) return upper;
    return fallback;
  }

  /// Membuat [ChildProfileModel] dari [Map] Firestore secara aman.
  factory ChildProfileModel.fromMap(
    Map<String, dynamic> map, {
    String? fallbackId,
  }) {
    final String rawId = (map['id'] as String?)?.trim() ?? '';
    final String resolvedId = rawId.isNotEmpty ? rawId : (fallbackId ?? '');
    final String resolvedNama = (map['nama'] as String?)?.trim() ?? '';
    final String resolvedNisn = (map['nisn'] as String?)?.trim() ?? '';
    final double parsedRapor = _parseDouble(map['nilaiRapor']) ?? defaultNilaiRapor;

    return ChildProfileModel(
      id: resolvedId,
      nama: resolvedNama.isNotEmpty ? resolvedNama : 'Anak',
      nisn: resolvedNisn,
      jenjangTujuan: normalizeJenjang(map['jenjangTujuan'] as String?),
      nilaiRapor: parsedRapor.clamp(0.0, 100.0),
      isAfirmasi: map['isAfirmasi'] == true,
      isMutasi: map['isMutasi'] == true,
    );
  }

  /// Mengonversi [ChildProfileModel] ke [Map] untuk disimpan pada array
  /// `children` di dokumen Firestore `users/{uid}`.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'id': id.trim(),
      'nama': nama.trim(),
      'nisn': nisn.trim(),
      'jenjangTujuan': normalizeJenjang(jenjangTujuan),
      'nilaiRapor': nilaiRapor.clamp(0.0, 100.0),
      'isAfirmasi': isAfirmasi,
      'isMutasi': isMutasi,
    };
  }

  /// Membuat salinan [ChildProfileModel] dengan properti yang diperbarui.
  ChildProfileModel copyWith({
    String? id,
    String? nama,
    String? nisn,
    String? jenjangTujuan,
    double? nilaiRapor,
    bool? isAfirmasi,
    bool? isMutasi,
  }) {
    return ChildProfileModel(
      id: id != null ? id.trim() : this.id,
      nama: nama != null ? nama.trim() : this.nama,
      nisn: nisn != null ? nisn.trim() : this.nisn,
      jenjangTujuan: jenjangTujuan != null
          ? normalizeJenjang(jenjangTujuan)
          : this.jenjangTujuan,
      nilaiRapor: (nilaiRapor ?? this.nilaiRapor).clamp(0.0, 100.0),
      isAfirmasi: isAfirmasi ?? this.isAfirmasi,
      isMutasi: isMutasi ?? this.isMutasi,
    );
  }

  static double? _parseDouble(Object? value) {
    if (value is num) {
      final double d = value.toDouble();
      return d.isFinite ? d : null;
    }
    if (value is String) {
      final double? parsed = double.tryParse(value.trim().replaceAll(',', '.'));
      return parsed != null && parsed.isFinite ? parsed : null;
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ChildProfileModel &&
        other.id == id &&
        other.nama == nama &&
        other.nisn == nisn &&
        other.jenjangTujuan == jenjangTujuan &&
        other.nilaiRapor == nilaiRapor &&
        other.isAfirmasi == isAfirmasi &&
        other.isMutasi == isMutasi;
  }

  @override
  int get hashCode => Object.hash(
        id,
        nama,
        nisn,
        jenjangTujuan,
        nilaiRapor,
        isAfirmasi,
        isMutasi,
      );

  @override
  String toString() {
    return 'ChildProfileModel(id: $id, nama: $nama, '
        'jenjangTujuan: $jenjangTujuan, nilaiRapor: $nilaiRapor, '
        'isAfirmasi: $isAfirmasi, isMutasi: $isMutasi)';
  }
}

/// Model data pengguna aplikasi **Ayo Sekolah** dengan dukungan multi-role
/// (`tamu`, `orang_tua`, `siswa`, `admin`), daftar bookmark sekolah, titik
/// lokasi rumah tersimpan, profil akademik pribadi (**Calon Siswa**), serta
/// profil multi-anak (**Orang Tua / Wali**).
class AppUserModel {
  const AppUserModel({
    required this.uid,
    required this.nama,
    required this.email,
    required this.role,
    this.photoUrl = '',
    this.bookmarks = const <String>[],
    this.homeLat,
    this.homeLng,
    this.homeLabel = '',
    this.nisn = '',
    this.jenjangTujuan = ChildProfileModel.defaultJenjangTujuan,
    this.nilaiRapor,
    this.isAfirmasi = false,
    this.isMutasi = false,
    this.children = const <ChildProfileModel>[],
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

  /// Koordinat lintang titik lokasi rumah (dipakai Siswa & Orang Tua).
  final double? homeLat;

  /// Koordinat bujur titik lokasi rumah (dipakai Siswa & Orang Tua).
  final double? homeLng;

  /// Label ringkas lokasi rumah (mis. nama kelurahan/kecamatan/kabupaten).
  final String homeLabel;

  /// NISN pribadi (khusus Calon Siswa, default `''`).
  final String nisn;

  /// Jenjang tujuan pribadi Calon Siswa (`SD`/`SMP`/`SMA`/`SMK`, default `'SMA'`).
  final String jenjangTujuan;

  /// Rata-rata nilai rapor pribadi Calon Siswa (`null` jika belum diisi).
  final double? nilaiRapor;

  /// Status syarat jalur Afirmasi pribadi Calon Siswa (KIP/PKH/DTKS).
  final bool isAfirmasi;

  /// Status syarat jalur Mutasi pribadi Calon Siswa (pindah tugas orang tua).
  final bool isMutasi;

  /// Daftar profil anak yang didampingi (khusus Orang Tua / Wali).
  final List<ChildProfileModel> children;

  final DateTime createdAt;

  /// Bernilai `true` apabila pengguna memiliki URL foto profil aktif.
  bool get hasPhoto => photoUrl.trim().isNotEmpty;

  /// Bernilai `true` apabila pengguna masuk sebagai tamu (tanpa akun terdaftar).
  bool get isGuest => role == roleTamu;

  /// Bernilai `true` apabila pengguna memiliki peran Admin / Operator Sekolah.
  bool get isAdmin => role == roleAdmin;

  /// Bernilai `true` apabila pengguna memiliki peran Calon Siswa.
  bool get isSiswa => role == roleSiswa;

  /// Bernilai `true` apabila pengguna memiliki peran Orang Tua / Wali.
  bool get isOrangTua => role == roleOrangTua;

  /// Bernilai `true` apabila pengguna telah menyimpan koordinat titik rumah valid.
  bool get hasHomeLocation =>
      homeLat != null &&
      homeLng != null &&
      homeLat!.isFinite &&
      homeLng!.isFinite &&
      homeLat! >= -90.0 &&
      homeLat! <= 90.0 &&
      homeLng! >= -180.0 &&
      homeLng! <= 180.0;

  /// Bernilai `true` apabila Calon Siswa telah melengkapi data akademik pribadinya.
  bool get hasStudentAcademicProfile =>
      nilaiRapor != null ||
      nisn.trim().isNotEmpty ||
      isAfirmasi ||
      isMutasi;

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
  ///
  /// Backward-compatible: dokumen Firestore lama tanpa field lokasi rumah,
  /// data akademik siswa, maupun array `children` tetap terbaca aman.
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

    final double? parsedLat = _parseOptionalDouble(map['homeLat']);
    final double? parsedLng = _parseOptionalDouble(map['homeLng']);
    final bool validCoords = parsedLat != null &&
        parsedLng != null &&
        parsedLat >= -90.0 &&
        parsedLat <= 90.0 &&
        parsedLng >= -180.0 &&
        parsedLng <= 180.0;

    final double? rawRapor = _parseOptionalDouble(map['nilaiRapor']);
    final double? clampedRapor = rawRapor?.clamp(0.0, 100.0);

    return AppUserModel(
      uid: resolvedUid,
      nama: resolvedNama,
      email: (map['email'] as String?)?.trim() ?? '',
      role: resolvedRole,
      photoUrl: (map['photoUrl'] as String?)?.trim() ?? '',
      bookmarks: _parseBookmarks(map['bookmarks']),
      homeLat: validCoords ? parsedLat : null,
      homeLng: validCoords ? parsedLng : null,
      homeLabel: (map['homeLabel'] as String?)?.trim() ?? '',
      nisn: (map['nisn'] as String?)?.trim() ?? '',
      jenjangTujuan: ChildProfileModel.normalizeJenjang(
        map['jenjangTujuan'] as String?,
      ),
      nilaiRapor: clampedRapor,
      isAfirmasi: map['isAfirmasi'] == true,
      isMutasi: map['isMutasi'] == true,
      children: _parseChildren(map['children']),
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
      'homeLat': hasHomeLocation ? homeLat : null,
      'homeLng': hasHomeLocation ? homeLng : null,
      'homeLabel': homeLabel.trim(),
      'nisn': nisn.trim(),
      'jenjangTujuan': ChildProfileModel.normalizeJenjang(jenjangTujuan),
      'nilaiRapor': nilaiRapor?.clamp(0.0, 100.0),
      'isAfirmasi': isAfirmasi,
      'isMutasi': isMutasi,
      'children': children
          .map((ChildProfileModel child) => child.toMap())
          .toList(),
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
    double? homeLat,
    double? homeLng,
    String? homeLabel,
    bool clearHomeLocation = false,
    String? nisn,
    String? jenjangTujuan,
    double? nilaiRapor,
    bool clearNilaiRapor = false,
    bool? isAfirmasi,
    bool? isMutasi,
    List<ChildProfileModel>? children,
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
      homeLat: clearHomeLocation ? null : (homeLat ?? this.homeLat),
      homeLng: clearHomeLocation ? null : (homeLng ?? this.homeLng),
      homeLabel: clearHomeLocation
          ? ''
          : (homeLabel != null ? homeLabel.trim() : this.homeLabel),
      nisn: nisn != null ? nisn.trim() : this.nisn,
      jenjangTujuan: jenjangTujuan != null
          ? ChildProfileModel.normalizeJenjang(jenjangTujuan)
          : this.jenjangTujuan,
      nilaiRapor: clearNilaiRapor
          ? null
          : (nilaiRapor != null ? nilaiRapor.clamp(0.0, 100.0) : this.nilaiRapor),
      isAfirmasi: isAfirmasi ?? this.isAfirmasi,
      isMutasi: isMutasi ?? this.isMutasi,
      children: children != null
          ? List<ChildProfileModel>.unmodifiable(children)
          : this.children,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static double? _parseOptionalDouble(Object? value) {
    if (value == null) return null;
    if (value is num) {
      final double d = value.toDouble();
      return d.isFinite ? d : null;
    }
    if (value is String) {
      final double? parsed = double.tryParse(value.trim().replaceAll(',', '.'));
      return parsed != null && parsed.isFinite ? parsed : null;
    }
    return null;
  }

  static List<ChildProfileModel> _parseChildren(Object? raw) {
    if (raw is! Iterable<Object?>) return const <ChildProfileModel>[];
    final List<ChildProfileModel> parsed = <ChildProfileModel>[];
    final Set<String> seenIds = <String>{};
    int index = 0;
    for (final Object? item in raw) {
      index += 1;
      if (item is Map) {
        final Map<String, dynamic> normalized = <String, dynamic>{};
        item.forEach((Object? key, Object? value) {
          if (key != null) {
            normalized[key.toString()] = value;
          }
        });
        final ChildProfileModel child = ChildProfileModel.fromMap(
          normalized,
          fallbackId: 'child_$index',
        );
        if (child.id.isNotEmpty && seenIds.add(child.id)) {
          parsed.add(child);
        }
      }
    }
    return List<ChildProfileModel>.unmodifiable(parsed);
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
        other.homeLat == homeLat &&
        other.homeLng == homeLng &&
        other.homeLabel == homeLabel &&
        other.nisn == nisn &&
        other.jenjangTujuan == jenjangTujuan &&
        other.nilaiRapor == nilaiRapor &&
        other.isAfirmasi == isAfirmasi &&
        other.isMutasi == isMutasi &&
        listEquals(other.children, children) &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
        uid,
        nama,
        email,
        role,
        photoUrl,
        Object.hashAll(bookmarks),
        homeLat,
        homeLng,
        homeLabel,
        nisn,
        jenjangTujuan,
        nilaiRapor,
        isAfirmasi,
        isMutasi,
        Object.hashAll(children),
        createdAt,
      ]);

  @override
  String toString() {
    return 'AppUserModel(uid: $uid, nama: $nama, email: $email, '
        'role: $role, hasPhoto: $hasPhoto, bookmarks: ${bookmarks.length}, '
        'hasHome: $hasHomeLocation, children: ${children.length})';
  }
}
