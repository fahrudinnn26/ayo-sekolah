import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/data/models/registration_draft_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/seed/lampung_schools_data.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Ringkasan hasil sinkronisasi dataset **24 sekolah negeri se-Provinsi
/// Lampung (v2)** ke koleksi `schools`.
class SchoolSyncResult {
  const SchoolSyncResult({
    required this.syncedSeedCount,
    required this.totalSchoolCount,
    required this.alreadyUpToDate,
    this.skippedPermissionDenied = false,
  });

  /// Jumlah sekolah dataset v2 yang tersinkron atau terverifikasi.
  final int syncedSeedCount;

  /// Total dokumen sekolah yang tersedia pada koleksi `schools`.
  final int totalSchoolCount;

  /// Bernilai `true` apabila seluruh dokumen v2 sudah lengkap & termigrasi.
  final bool alreadyUpToDate;

  /// Bernilai `true` apabila sinkronisasi otomatis dilewati karena ditolak
  /// Firestore Security Rules (`permission-denied`, misal akun non-Admin).
  final bool skippedPermissionDenied;
}

/// Layanan akses data Cloud Firestore untuk koleksi `schools` dan
/// `ppdb_registrations`, dilengkapi mode fallback lokal (in-memory) yang aman
/// apabila `Firebase.apps.isEmpty`.
class FirestoreService {
  FirestoreService({
    FirebaseFirestore? firestore,
    this.forceLocalFallback = false,
  }) : _injectedFirestore = firestore;

  static const String schoolsCollection = 'schools';
  static const String registrationsCollection = 'ppdb_registrations';

  /// Batas pembacaan dokumen per query kabupaten agar hemat kuota Firestore.
  static const int kabupatenQueryLimit = 50;

  /// Batas pembacaan dokumen untuk tampilan seluruh Provinsi Lampung.
  static const int allLampungQueryLimit = 100;

  final FirebaseFirestore? _injectedFirestore;

  /// Jika `true`, seluruh operasi dipaksa menggunakan penyimpanan lokal
  /// in-memory meskipun Firebase sudah diinisialisasi.
  final bool forceLocalFallback;

  // Penyimpanan in-memory lokal saat Firebase belum terkonfigurasi.
  final List<SchoolModel> _localSchools = <SchoolModel>[];
  final Set<String> _deletedLocalSchoolIds = <String>{};
  final List<RegistrationDraftModel> _localRegistrations =
      <RegistrationDraftModel>[];
  bool _localSchoolsSeeded = false;
  int _localIdCounter = 0;
  Future<void>? _pendingCloudSeed;
  SchoolSyncResult? _lastSyncResult;

  /// Ringkasan hasil eksekusi [syncLampungSchoolsV2] terakhir, atau `null`
  /// apabila belum pernah dijalankan pada sesi ini.
  SchoolSyncResult? get lastSyncResult => _lastSyncResult;

  /// Bernilai `true` apabila [error] merupakan penolakan izin Firestore
  /// (`permission-denied`).
  static bool isPermissionDeniedError(Object error) {
    return error is FirebaseException && error.code == 'permission-denied';
  }

  /// Bernilai `true` jika layanan sedang berjalan pada mode fallback lokal
  /// (misalnya saat `Firebase.apps.isEmpty` atau `forceLocalFallback` aktif).
  bool get isUsingLocalFallback {
    if (forceLocalFallback) return true;
    if (_injectedFirestore != null) return false;
    try {
      return Firebase.apps.isEmpty;
    } catch (_) {
      return true;
    }
  }

  /// Bernilai `true` apabila layanan aktif terhubung ke Cloud Firestore
  /// (bukan mode fallback lokal in-memory).
  bool get isCloudConnected => !isUsingLocalFallback;

  /// Mengembalikan `projectId` Firebase aktif jika tersedia.
  String? get firebaseProjectId {
    if (isUsingLocalFallback) return null;
    try {
      if (Firebase.apps.isEmpty) return null;
      return Firebase.app().options.projectId;
    } catch (_) {
      return null;
    }
  }

  FirebaseFirestore? get _db {
    if (isUsingLocalFallback) return null;
    return _injectedFirestore ?? FirebaseFirestore.instance;
  }

  // ===========================================================================
  // KOLEKSI `schools`
  // ===========================================================================

