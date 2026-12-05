import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Model data draf pendaftaran untuk Simulasi PPDB Sandbox.
class RegistrationDraftModel {
  const RegistrationDraftModel({
    required this.idRegistrasi,
    required this.idSchool,
    required this.namaSekolah,
    required this.namaSiswa,
    required this.nisn,
    required this.jalurPilihan,
    required this.rataRataRapor,
    required this.jarakMeter,
    required this.statusSeleksi,
    required this.createdAt,
    this.userId,
    this.catatanOperator,
    this.validatedBy,
  }) : assert(
          statusSeleksi >= PpdbConstants.statusDrafTersimpan &&
              statusSeleksi <= PpdbConstants.statusTerkirimSimulasi,
          'statusSeleksi harus bernilai antara 1 hingga 4.',
        );

  final String idRegistrasi;
  final String idSchool;
  final String namaSekolah;
  final String namaSiswa;
  final String nisn;

  /// Jalur PPDB yang dipilih (Zonasi, Prestasi, Afirmasi, atau Mutasi).
  final String jalurPilihan;

  final double rataRataRapor;
  final double jarakMeter;

  /// Status progres seleksi simulasi (1–4):
  /// - 1: Draf Tersimpan
  /// - 2: Kelengkapan Berkas
  /// - 3: Siap Verifikasi
  /// - 4: Terkirim Simulasi
  final int statusSeleksi;

  final DateTime createdAt;

  /// UID pemilik draf dari Firebase Auth. Bersifat opsional (`null`) agar
  /// dokumen lama (sebelum Batch 5B) tetap dapat dibaca tanpa error.
  final String? userId;

  /// Catatan verifikasi opsional dari Admin / Operator Sekolah (Batch 6B).
  /// Default `null` untuk menjaga kompatibilitas dokumen lama.
  final String? catatanOperator;

  /// Identitas Admin / Operator Sekolah yang terakhir memvalidasi draf
  /// (nama atau UID). Default `null` untuk kompatibilitas dokumen lama.
  final String? validatedBy;

  /// Bernilai `true` apabila draf memiliki catatan non-kosong dari Operator.
  bool get hasCatatanOperator =>
      catatanOperator != null && catatanOperator!.trim().isNotEmpty;

  /// Label status seleksi yang mudah dibaca untuk ditampilkan di UI.
  String get statusSeleksiLabel =>
      PpdbConstants.getLabelStatusSeleksi(statusSeleksi);

