import 'dart:async';

import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/registration_draft_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:flutter/foundation.dart';

/// State provider untuk mengelola daftar draf simulasi pendaftaran PPDB Sandbox
/// (`RegistrationDraftModel`) yang terhubung ke [FirestoreService] dengan
/// isolasi data per akun (`userId`) dan mode pantau untuk Admin / Operator.
class SandboxProvider extends ChangeNotifier {
  SandboxProvider({
    FirestoreService? firestoreService,
    AppUserModel? initialUser,
  }) : _firestoreService = firestoreService ?? FirestoreService() {
    if (initialUser != null) {
      _isBoundToAuth = true;
      _activeUser = initialUser;
      _syncedUserKey = _buildUserKey(initialUser);
    }
  }

  static const String _guestBlockedMessage =
      'Simulasi pendaftaran & penyimpanan berkas Cloud memerlukan akun '
      'Orang Tua / Wali atau Calon Siswa.';

  static const String _adminOnlyMessage =
      'Hanya akun Admin / Operator Sekolah yang berhak memvalidasi draf PPDB.';

  final FirestoreService _firestoreService;

  final List<RegistrationDraftModel> _drafts = <RegistrationDraftModel>[];
  AppUserModel? _activeUser;
  String? _syncedUserKey;
  bool _isBoundToAuth = false;
  bool _hasLoadedOnce = false;
  bool _isLoading = false;
  bool _isSaving = false;
  bool _isDisposed = false;
  int _loadSequence = 0;
  String? _errorMessage;

  /// Pengguna aktif yang sedang tersinkronisasi dengan [SandboxProvider].
  AppUserModel? get activeUser => _activeUser;

  /// Bernilai `true` apabila pengguna aktif berstatus Tamu.
  bool get isGuestMode => _activeUser?.isGuest ?? false;

  /// Bernilai `true` apabila pengguna aktif berstatus Admin / Operator.
  bool get isAdminMode => _activeUser?.isAdmin ?? false;

  /// Bernilai `true` bila daftar draf sudah pernah dimuat untuk pengguna aktif.
  bool get hasLoadedOnce => _hasLoadedOnce;

  /// Seluruh daftar draf pendaftaran simulasi, terurut dari yang terbaru.
  List<RegistrationDraftModel> get drafts =>
      List<RegistrationDraftModel>.unmodifiable(_drafts);

  /// Jumlah total draf simulasi yang tersimpan.
  int get totalDrafts => _drafts.length;

  /// Menandakan proses pembacaan daftar draf sedang berlangsung.
  bool get isLoading => _isLoading;

  /// Menandakan proses tambah, ubah, atau hapus draf sedang berlangsung.
  bool get isSaving => _isSaving;

  /// Pesan galat terakhir apabila operasi CRUD gagal.
  String? get errorMessage => _errorMessage;

  /// Bernilai `true` apabila penyimpanan menggunakan mode fallback in-memory.
  bool get isUsingLocalFallback => _firestoreService.isUsingLocalFallback;

  /// Bernilai `true` apabila penyimpanan aktif terhubung ke Cloud Firestore.
  bool get isCloudConnected => _firestoreService.isCloudConnected;

  /// Mengembalikan `projectId` Firebase aktif jika terhubung ke Cloud.
  String? get firebaseProjectId => _firestoreService.firebaseProjectId;

  static String? _buildUserKey(AppUserModel? user) {
    if (user == null) return null;
    return '${user.uid}::${user.role}';
  }

