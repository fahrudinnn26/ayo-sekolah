import 'package:ayo_sekolah/data/models/school_review_model.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:flutter/foundation.dart';

/// State provider (`ChangeNotifier`) untuk mengelola ulasan & rating sekolah
/// pada koleksi Firestore `school_reviews` lengkap dengan pembaruan lokal
/// real-time, perhitungan rata-rata & distribusi 5★–1★, serta fallback aman
/// untuk mode test / in-memory.
class ReviewProvider extends ChangeNotifier {
  ReviewProvider({
    FirestoreService? firestoreService,
    List<SchoolReviewModel>? initialReviews,
  }) : _firestoreService = firestoreService ?? FirestoreService() {
    if (initialReviews != null && initialReviews.isNotEmpty) {
      _reviews
        ..addAll(initialReviews)
        ..sort(_compareNewestFirst);
      _hasLoadedOnce = true;
    }
  }

  final FirestoreService _firestoreService;
  final List<SchoolReviewModel> _reviews = <SchoolReviewModel>[];

  bool _isLoading = false;
  bool _isSaving = false;
  bool _hasLoadedOnce = false;
  bool _isDisposed = false;
  int _loadSequence = 0;
  String? _errorMessage;

  /// Seluruh daftar ulasan yang telah dimuat, terurut terbaru di depan.
  List<SchoolReviewModel> get allReviews =>
      List<SchoolReviewModel>.unmodifiable(_reviews);

  /// Total seluruh ulasan yang tersimpan pada state provider.
  int get totalReviews => _reviews.length;

  /// Menandakan proses pemuatan ulasan sedang berlangsung.
  bool get isLoading => _isLoading;

  /// Menandakan proses kirim, ubah, atau hapus ulasan sedang berlangsung.
  bool get isSaving => _isSaving;

  /// Bernilai `true` apabila daftar seluruh ulasan sudah pernah dimuat.
  bool get hasLoadedOnce => _hasLoadedOnce;

  /// Pesan galat terakhir apabila operasi ulasan gagal.
  String? get errorMessage => _errorMessage;

  /// Bernilai `true` jika menggunakan penyimpanan in-memory lokal.
  bool get isUsingLocalFallback => _firestoreService.isUsingLocalFallback;

  /// Bernilai `true` jika terhubung ke Cloud Firestore.
  bool get isCloudConnected => _firestoreService.isCloudConnected;

  /// Mengembalikan daftar ulasan untuk sekolah [idSchool] terurut terbaru.
  List<SchoolReviewModel> reviewsForSchool(String idSchool) {
    final String trimmedId = idSchool.trim();
    if (trimmedId.isEmpty) return const <SchoolReviewModel>[];
    final List<SchoolReviewModel> matched = _reviews
        .where((SchoolReviewModel item) => item.idSchool == trimmedId)
        .toList()
      ..sort(_compareNewestFirst);
    return List<SchoolReviewModel>.unmodifiable(matched);
  }

  /// Menghitung nilai rata-rata bintang (`0.0` jika belum ada ulasan).
  double averageRatingForSchool(String idSchool) {
    final String trimmedId = idSchool.trim();
    if (trimmedId.isEmpty) return 0.0;
    int sum = 0;
    int count = 0;
    for (final SchoolReviewModel item in _reviews) {
      if (item.idSchool == trimmedId) {
        sum += item.rating;
        count += 1;
      }
    }
    if (count == 0) return 0.0;
    return sum / count;
  }

  /// Menghitung jumlah ulasan untuk sekolah [idSchool].
  int reviewCountForSchool(String idSchool) {
    final String trimmedId = idSchool.trim();
    if (trimmedId.isEmpty) return 0;
    int count = 0;
    for (final SchoolReviewModel item in _reviews) {
      if (item.idSchool == trimmedId) count += 1;
    }
    return count;
  }

  /// Mengembalikan peta distribusi rating untuk sekolah [idSchool] dari
  /// bintang `5` hingga bintang `1`.
  Map<int, int> ratingDistributionForSchool(String idSchool) {
    final Map<int, int> distribution = <int, int>{
      5: 0,
      4: 0,
      3: 0,
      2: 0,
      1: 0,
    };
    final String trimmedId = idSchool.trim();
    if (trimmedId.isEmpty) return Map<int, int>.unmodifiable(distribution);

    for (final SchoolReviewModel item in _reviews) {
      if (item.idSchool == trimmedId) {
        final int star = item.rating.clamp(
          SchoolReviewModel.minRating,
          SchoolReviewModel.maxRating,
        );
        distribution[star] = (distribution[star] ?? 0) + 1;
      }
    }
    return Map<int, int>.unmodifiable(distribution);
  }

  /// Mengembalikan ulasan milik [userId] pada sekolah [idSchool], atau `null`
  /// apabila belum pernah mengulas.
  SchoolReviewModel? userReviewForSchool(String idSchool, String userId) {
    final String trimmedSchoolId = idSchool.trim();
    final String trimmedUserId = userId.trim();
    if (trimmedSchoolId.isEmpty || trimmedUserId.isEmpty) return null;

    for (final SchoolReviewModel item in _reviews) {
      if (item.idSchool == trimmedSchoolId && item.userId == trimmedUserId) {
        return item;
      }
    }
    return null;
  }

  /// Menghitung total ulasan yang telah ditulis oleh akun [userId] (dipakai
  /// untuk perhitungan XP sistem level pengguna).
  int userReviewCount(String userId) {
    final String trimmedUserId = userId.trim();
    if (trimmedUserId.isEmpty) return 0;
    int count = 0;
    for (final SchoolReviewModel item in _reviews) {
      if (item.userId == trimmedUserId) count += 1;
    }
    return count;
  }