  /// Membuat [RegistrationDraftModel] dari [DocumentSnapshot] Cloud Firestore.
  factory RegistrationDraftModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    return RegistrationDraftModel.fromMap(data, documentId: doc.id);
  }

  /// Membuat [RegistrationDraftModel] dari [Map] key-value dengan fallback [documentId].
  factory RegistrationDraftModel.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final String rawId = (map['idRegistrasi'] as String?)?.trim() ?? '';
    final String resolvedId = rawId.isNotEmpty ? rawId : (documentId ?? '');

    final int parsedStatus = _parseInt(
      map['statusSeleksi'],
      fallback: PpdbConstants.statusDrafTersimpan,
    ).clamp(
      PpdbConstants.statusDrafTersimpan,
      PpdbConstants.statusTerkirimSimulasi,
    );

    final String rawUserId = (map['userId'] as String?)?.trim() ?? '';
    final String? resolvedUserId = rawUserId.isNotEmpty ? rawUserId : null;

    final String rawCatatan =
        (map['catatanOperator'] as String?)?.trim() ?? '';
    final String? resolvedCatatan = rawCatatan.isNotEmpty ? rawCatatan : null;

    final String rawValidatedBy =
        (map['validatedBy'] as String?)?.trim() ?? '';
    final String? resolvedValidatedBy =
        rawValidatedBy.isNotEmpty ? rawValidatedBy : null;

    return RegistrationDraftModel(
      idRegistrasi: resolvedId,
      idSchool: (map['idSchool'] as String?) ?? '',
      namaSekolah: (map['namaSekolah'] as String?) ?? '',
      namaSiswa: (map['namaSiswa'] as String?) ?? '',
      nisn: (map['nisn'] as String?) ?? '',
      jalurPilihan: (map['jalurPilihan'] as String?) ?? '',
      rataRataRapor: _parseDouble(map['rataRataRapor']),
      jarakMeter: _parseDouble(map['jarakMeter']),
      statusSeleksi: parsedStatus,
      createdAt: _parseDateTime(map['createdAt']),
      userId: resolvedUserId,
      catatanOperator: resolvedCatatan,
      validatedBy: resolvedValidatedBy,
    );
  }

  /// Mengonversi [RegistrationDraftModel] ke [Map] untuk disimpan ke Cloud Firestore.
  Map<String, dynamic> toMap() {
    final String trimmedUserId = userId?.trim() ?? '';
    final String trimmedCatatan = catatanOperator?.trim() ?? '';
    final String trimmedValidatedBy = validatedBy?.trim() ?? '';
    return <String, dynamic>{
      'idRegistrasi': idRegistrasi,
      'idSchool': idSchool,
      'namaSekolah': namaSekolah,
      'namaSiswa': namaSiswa,
      'nisn': nisn,
      'jalurPilihan': jalurPilihan,
      'rataRataRapor': rataRataRapor,
      'jarakMeter': jarakMeter,
      'statusSeleksi': statusSeleksi,
      'createdAt': Timestamp.fromDate(createdAt),
      if (trimmedUserId.isNotEmpty) 'userId': trimmedUserId,
      if (trimmedCatatan.isNotEmpty) 'catatanOperator': trimmedCatatan,
      if (trimmedValidatedBy.isNotEmpty) 'validatedBy': trimmedValidatedBy,
    };
  }

  /// Membuat salinan [RegistrationDraftModel] dengan beberapa properti yang diperbarui.
  RegistrationDraftModel copyWith({
    String? idRegistrasi,
    String? idSchool,
    String? namaSekolah,
    String? namaSiswa,
    String? nisn,
    String? jalurPilihan,
    double? rataRataRapor,
    double? jarakMeter,
    int? statusSeleksi,
    DateTime? createdAt,
    String? userId,
    String? catatanOperator,
    bool clearCatatanOperator = false,
    String? validatedBy,
    bool clearValidatedBy = false,
  }) {
    return RegistrationDraftModel(
      idRegistrasi: idRegistrasi ?? this.idRegistrasi,
      idSchool: idSchool ?? this.idSchool,
      namaSekolah: namaSekolah ?? this.namaSekolah,
      namaSiswa: namaSiswa ?? this.namaSiswa,
      nisn: nisn ?? this.nisn,
      jalurPilihan: jalurPilihan ?? this.jalurPilihan,
      rataRataRapor: rataRataRapor ?? this.rataRataRapor,
      jarakMeter: jarakMeter ?? this.jarakMeter,
      statusSeleksi: statusSeleksi ?? this.statusSeleksi,
      createdAt: createdAt ?? this.createdAt,
      userId: userId ?? this.userId,
      catatanOperator: clearCatatanOperator
          ? null
          : (catatanOperator ?? this.catatanOperator),
      validatedBy: clearValidatedBy
          ? null
          : (validatedBy ?? this.validatedBy),
    );
  }

  static double _parseDouble(Object? value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0.0;
    return 0.0;
  }

  static int _parseInt(Object? value, {required int fallback}) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? fallback;
    return fallback;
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
    return other is RegistrationDraftModel &&
        other.idRegistrasi == idRegistrasi &&
        other.idSchool == idSchool &&
        other.namaSekolah == namaSekolah &&
        other.namaSiswa == namaSiswa &&
        other.nisn == nisn &&
        other.jalurPilihan == jalurPilihan &&
        other.rataRataRapor == rataRataRapor &&
        other.jarakMeter == jarakMeter &&
        other.statusSeleksi == statusSeleksi &&
        other.createdAt == createdAt &&
        other.userId == userId &&
        other.catatanOperator == catatanOperator &&
        other.validatedBy == validatedBy;
  }

  @override
  int get hashCode => Object.hash(
        idRegistrasi,
        idSchool,
        namaSekolah,
        namaSiswa,
        nisn,
        jalurPilihan,
        rataRataRapor,
        jarakMeter,
        statusSeleksi,
        createdAt,
        userId,
        catatanOperator,
        validatedBy,
      );

  @override
  String toString() {
    return 'RegistrationDraftModel(idRegistrasi: $idRegistrasi, '
        'userId: $userId, namaSiswa: $namaSiswa, namaSekolah: $namaSekolah, '
        'jalurPilihan: $jalurPilihan, statusSeleksi: $statusSeleksi, '
        'catatanOperator: $catatanOperator, validatedBy: $validatedBy)';
  }
}