  /// Menyinkronkan dataset **24 sekolah negeri se-Provinsi Lampung (v2)** ke
  /// koleksi `schools` secara aman tanpa menghapus data tambahan dari Admin.
  ///
  /// Sinkronisasi dijalankan apabila jumlah dokumen `< 24`, ada dokumen seed
  /// yang belum tersedia, atau dokumen lama belum memiliki field `kabupaten` /
  /// `fotoUtama`. Penulisan memakai `SetOptions(merge: true)` dan tetap
  /// mempertahankan foto Cloudinary terverifikasi yang sudah diunggah Admin.
  ///
  /// Apabila Firestore Security Rules menolak penulisan (`permission-denied`,
  /// misalnya saat pengguna non-Admin/Tamu membuka aplikasi), galat akan
  /// ditangkap bersih tanpa crash ketika [rethrowPermissionDenied] bernilai
  /// `false` (default). Setel ke `true` saat dipicu eksplisit dari Dashboard
  /// Admin agar pesan umpan balik dapat ditampilkan.
  Future<void> syncLampungSchoolsV2({
    bool rethrowPermissionDenied = false,
  }) async {
    final FirebaseFirestore? db = _db;
    if (db == null) {
      _lastSyncResult = _syncLampungSchoolsLocal();
      return;
    }

    if (_pendingCloudSeed != null) {
      await _pendingCloudSeed!;
      if (!rethrowPermissionDenied ||
          _lastSyncResult?.skippedPermissionDenied != true) {
        return;
      }
    }

    final Future<void> syncTask = _syncLampungSchoolsV2ToCloud(
      db,
      rethrowPermissionDenied: rethrowPermissionDenied,
    );
    _pendingCloudSeed = syncTask;
    try {
      await syncTask;
    } finally {
      if (identical(_pendingCloudSeed, syncTask)) {
        _pendingCloudSeed = null;
      }
    }
  }

  SchoolSyncResult _syncLampungSchoolsLocal() {
    final Map<String, int> indexById = <String, int>{};
    for (int i = 0; i < _localSchools.length; i++) {
      indexById[_localSchools[i].idSchool] = i;
    }

    final int activeSeedCount = lampungSchoolsData
        .where(
          (SchoolModel seed) => !_deletedLocalSchoolIds.contains(seed.idSchool),
        )
        .length;
    final bool needsSync = !_localSchoolsSeeded ||
        _localSchools.length < activeSeedCount ||
        _localSchools.any(
          (SchoolModel item) =>
              item.kabupaten.trim().isEmpty || item.fotoUtama.trim().isEmpty,
        );

    if (!needsSync) {
      return SchoolSyncResult(
        syncedSeedCount: activeSeedCount,
        totalSchoolCount: _localSchools.length,
        alreadyUpToDate: true,
      );
    }

    for (final SchoolModel seedSchool in lampungSchoolsData) {
      if (_deletedLocalSchoolIds.contains(seedSchool.idSchool)) continue;
      final int? existingIdx = indexById[seedSchool.idSchool];
      if (existingIdx == null) {
        _localSchools.add(seedSchool);
      } else {
        final SchoolModel existing = _localSchools[existingIdx];
        final bool keepVerifiedPhoto = existing.isPhotoVerified ||
            SchoolModel.isCloudinaryPhotoUrl(existing.fotoUtama);
        _localSchools[existingIdx] = seedSchool.copyWith(
          fotoUtama: keepVerifiedPhoto ? existing.fotoUtama : seedSchool.fotoUtama,
          isPhotoVerified: keepVerifiedPhoto ? true : seedSchool.isPhotoVerified,
          galeriFasilitas:
              keepVerifiedPhoto && existing.galeriFasilitas.isNotEmpty
                  ? existing.galeriFasilitas
                  : seedSchool.galeriFasilitas,
        );
      }
    }
    _localSchoolsSeeded = true;
    return SchoolSyncResult(
      syncedSeedCount: activeSeedCount,
      totalSchoolCount: _localSchools.length,
      alreadyUpToDate: false,
    );
  }

  static bool _docNeedsV2Migration(Map<String, dynamic> data) {
    final Object? rawKabupaten = data['kabupaten'];
    final Object? rawFotoUtama = data['fotoUtama'];
    final bool missingKabupaten =
        rawKabupaten is! String || rawKabupaten.trim().isEmpty;
    final bool missingFotoUtama =
        rawFotoUtama is! String || rawFotoUtama.trim().isEmpty;
    return missingKabupaten || missingFotoUtama;
  }