  /// Memuat daftar ulasan dari [FirestoreService].
  ///
  /// Jika [idSchool] diisi, hanya ulasan sekolah tersebut yang dimuat dan
  /// digabungkan ke state lokal tanpa menghapus ulasan sekolah lain. Jika
  /// `null`, seluruh koleksi `school_reviews` dimuat ulang.
  Future<void> loadReviews({String? idSchool}) async {
    if (_isDisposed) return;

    final String trimmedSchoolId = idSchool?.trim() ?? '';
    final int requestToken = ++_loadSequence;

    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      if (trimmedSchoolId.isNotEmpty) {
        final List<SchoolReviewModel> loaded =
            await _firestoreService.fetchReviewsBySchool(trimmedSchoolId);
        if (_isDisposed || requestToken != _loadSequence) return;
        _reviews
          ..removeWhere(
            (SchoolReviewModel item) => item.idSchool == trimmedSchoolId,
          )
          ..addAll(loaded)
          ..sort(_compareNewestFirst);
      } else {
        final List<SchoolReviewModel> loaded =
            await _firestoreService.fetchAllReviews();
        if (_isDisposed || requestToken != _loadSequence) return;
        _reviews
          ..clear()
          ..addAll(loaded)
          ..sort(_compareNewestFirst);
        _hasLoadedOnce = true;
      }
    } catch (error) {
      if (_isDisposed || requestToken != _loadSequence) return;
      _errorMessage = 'Gagal memuat ulasan sekolah: $error';
    } finally {
      if (!_isDisposed && requestToken == _loadSequence) {
        _isLoading = false;
        _notifySafely();
      }
    }
  }

  /// Menyimpan ulasan baru atau memperbarui ulasan yang sudah ada memakai
  /// ID deterministik `'${idSchool}_$userId'`.
  ///
  /// Mengembalikan [SchoolReviewModel] yang tersimpan, atau `null` bila input
  /// tidak valid / penyimpanan gagal.
  Future<SchoolReviewModel?> submitReview(SchoolReviewModel review) async {
    final String trimmedSchoolId = review.idSchool.trim();
    final String trimmedUserId = review.userId.trim();
    final String trimmedComment = review.komentar.trim();

    if (trimmedSchoolId.isEmpty || trimmedUserId.isEmpty) {
      _errorMessage = 'Data sekolah atau akun pengguna tidak lengkap.';
      _notifySafely();
      return null;
    }

    if (trimmedComment.length < SchoolReviewModel.minCommentLength) {
      _errorMessage =
          'Ulasan minimal ${SchoolReviewModel.minCommentLength} karakter.';
      _notifySafely();
      return null;
    }

    if (trimmedComment.length > SchoolReviewModel.maxCommentLength) {
      _errorMessage =
          'Ulasan maksimal ${SchoolReviewModel.maxCommentLength} karakter.';
      _notifySafely();
      return null;
    }

    final String deterministicId = SchoolReviewModel.buildReviewId(
      trimmedSchoolId,
      trimmedUserId,
    );
    final SchoolReviewModel prepared = review.copyWith(
      idReview: deterministicId,
      idSchool: trimmedSchoolId,
      userId: trimmedUserId,
      rating: review.rating.clamp(
        SchoolReviewModel.minRating,
        SchoolReviewModel.maxRating,
      ),
      komentar: trimmedComment,
    );

    _isSaving = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final SchoolReviewModel saved =
          await _firestoreService.saveReview(prepared);
      if (!_isDisposed) {
        _reviews.removeWhere(
          (SchoolReviewModel item) =>
              item.idReview == saved.idReview ||
              (item.idSchool == saved.idSchool && item.userId == saved.userId),
        );
        _reviews
          ..insert(0, saved)
          ..sort(_compareNewestFirst);
      }
      return saved;
    } catch (error) {
      _errorMessage = FirestoreService.isPermissionDeniedError(error)
          ? 'Anda tidak memiliki izin untuk mengirim ulasan ini. Pastikan sudah masuk dengan akun terdaftar.'
          : 'Gagal menyimpan ulasan sekolah: $error';
      return null;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  /// Menghapus ulasan berdasarkan [idReview] dari [FirestoreService] dan
  /// memperbarui state lokal seketika.
  Future<bool> deleteReview(String idReview) async {
    final String trimmedId = idReview.trim();
    if (trimmedId.isEmpty) return false;

    _isSaving = true;
    _errorMessage = null;
    _notifySafely();

    try {
      await _firestoreService.deleteReview(trimmedId);
      if (!_isDisposed) {
        _reviews.removeWhere(
          (SchoolReviewModel item) => item.idReview == trimmedId,
        );
      }
      return true;
    } catch (error) {
      _errorMessage = FirestoreService.isPermissionDeniedError(error)
          ? 'Anda tidak memiliki izin untuk menghapus ulasan ini.'
          : 'Gagal menghapus ulasan sekolah: $error';
      return false;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  /// Menghapus pesan galat terakhir pada provider.
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _notifySafely();
  }

  static int _compareNewestFirst(SchoolReviewModel a, SchoolReviewModel b) {
    final int byUpdated = b.updatedAt.compareTo(a.updatedAt);
    if (byUpdated != 0) return byUpdated;
    return b.createdAt.compareTo(a.createdAt);
  }

  void _notifySafely() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
