import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Model data ulasan & rating sekolah untuk koleksi Firestore `school_reviews`.
///
/// Menggunakan ID dokumen deterministik `'${idSchool}_$userId'` agar setiap
/// akun terdaftar maksimal memiliki 1 ulasan per sekolah dan dapat mengeditnya
/// kembali tanpa menimbulkan spam.
class SchoolReviewModel {
  const SchoolReviewModel({
    required this.idReview,
    required this.idSchool,
    required this.userId,
    required this.authorName,
    this.authorPhotoUrl = '',
    required this.authorRole,
    required this.reviewerStatus,
    this.authorLevel = defaultAuthorLevel,
    this.authorBadgeTitle = defaultBadgeTitle,
    required this.rating,
    required this.komentar,
    required this.createdAt,
    required this.updatedAt,
  }) : assert(
          rating >= minRating && rating <= maxRating,
          'rating harus bernilai antara 1 hingga 5.',
        );

  static const int minRating = 1;
  static const int maxRating = 5;
  static const int minCommentLength = 3;
  static const int maxCommentLength = 500;

  static const int defaultAuthorLevel = 1;
  static const String defaultBadgeTitle = 'Penjelajah Baru';

  static const String statusCalonSiswa = 'Calon Siswa';
  static const String statusOrangTua = 'Orang Tua / Wali';
  static const String statusSiswaAlumni = 'Siswa / Alumni';
  static const String statusOperatorSekolah = 'Operator Sekolah';

  /// Seluruh pilihan status pengulas yang valid.
  static const List<String> validReviewerStatuses = <String>[
    statusCalonSiswa,
    statusOrangTua,
    statusSiswaAlumni,
    statusOperatorSekolah,
  ];

  /// Pilihan status pengulas ramah awam untuk akun pendaftar umum.
  static const List<String> publicReviewerStatuses = <String>[
    statusCalonSiswa,
    statusOrangTua,
    statusSiswaAlumni,
  ];

  /// ID dokumen deterministik (`'${idSchool}_$userId'`).
  final String idReview;

  final String idSchool;
  final String userId;
  final String authorName;
  final String authorPhotoUrl;

  /// Peran akun penulis: `'siswa'`, `'orang_tua'`, atau `'admin'`.
  final String authorRole;

  /// Status pengulas ramah awam (`'Calon Siswa'`, `'Orang Tua / Wali'`,
  /// `'Siswa / Alumni'`, atau `'Operator Sekolah'`).
  final String reviewerStatus;

  /// Snapshot tingkat level penulis saat ulasan disimpan (`1`–`5`).
  final int authorLevel;

  /// Snapshot judul lencana penulis saat ulasan disimpan.
  final String authorBadgeTitle;

  /// Nilai bintang `1` s.d. `5`.
  final int rating;

  /// Teks komentar ulasan (`3`–`500` karakter setelah trim).
  final String komentar;

  final DateTime createdAt;
  final DateTime updatedAt;

  /// Membentuk ID ulasan deterministik `'${idSchool}_$userId'`.
  static String buildReviewId(String idSchool, String userId) {
    return '${idSchool.trim()}_${userId.trim()}';
  }

  /// Menyarankan label `reviewerStatus` bawaan sesuai peran akun [role].
  static String defaultReviewerStatusForRole(String role) {
    switch (role.trim().toLowerCase()) {
      case AppUserModel.roleOrangTua:
        return statusOrangTua;
      case AppUserModel.roleAdmin:
        return statusOperatorSekolah;
      case AppUserModel.roleSiswa:
      default:
        return statusCalonSiswa;
    }
  }

  /// Menormalisasi nilai [rawStatus] agar selalu berada pada daftar valid.
  static String normalizeReviewerStatus(
    String? rawStatus, {
    String fallbackRole = AppUserModel.roleSiswa,
  }) {
    final String trimmed = (rawStatus ?? '').trim();
    for (final String option in validReviewerStatuses) {
      if (option.toLowerCase() == trimmed.toLowerCase()) {
        return option;
      }
    }
    return defaultReviewerStatusForRole(fallbackRole);
  }

  /// Bernilai `true` apabila ulasan pernah diperbarui setelah dibuat.
  bool get isEdited =>
      updatedAt.difference(createdAt).inSeconds.abs() >= 5 &&
      updatedAt.isAfter(createdAt);

  /// Bernilai `true` apabila penulis memiliki peran Admin / Operator Sekolah.
  bool get isAdminAuthor => authorRole == AppUserModel.roleAdmin;