  /// Menyinkronkan [SandboxProvider] setiap kali `AuthProvider.currentUser`
  /// berubah (misalnya saat login, logout, atau berganti akun Siswa ke Admin).
  ///
  /// Perubahan bookmark saja tidak memicu muat ulang karena hanya membandingkan
  /// `uid` dan `role`.
  void syncWithAuthUser(
    AppUserModel? user, {
    bool scheduleAsync = true,
  }) {
    if (_isDisposed) return;

    final String? nextKey = _buildUserKey(user);
    final bool wasBound = _isBoundToAuth;
    _isBoundToAuth = true;

    if (wasBound && _syncedUserKey == nextKey) {
      _activeUser = user;
      return;
    }

    _syncedUserKey = nextKey;
    _activeUser = user;
    _loadSequence += 1;
    final bool hadData = _drafts.isNotEmpty || _errorMessage != null;
    _drafts.clear();
    _errorMessage = null;

    if (user == null || user.isGuest) {
      _isLoading = false;
      _hasLoadedOnce = true;
      if (hadData) {
        if (scheduleAsync) {
          scheduleMicrotask(_notifySafely);
        } else {
          _notifySafely();
        }
      }
      return;
    }

    _isLoading = true;
    _hasLoadedOnce = false;
    final int scheduledToken = _loadSequence;
    if (scheduleAsync) {
      scheduleMicrotask(() {
        if (_isDisposed || _loadSequence != scheduledToken) return;
        unawaited(loadDrafts());
      });
    } else {
      unawaited(loadDrafts());
    }
  }

  /// Memfilter daftar draf berdasarkan tahapan [statusSeleksi] (1–4).
  List<RegistrationDraftModel> draftsByStatus(int statusSeleksi) {
    return List<RegistrationDraftModel>.unmodifiable(
      _drafts.where(
        (RegistrationDraftModel draft) => draft.statusSeleksi == statusSeleksi,
      ),
    );
  }

  /// Mencari draf pendaftaran berdasarkan [idRegistrasi].
  RegistrationDraftModel? getDraftById(String idRegistrasi) {
    for (final RegistrationDraftModel draft in _drafts) {
      if (draft.idRegistrasi == idRegistrasi) return draft;
    }
    return null;
  }