  Future<void> _syncLampungSchoolsV2ToCloud(
    FirebaseFirestore db, {
    required bool rethrowPermissionDenied,
  }) async {
    try {
      final CollectionReference<Map<String, dynamic>> colRef =
          db.collection(schoolsCollection);
      final QuerySnapshot<Map<String, dynamic>> snapshot =
          await colRef.limit(100).get();

      final Map<String, Map<String, dynamic>> existingById =
          <String, Map<String, dynamic>>{};
      bool hasLegacyDoc = false;

      for (final QueryDocumentSnapshot<Map<String, dynamic>> doc
          in snapshot.docs) {
        final Map<String, dynamic> data = doc.data();
        existingById[doc.id] = data;
        if (_docNeedsV2Migration(data)) {
          hasLegacyDoc = true;
        }
      }

      final bool hasMissingSeedDoc = lampungSchoolsData.any(
        (SchoolModel school) => !existingById.containsKey(school.idSchool),
      );
      final bool needsSync = snapshot.docs.length < lampungSchoolsData.length ||
          hasLegacyDoc ||
          hasMissingSeedDoc;

      if (!needsSync) {
        _lastSyncResult = SchoolSyncResult(
          syncedSeedCount: lampungSchoolsData.length,
          totalSchoolCount: snapshot.docs.length,
          alreadyUpToDate: true,
        );
        debugPrint(
          'Koleksi Firestore "$schoolsCollection" sudah memuat '
          '${snapshot.docs.length} dokumen ter-migrasi v2. Sinkronisasi dilewati.',
        );
        return;
      }

      final WriteBatch batch = db.batch();
      final Set<String> mergedIds = <String>{...existingById.keys};
      for (final SchoolModel school in lampungSchoolsData) {
        mergedIds.add(school.idSchool);
        final Map<String, dynamic>? existingData = existingById[school.idSchool];
        final Map<String, dynamic> payload = school.toMap();

        // Pertahankan dokumentasi foto Cloudinary terverifikasi dari Admin jika ada.
        if (existingData != null) {
          final String existingFoto =
              (existingData['fotoUtama'] as String?)?.trim() ?? '';
          final bool existingVerified = existingData['isPhotoVerified'] == true ||
              SchoolModel.isCloudinaryPhotoUrl(existingFoto);
          if (existingVerified && existingFoto.isNotEmpty) {
            payload['fotoUtama'] = existingFoto;
            payload['isPhotoVerified'] = true;
            final Object? existingGaleri = existingData['galeriFasilitas'];
            if (existingGaleri is List && existingGaleri.isNotEmpty) {
              payload['galeriFasilitas'] = existingGaleri;
            }
          }
        }

        batch.set(
          colRef.doc(school.idSchool),
          payload,
          SetOptions(merge: true),
        );
      }

      await batch.commit();
      _lastSyncResult = SchoolSyncResult(
        syncedSeedCount: lampungSchoolsData.length,
        totalSchoolCount: mergedIds.length,
        alreadyUpToDate: false,
      );
      debugPrint(
        'Sinkronisasi v2 berhasil: ${lampungSchoolsData.length} sekolah negeri '
        'se-Provinsi Lampung diperbarui pada koleksi "$schoolsCollection".',
      );
    } on FirebaseException catch (error) {
      if (error.code == 'permission-denied') {
        _lastSyncResult = const SchoolSyncResult(
          syncedSeedCount: 0,
          totalSchoolCount: 0,
          alreadyUpToDate: false,
          skippedPermissionDenied: true,
        );
        debugPrint(
          'Sinkronisasi v2 koleksi "$schoolsCollection" dilewati '
          '(permission-denied — hanya Admin/Operator yang memiliki akses tulis).',
        );
        if (rethrowPermissionDenied) rethrow;
        return;
      }
      rethrow;
    }
  }

  /// Mengisi/menyinkronkan data awal sekolah secara otomatis.
  /// Dipertahankan untuk kompatibilitas mundur dan kini mendelegasikan ke
  /// [syncLampungSchoolsV2].
  Future<void> seedSampleSchoolsIfEmpty() => syncLampungSchoolsV2();