  /// Membuat [SchoolReviewModel] dari [DocumentSnapshot] Cloud Firestore.
  factory SchoolReviewModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    return SchoolReviewModel.fromMap(data, documentId: doc.id);
  }

  /// Membuat [SchoolReviewModel] dari [Map] key-value secara aman.
  factory SchoolReviewModel.fromMap(
    Map<String, dynamic> map, {
    String? documentId,
  }) {
    final String resolvedSchoolId = (map['idSchool'] as String?)?.trim() ?? '';
    final String resolvedUserId = (map['userId'] as String?)?.trim() ?? '';
    final String rawId = (map['idReview'] as String?)?.trim() ?? '';
    final String resolvedId = rawId.isNotEmpty
        ? rawId
        : ((documentId != null && documentId.trim().isNotEmpty)
            ? documentId.trim()
            : buildReviewId(resolvedSchoolId, resolvedUserId));

    final String resolvedRole = AppUserModel.normalizeRole(
      map['authorRole'] as String?,
      fallback: AppUserModel.roleSiswa,
    );
    final String rawName = (map['authorName'] as String?)?.trim() ?? '';
    final String resolvedName = rawName.isNotEmpty ? rawName : 'Pengguna';

    final String rawBadgeTitle =
        (map['authorBadgeTitle'] as String?)?.trim() ?? '';
    final String resolvedBadgeTitle =
        rawBadgeTitle.isNotEmpty ? rawBadgeTitle : defaultBadgeTitle;

    final int parsedLevel = _parseInt(
      map['authorLevel'],
      fallback: defaultAuthorLevel,
    ).clamp(0, 5);

    final int parsedRating = _parseInt(
      map['rating'],
      fallback: maxRating,
    ).clamp(minRating, maxRating);

    final DateTime parsedCreatedAt = _parseDateTime(map['createdAt']);
    final DateTime parsedUpdatedAt = map['updatedAt'] != null
        ? _parseDateTime(map['updatedAt'], fallback: parsedCreatedAt)
        : parsedCreatedAt;

    return SchoolReviewModel(
      idReview: resolvedId,
      idSchool: resolvedSchoolId,
      userId: resolvedUserId,
      authorName: resolvedName,
      authorPhotoUrl: (map['authorPhotoUrl'] as String?)?.trim() ?? '',
      authorRole: resolvedRole,
      reviewerStatus: normalizeReviewerStatus(
        map['reviewerStatus'] as String?,
        fallbackRole: resolvedRole,
      ),
      authorLevel: parsedLevel,
      authorBadgeTitle: resolvedBadgeTitle,
      rating: parsedRating,
      komentar: (map['komentar'] as String?)?.trim() ?? '',
      createdAt: parsedCreatedAt,
      updatedAt: parsedUpdatedAt,
    );
  }

  /// Mengonversi [SchoolReviewModel] ke [Map] untuk disimpan di Firestore.
  Map<String, dynamic> toMap() {
    final String resolvedId = idReview.trim().isNotEmpty
        ? idReview.trim()
        : buildReviewId(idSchool, userId);
    final String resolvedBadge = authorBadgeTitle.trim().isNotEmpty
        ? authorBadgeTitle.trim()
        : defaultBadgeTitle;

    return <String, dynamic>{
      'idReview': resolvedId,
      'idSchool': idSchool.trim(),
      'userId': userId.trim(),
      'authorName': authorName.trim().isNotEmpty
          ? authorName.trim()
          : 'Pengguna',
      'authorPhotoUrl': authorPhotoUrl.trim(),
      'authorRole': AppUserModel.normalizeRole(authorRole),
      'reviewerStatus': normalizeReviewerStatus(
        reviewerStatus,
        fallbackRole: authorRole,
      ),
      'authorLevel': authorLevel.clamp(0, 5),
      'authorBadgeTitle': resolvedBadge,
      'rating': rating.clamp(minRating, maxRating),
      'komentar': komentar.trim(),
      'createdAt': Timestamp.fromDate(createdAt),
      'updatedAt': Timestamp.fromDate(updatedAt),
    };
  }

  /// Membuat salinan [SchoolReviewModel] dengan field tertentu diperbarui.
  SchoolReviewModel copyWith({
    String? idReview,
    String? idSchool,
    String? userId,
    String? authorName,
    String? authorPhotoUrl,
    String? authorRole,
    String? reviewerStatus,
    int? authorLevel,
    String? authorBadgeTitle,
    int? rating,
    String? komentar,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    final String nextRole = authorRole != null
        ? AppUserModel.normalizeRole(authorRole)
        : this.authorRole;
    return SchoolReviewModel(
      idReview: idReview != null ? idReview.trim() : this.idReview,
      idSchool: idSchool != null ? idSchool.trim() : this.idSchool,
      userId: userId != null ? userId.trim() : this.userId,
      authorName: authorName != null ? authorName.trim() : this.authorName,
      authorPhotoUrl:
          authorPhotoUrl != null ? authorPhotoUrl.trim() : this.authorPhotoUrl,
      authorRole: nextRole,
      reviewerStatus: reviewerStatus != null
          ? normalizeReviewerStatus(reviewerStatus, fallbackRole: nextRole)
          : this.reviewerStatus,
      authorLevel: (authorLevel ?? this.authorLevel).clamp(0, 5),
      authorBadgeTitle: authorBadgeTitle != null
          ? authorBadgeTitle.trim()
          : this.authorBadgeTitle,
      rating: (rating ?? this.rating).clamp(minRating, maxRating),
      komentar: komentar != null ? komentar.trim() : this.komentar,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static int _parseInt(Object? value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) return int.tryParse(value.trim()) ?? fallback;
    return fallback;
  }

  static DateTime _parseDateTime(Object? value, {DateTime? fallback}) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) {
      return DateTime.tryParse(value.trim()) ?? fallback ?? DateTime.now();
    }
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return fallback ?? DateTime.now();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SchoolReviewModel &&
        other.idReview == idReview &&
        other.idSchool == idSchool &&
        other.userId == userId &&
        other.authorName == authorName &&
        other.authorPhotoUrl == authorPhotoUrl &&
        other.authorRole == authorRole &&
        other.reviewerStatus == reviewerStatus &&
        other.authorLevel == authorLevel &&
        other.authorBadgeTitle == authorBadgeTitle &&
        other.rating == rating &&
        other.komentar == komentar &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode => Object.hash(
        idReview,
        idSchool,
        userId,
        authorName,
        authorPhotoUrl,
        authorRole,
        reviewerStatus,
        authorLevel,
        authorBadgeTitle,
        rating,
        komentar,
        createdAt,
        updatedAt,
      );

  @override
  String toString() {
    return 'SchoolReviewModel(idReview: $idReview, idSchool: $idSchool, '
        'userId: $userId, authorName: $authorName, rating: $rating, '
        'authorLevel: $authorLevel)';
  }
}