  /// Memuat ulang daftar draf pendaftaran dari [FirestoreService] sesuai peran:
  /// - `orang_tua` / `siswa`: hanya draf dengan `userId == currentUser.uid`
  ///   (diurutkan `createdAt` menurun di sisi Dart).
  /// - `admin`: seluruh dokumen pada koleksi `ppdb_registrations`.
  /// - `tamu` / belum login (saat terikat auth): daftar kosong.
  Future<void> loadDrafts() async {
    if (_isDisposed) return;

    final int requestToken = ++_loadSequence;
    final AppUserModel? user = _activeUser;

    if (_isBoundToAuth && (user == null || user.isGuest)) {
      _drafts.clear();
      _errorMessage = null;
      _isLoading = false;
      _hasLoadedOnce = true;
      _notifySafely();
      return;
    }

    final String? filterUserId =
        (user != null && !user.isAdmin) ? user.uid : null;

    _isLoading = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final List<RegistrationDraftModel> loaded = await _firestoreService
          .getRegistrationDrafts(userId: filterUserId);
      if (_isDisposed || requestToken != _loadSequence) return;
      _drafts
        ..clear()
        ..addAll(loaded);
      _sortDraftsNewestFirst();
      _hasLoadedOnce = true;
    } catch (error) {
      if (_isDisposed || requestToken != _loadSequence) return;
      _errorMessage = 'Gagal memuat daftar draf simulasi: $error';
    } finally {
      if (!_isDisposed && requestToken == _loadSequence) {
        _isLoading = false;
        _notifySafely();
      }
    }
  }

  /// Menambahkan draf pendaftaran baru dari objek [RegistrationDraftModel]
  /// ke [FirestoreService] dan memperbarui state lokal.
  Future<RegistrationDraftModel?> addDraft(RegistrationDraftModel draft) async {
    if (_isBoundToAuth && (_activeUser == null || _activeUser!.isGuest)) {
      _errorMessage = _guestBlockedMessage;
      _notifySafely();
      return null;
    }

    final AppUserModel? user = _activeUser;
    final String? resolvedUserId;
    if (user == null) {
      resolvedUserId = draft.userId;
    } else if (user.isAdmin) {
      resolvedUserId = (draft.userId?.trim().isNotEmpty == true)
          ? draft.userId!.trim()
          : user.uid;
    } else {
      resolvedUserId = user.uid;
    }

    final RegistrationDraftModel preparedDraft =
        draft.copyWith(userId: resolvedUserId);

    _isSaving = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final RegistrationDraftModel created =
          await _firestoreService.createRegistrationDraft(preparedDraft);
      if (_isDisposed) return created;
      _drafts.removeWhere(
        (RegistrationDraftModel item) =>
            item.idRegistrasi == created.idRegistrasi,
      );
      _drafts.insert(0, created);
      _sortDraftsNewestFirst();
      _hasLoadedOnce = true;
      return created;
    } catch (error) {
      _errorMessage = 'Gagal menyimpan draf pendaftaran: $error';
      return null;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  /// Helper praktis untuk membuat dan menyimpan draf simulasi baru langsung
  /// dari input formulir beserta objek [SchoolModel] tujuan.
  Future<RegistrationDraftModel?> createDraft({
    required SchoolModel school,
    required String namaSiswa,
    required String nisn,
    required String jalurPilihan,
    required double rataRataRapor,
    required double jarakMeter,
    int statusSeleksi = PpdbConstants.statusDrafTersimpan,
    String? userId,
  }) {
    final int clampedStatus = statusSeleksi.clamp(
      PpdbConstants.statusDrafTersimpan,
      PpdbConstants.statusTerkirimSimulasi,
    );

    final RegistrationDraftModel newDraft = RegistrationDraftModel(
      idRegistrasi: '',
      idSchool: school.idSchool,
      namaSekolah: school.namaSekolah,
      namaSiswa: namaSiswa.trim(),
      nisn: nisn.trim(),
      jalurPilihan: jalurPilihan,
      rataRataRapor: rataRataRapor,
      jarakMeter: jarakMeter,
      statusSeleksi: clampedStatus,
      createdAt: DateTime.now(),
      userId: userId ?? _activeUser?.uid,
    );

    return addDraft(newDraft);
  }

  /// Memperbarui data draf simulasi yang sudah ada di [FirestoreService].
  Future<RegistrationDraftModel?> updateDraft(
    RegistrationDraftModel updatedDraft,
  ) async {
    if (_isBoundToAuth && (_activeUser == null || _activeUser!.isGuest)) {
      _errorMessage = _guestBlockedMessage;
      _notifySafely();
      return null;
    }

    final AppUserModel? user = _activeUser;
    final RegistrationDraftModel preparedDraft =
        (user != null && !user.isAdmin && (updatedDraft.userId == null))
            ? updatedDraft.copyWith(userId: user.uid)
            : updatedDraft;

    _isSaving = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final RegistrationDraftModel saved =
          await _firestoreService.updateRegistrationDraft(preparedDraft);
      if (_isDisposed) return saved;
      final int index = _drafts.indexWhere(
        (RegistrationDraftModel item) =>
            item.idRegistrasi == saved.idRegistrasi,
      );
      if (index >= 0) {
        _drafts[index] = saved;
      } else {
        _drafts.insert(0, saved);
      }
      _sortDraftsNewestFirst();
      return saved;
    } catch (error) {
      _errorMessage = 'Gagal memperbarui draf pendaftaran: $error';
      return null;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  /// Mengubah tahapan [statusSeleksi] (1–4) untuk draf dengan [idRegistrasi].
  Future<RegistrationDraftModel?> updateDraftStatus({
    required String idRegistrasi,
    required int statusSeleksi,
  }) async {
    if (_isBoundToAuth && (_activeUser == null || _activeUser!.isGuest)) {
      _errorMessage = _guestBlockedMessage;
      _notifySafely();
      return null;
    }

    _isSaving = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final RegistrationDraftModel? updated =
          await _firestoreService.updateRegistrationStatus(
        idRegistrasi: idRegistrasi,
        statusSeleksi: statusSeleksi,
      );

      if (!_isDisposed && updated != null) {
        final int index = _drafts.indexWhere(
          (RegistrationDraftModel item) =>
              item.idRegistrasi == updated.idRegistrasi,
        );
        if (index >= 0) {
          _drafts[index] = updated;
        }
      }
      return updated;
    } catch (error) {
      _errorMessage = 'Gagal memperbarui status draf simulasi: $error';
      return null;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  /// Menaikkan tahapan `statusSeleksi` sebanyak 1 langkah (maksimal tahap 4:
  /// Terkirim Simulasi) untuk draf dengan [idRegistrasi].
  Future<RegistrationDraftModel?> advanceDraftStatus(String idRegistrasi) async {
    final RegistrationDraftModel? current = getDraftById(idRegistrasi);
    if (current == null) return null;

    final int nextStatus = (current.statusSeleksi + 1).clamp(
      PpdbConstants.statusDrafTersimpan,
      PpdbConstants.statusTerkirimSimulasi,
    );
    if (nextStatus == current.statusSeleksi) return current;

    return updateDraftStatus(
      idRegistrasi: idRegistrasi,
      statusSeleksi: nextStatus,
    );
  }

  /// Memvalidasi draf pendaftaran pendaftar oleh Admin / Operator Sekolah:
  /// mengubah tahapan [statusSeleksi] (1–4) serta menyimpan [catatanOperator]
  /// dan [validatedBy] secara real-time.
  Future<RegistrationDraftModel?> validateDraftByAdmin({
    required String idRegistrasi,
    required int statusSeleksi,
    String? catatanOperator,
    String? validatedBy,
  }) async {
    if (_isBoundToAuth && (_activeUser == null || !_activeUser!.isAdmin)) {
      _errorMessage = _adminOnlyMessage;
      _notifySafely();
      return null;
    }

    final String resolvedValidator = (validatedBy?.trim().isNotEmpty == true)
        ? validatedBy!.trim()
        : (_activeUser?.nama.trim().isNotEmpty == true
            ? _activeUser!.nama.trim()
            : (_activeUser?.email.trim().isNotEmpty == true
                ? _activeUser!.email.trim()
                : (_activeUser?.uid ?? '')));

    _isSaving = true;
    _errorMessage = null;
    _notifySafely();

    try {
      final RegistrationDraftModel? updated =
          await _firestoreService.validateDraftByAdmin(
        idRegistrasi: idRegistrasi,
        statusSeleksi: statusSeleksi,
        catatanOperator: catatanOperator,
        validatedBy: resolvedValidator.isNotEmpty ? resolvedValidator : null,
      );

      if (!_isDisposed && updated != null) {
        final int index = _drafts.indexWhere(
          (RegistrationDraftModel item) =>
              item.idRegistrasi == updated.idRegistrasi,
        );
        if (index >= 0) {
          _drafts[index] = updated;
        } else {
          _drafts.insert(0, updated);
          _sortDraftsNewestFirst();
        }
      }
      return updated;
    } catch (error) {
      _errorMessage = 'Gagal memvalidasi draf pendaftaran: $error';
      return null;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  /// Menghapus draf simulasi dengan [idRegistrasi] dari [FirestoreService]
  /// dan daftar lokal.
  Future<bool> deleteDraft(String idRegistrasi) async {
    if (_isBoundToAuth && (_activeUser == null || _activeUser!.isGuest)) {
      _errorMessage = _guestBlockedMessage;
      _notifySafely();
      return false;
    }

    _isSaving = true;
    _errorMessage = null;
    _notifySafely();

    try {
      await _firestoreService.deleteRegistrationDraft(idRegistrasi);
      if (!_isDisposed) {
        _drafts.removeWhere(
          (RegistrationDraftModel item) => item.idRegistrasi == idRegistrasi,
        );
      }
      return true;
    } catch (error) {
      _errorMessage = 'Gagal menghapus draf pendaftaran: $error';
      return false;
    } finally {
      _isSaving = false;
      _notifySafely();
    }
  }

  /// Menghapus pesan galat terakhir pada state provider.
  void clearError() {
    if (_errorMessage == null) return;
    _errorMessage = null;
    _notifySafely();
  }

  void _sortDraftsNewestFirst() {
    _drafts.sort(
      (RegistrationDraftModel a, RegistrationDraftModel b) =>
          b.createdAt.compareTo(a.createdAt),
    );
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