  /// Mengambil daftar sekolah secara hemat kuota Firestore berdasarkan filter
  /// opsional [kabupaten].
  ///
  /// - Jika [kabupaten] dipilih (bukan `null`, bukan kosong, dan bukan
  ///   `'Semua Lampung'`), query menggunakan
  ///   `.where('kabupaten', isEqualTo: kabupaten).limit(50)` **tanpa**
  ///   `.orderBy(...)` agar bebas error Composite Index.
  /// - Jika `'Semua Lampung'` / `null`, query menggunakan `.limit(100)`.
  /// - Sorting jarak tetap dilakukan di sisi Dart oleh `SchoolProvider`.
  /// - Jika offline, terjadi error jaringan, atau koleksi belum tersinkronisasi,
  ///   otomatis melakukan fallback aman ke [lampungSchoolsData].
  Future<List<SchoolModel>> fetchSchools({
    String? kabupaten,
    bool autoSeed = true,
  }) async {
    final String trimmedKabupaten = kabupaten?.trim() ?? '';
    final bool filterByKabupaten = trimmedKabupaten.isNotEmpty &&
        trimmedKabupaten.toLowerCase() !=
            LampungRegions.semuaLampung.toLowerCase();

    final FirebaseFirestore? db = _db;
    if (db == null) {
      if (autoSeed) {
        _syncLampungSchoolsLocal();
      }
      final Iterable<SchoolModel> source = _localSchoolsSeeded
          ? _localSchools
          : (_localSchools.isNotEmpty ? _localSchools : lampungSchoolsData);
      return _filterLocalSchools(
        source,
        kabupaten: filterByKabupaten ? trimmedKabupaten : null,
      );
    }

    try {
      if (autoSeed) {
        try {
          await syncLampungSchoolsV2();
        } catch (syncError) {
          debugPrint(
            'Sinkronisasi v2 dilewati saat fetchSchools '
            '(offline atau akses non-Admin): $syncError',
          );
        }
      }

      final CollectionReference<Map<String, dynamic>> colRef =
          db.collection(schoolsCollection);
      final QuerySnapshot<Map<String, dynamic>> snapshot = filterByKabupaten
          ? await colRef
              .where('kabupaten', isEqualTo: trimmedKabupaten)
              .limit(kabupatenQueryLimit)
              .get()
          : await colRef.limit(allLampungQueryLimit).get();

      if (snapshot.docs.isEmpty) {
        return _filterLocalSchools(
          lampungSchoolsData,
          kabupaten: filterByKabupaten ? trimmedKabupaten : null,
        );
      }

      final List<SchoolModel> cloudSchools = snapshot.docs
          .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
              SchoolModel.fromFirestore(doc))
          .toList();
      return List<SchoolModel>.unmodifiable(cloudSchools);
    } catch (error) {
      debugPrint(
        'Gagal membaca koleksi "$schoolsCollection" dari Firestore, '
        'menggunakan fallback lampungSchoolsData: $error',
      );
      return _filterLocalSchools(
        lampungSchoolsData,
        kabupaten: filterByKabupaten ? trimmedKabupaten : null,
      );
    }
  }

  List<SchoolModel> _filterLocalSchools(
    Iterable<SchoolModel> source, {
    String? kabupaten,
  }) {
    if (kabupaten == null || kabupaten.isEmpty) {
      return List<SchoolModel>.unmodifiable(
        source.take(allLampungQueryLimit),
      );
    }
    final String normalizedTarget = kabupaten.toLowerCase();
    final Iterable<SchoolModel> matched = source.where(
      (SchoolModel school) =>
          school.kabupaten.trim().toLowerCase() == normalizedTarget,
    );
    return List<SchoolModel>.unmodifiable(matched.take(kabupatenQueryLimit));
  }

  /// Mengambil seluruh daftar sekolah dari koleksi `schools`.
  /// Dipertahankan untuk kompatibilitas mundur dan kini mendelegasikan ke
  /// [fetchSchools].
  Future<List<SchoolModel>> getSchools({bool autoSeed = true}) {
    return fetchSchools(autoSeed: autoSeed);
  }

  /// Mengambil satu sekolah berdasarkan [idSchool], atau `null` jika tidak ada.
  Future<SchoolModel?> getSchoolById(String idSchool) async {
    final String trimmedId = idSchool.trim();
    if (trimmedId.isEmpty) return null;

    final FirebaseFirestore? db = _db;
    if (db == null) {
      for (final SchoolModel school in _localSchools) {
        if (school.idSchool == trimmedId) return school;
      }
      return null;
    }

    final DocumentSnapshot<Map<String, dynamic>> doc =
        await db.collection(schoolsCollection).doc(trimmedId).get();
    if (!doc.exists) return null;
    return SchoolModel.fromFirestore(doc);
  }

  /// Menambahkan atau memperbarui data sekolah pada koleksi `schools` (khusus
  /// Admin / Operator Sekolah) menggunakan `idSchool` sebagai document ID.
  ///
  /// Apabila `school.idSchool` kosong, ID dokumen otomatis yang rapi (berbasis
  /// slug nama sekolah + akhiran unik) akan dibuat secara otomatis.
  Future<SchoolModel> saveSchool(SchoolModel school) async {
    final FirebaseFirestore? db = _db;
    final String resolvedId = school.idSchool.trim().isNotEmpty
        ? school.idSchool.trim()
        : _generateReadableSchoolId(school);
    final SchoolModel savedSchool = school.copyWith(idSchool: resolvedId);

    if (db == null) {
      _deletedLocalSchoolIds.remove(resolvedId);
      final int existingIndex = _localSchools.indexWhere(
        (SchoolModel item) => item.idSchool == resolvedId,
      );
      if (existingIndex >= 0) {
        _localSchools[existingIndex] = savedSchool;
      } else {
        _localSchools.add(savedSchool);
      }
      return savedSchool;
    }

    await db
        .collection(schoolsCollection)
        .doc(resolvedId)
        .set(savedSchool.toMap(), SetOptions(merge: true));
    return savedSchool;
  }

  /// Alias kompatibilitas mundur yang mendelegasikan ke [saveSchool].
  Future<SchoolModel> upsertSchool(SchoolModel school) => saveSchool(school);

  /// Menghapus dokumen sekolah berdasarkan [idSchool] dari koleksi `schools`.
  Future<void> deleteSchool(String idSchool) async {
    final String trimmedId = idSchool.trim();
    if (trimmedId.isEmpty) return;

    final FirebaseFirestore? db = _db;
    if (db == null) {
      _deletedLocalSchoolIds.add(trimmedId);
      _localSchools
          .removeWhere((SchoolModel item) => item.idSchool == trimmedId);
      return;
    }

    await db.collection(schoolsCollection).doc(trimmedId).delete();
  }

  // ===========================================================================
  // KOLEKSI `ppdb_registrations` (CRUD Penuh Simulasi PPDB Sandbox)
  // ===========================================================================

  /// Membuat (Create) draf simulasi pendaftaran baru di `ppdb_registrations`.
  /// Jika `draft.idRegistrasi` kosong, ID dokumen unik akan dibuat otomatis.
  Future<RegistrationDraftModel> createRegistrationDraft(
    RegistrationDraftModel draft,
  ) async {
    final FirebaseFirestore? db = _db;
    final String resolvedId = draft.idRegistrasi.trim().isNotEmpty
        ? draft.idRegistrasi.trim()
        : _generateId(db, registrationsCollection, 'local_reg');
    final RegistrationDraftModel savedDraft =
        draft.copyWith(idRegistrasi: resolvedId);

    if (db == null) {
      final int existingIndex = _localRegistrations.indexWhere(
        (RegistrationDraftModel item) => item.idRegistrasi == resolvedId,
      );
      if (existingIndex >= 0) {
        _localRegistrations[existingIndex] = savedDraft;
      } else {
        _localRegistrations.add(savedDraft);
      }
      return savedDraft;
    }

    await db
        .collection(registrationsCollection)
        .doc(resolvedId)
        .set(savedDraft.toMap());
    return savedDraft;
  }

  /// Membaca (Read) draf simulasi pendaftaran dari `ppdb_registrations`,
  /// diurutkan dari waktu pembuatan terbaru di sisi Dart.
  ///
  /// Jika [userId] diisi (untuk peran `orang_tua` / `siswa`), hanya draf milik
  /// pengguna tersebut yang dimuat menggunakan `.where('userId', isEqualTo: ...)`
  /// TANPA `.orderBy(...)` pada query Firestore agar tidak memicu kebutuhan
  /// Composite Index (`FAILED_PRECONDITION`). Jika [userId] `null` (misalnya
  /// mode pantau Admin), seluruh dokumen akan dimuat.
  Future<List<RegistrationDraftModel>> getRegistrationDrafts({
    String? userId,
  }) async {
    final String trimmedUserId = userId?.trim() ?? '';
    final FirebaseFirestore? db = _db;
    if (db == null) {
      final Iterable<RegistrationDraftModel> filtered = trimmedUserId.isNotEmpty
          ? _localRegistrations.where(
              (RegistrationDraftModel item) => item.userId == trimmedUserId,
            )
          : _localRegistrations;
      final List<RegistrationDraftModel> sorted =
          List<RegistrationDraftModel>.from(filtered)
            ..sort((RegistrationDraftModel a, RegistrationDraftModel b) =>
                b.createdAt.compareTo(a.createdAt));
      return List<RegistrationDraftModel>.unmodifiable(sorted);
    }

    final CollectionReference<Map<String, dynamic>> colRef =
        db.collection(registrationsCollection);
    final QuerySnapshot<Map<String, dynamic>> snapshot =
        trimmedUserId.isNotEmpty
            ? await colRef.where('userId', isEqualTo: trimmedUserId).get()
            : await colRef.get();

    final List<RegistrationDraftModel> drafts = snapshot.docs
        .map((QueryDocumentSnapshot<Map<String, dynamic>> doc) =>
            RegistrationDraftModel.fromFirestore(doc))
        .toList()
      ..sort((RegistrationDraftModel a, RegistrationDraftModel b) =>
          b.createdAt.compareTo(a.createdAt));

    return List<RegistrationDraftModel>.unmodifiable(drafts);
  }

  /// Membaca (Read) satu draf simulasi pendaftaran berdasarkan [idRegistrasi].
  Future<RegistrationDraftModel?> getRegistrationDraftById(
    String idRegistrasi,
  ) async {
    final String trimmedId = idRegistrasi.trim();
    if (trimmedId.isEmpty) return null;

    final FirebaseFirestore? db = _db;
    if (db == null) {
      for (final RegistrationDraftModel draft in _localRegistrations) {
        if (draft.idRegistrasi == trimmedId) return draft;
      }
      return null;
    }

    final DocumentSnapshot<Map<String, dynamic>> doc =
        await db.collection(registrationsCollection).doc(trimmedId).get();
    if (!doc.exists) return null;
    return RegistrationDraftModel.fromFirestore(doc);
  }

  /// Memperbarui (Update) seluruh data draf simulasi pendaftaran yang sudah ada.
  Future<RegistrationDraftModel> updateRegistrationDraft(
    RegistrationDraftModel draft,
  ) async {
    final String trimmedId = draft.idRegistrasi.trim();
    if (trimmedId.isEmpty) {
      throw ArgumentError('idRegistrasi wajib diisi untuk memperbarui draf.');
    }

    final RegistrationDraftModel normalizedDraft =
        draft.copyWith(idRegistrasi: trimmedId);

    final FirebaseFirestore? db = _db;
    if (db == null) {
      final int index = _localRegistrations.indexWhere(
        (RegistrationDraftModel item) => item.idRegistrasi == trimmedId,
      );
      if (index >= 0) {
        _localRegistrations[index] = normalizedDraft;
      } else {
        _localRegistrations.add(normalizedDraft);
      }
      return normalizedDraft;
    }

    await db
        .collection(registrationsCollection)
        .doc(trimmedId)
        .set(normalizedDraft.toMap(), SetOptions(merge: true));
    return normalizedDraft;
  }

  /// Memperbarui (Update) tahapan `statusSeleksi` (1–4) untuk satu draf
  /// berdasarkan [idRegistrasi].
  Future<RegistrationDraftModel?> updateRegistrationStatus({
    required String idRegistrasi,
    required int statusSeleksi,
  }) async {
    final String trimmedId = idRegistrasi.trim();
    if (trimmedId.isEmpty) return null;

    final int clampedStatus = statusSeleksi.clamp(
      PpdbConstants.statusDrafTersimpan,
      PpdbConstants.statusTerkirimSimulasi,
    );

    final FirebaseFirestore? db = _db;
    if (db == null) {
      final int index = _localRegistrations.indexWhere(
        (RegistrationDraftModel item) => item.idRegistrasi == trimmedId,
      );
      if (index < 0) return null;
      final RegistrationDraftModel updated =
          _localRegistrations[index].copyWith(statusSeleksi: clampedStatus);
      _localRegistrations[index] = updated;
      return updated;
    }

    final DocumentReference<Map<String, dynamic>> docRef =
        db.collection(registrationsCollection).doc(trimmedId);
    await docRef.update(<String, dynamic>{'statusSeleksi': clampedStatus});

    final DocumentSnapshot<Map<String, dynamic>> updatedDoc =
        await docRef.get();
    if (!updatedDoc.exists) return null;
    return RegistrationDraftModel.fromFirestore(updatedDoc);
  }

  /// Memvalidasi draf PPDB Sandbox oleh Admin / Operator Sekolah pada koleksi
  /// `ppdb_registrations`: memperbarui `statusSeleksi` (1–4) beserta field
  /// opsional `catatanOperator` dan `validatedBy`.
  Future<RegistrationDraftModel?> validateDraftByAdmin({
    required String idRegistrasi,
    required int statusSeleksi,
    String? catatanOperator,
    String? validatedBy,
  }) async {
    final String trimmedId = idRegistrasi.trim();
    if (trimmedId.isEmpty) return null;

    final int clampedStatus = statusSeleksi.clamp(
      PpdbConstants.statusDrafTersimpan,
      PpdbConstants.statusTerkirimSimulasi,
    );
    final String trimmedCatatan = catatanOperator?.trim() ?? '';
    final String? resolvedCatatan =
        trimmedCatatan.isNotEmpty ? trimmedCatatan : null;
    final String trimmedValidatedBy = validatedBy?.trim() ?? '';

    final FirebaseFirestore? db = _db;
    if (db == null) {
      final int index = _localRegistrations.indexWhere(
        (RegistrationDraftModel item) => item.idRegistrasi == trimmedId,
      );
      if (index < 0) return null;

      final RegistrationDraftModel current = _localRegistrations[index];
      final RegistrationDraftModel updated = current.copyWith(
        statusSeleksi: clampedStatus,
        catatanOperator: resolvedCatatan,
        clearCatatanOperator: resolvedCatatan == null,
        validatedBy:
            trimmedValidatedBy.isNotEmpty ? trimmedValidatedBy : null,
      );
      _localRegistrations[index] = updated;
      return updated;
    }

    final DocumentReference<Map<String, dynamic>> docRef =
        db.collection(registrationsCollection).doc(trimmedId);
    final Map<String, dynamic> payload = <String, dynamic>{
      'statusSeleksi': clampedStatus,
      'catatanOperator': resolvedCatatan ?? FieldValue.delete(),
      if (trimmedValidatedBy.isNotEmpty) 'validatedBy': trimmedValidatedBy,
    };
    await docRef.update(payload);

    final DocumentSnapshot<Map<String, dynamic>> updatedDoc =
        await docRef.get();
    if (!updatedDoc.exists) return null;
    return RegistrationDraftModel.fromFirestore(updatedDoc);
  }

  /// Menghapus (Delete) draf simulasi pendaftaran berdasarkan [idRegistrasi].
  Future<void> deleteRegistrationDraft(String idRegistrasi) async {
    final String trimmedId = idRegistrasi.trim();
    if (trimmedId.isEmpty) return;

    final FirebaseFirestore? db = _db;
    if (db == null) {
      _localRegistrations.removeWhere(
        (RegistrationDraftModel item) => item.idRegistrasi == trimmedId,
      );
      return;
    }

    await db.collection(registrationsCollection).doc(trimmedId).delete();
  }

  String _generateReadableSchoolId(SchoolModel school) {
    final String rawSlug = school.namaSekolah
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    final String trimmedSlug =
        rawSlug.length > 28 ? rawSlug.substring(0, 28) : rawSlug;
    final String cleanSlug = trimmedSlug.replaceAll(RegExp(r'_+$'), '');

    _localIdCounter += 1;
    final String timestampSuffix =
        DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final String prefix = cleanSlug.isNotEmpty ? 'sch_$cleanSlug' : 'sch';
    return '${prefix}_${timestampSuffix}_$_localIdCounter';
  }

  String _generateId(
    FirebaseFirestore? db,
    String collectionName,
    String localPrefix,
  ) {
    if (db != null) {
      return db.collection(collectionName).doc().id;
    }
    _localIdCounter += 1;
    return '${localPrefix}_${DateTime.now().millisecondsSinceEpoch}_$_localIdCounter';
  }
}
