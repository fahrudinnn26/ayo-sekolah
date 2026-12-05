import 'dart:async';

import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/core/utils/smart_pathway_advisor.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/seed/lampung_schools_data.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:flutter/foundation.dart';

/// State provider untuk mengelola daftar sekolah se-Provinsi Lampung, filter
/// 15 Kabupaten/Kota & jenjang, pencarian, lokasi pengguna (GPS dengan deteksi
/// kabupaten terdekat atau titik manual Kab/Kota & Kecamatan Bandar Lampung),
/// pengurutan jarak terdekat di sisi Dart, serta komparasi maksimal 2 sekolah.
class SchoolProvider extends ChangeNotifier {
  SchoolProvider({
    FirestoreService? firestoreService,
    LocationService? locationService,
  })  : _firestoreService = firestoreService ?? FirestoreService(),
        _locationService = locationService ?? const LocationService(),
        _selectedFallbackKecamatan = PpdbConstants.defaultKecamatanFallback,
        _selectedManualKecamatan = PpdbConstants.defaultKecamatanFallback,
        _selectedManualKabupaten = LampungRegions.defaultKabupaten,
        _currentLocation = PpdbConstants.getKoordinatFallback(
          PpdbConstants.defaultKecamatanFallback,
        ) {
    for (final SchoolModel school in lampungSchoolsData) {
      _schoolCacheById[school.idSchool] = school;
    }
  }

  /// Nilai filter untuk menampilkan seluruh jenjang sekolah.
  static const String filterSemua = 'Semua';

  /// Nilai filter untuk menampilkan sekolah dari seluruh Provinsi Lampung.
  static const String filterSemuaLampung = LampungRegions.semuaLampung;

  /// Batas maksimal jumlah sekolah yang dapat dipilih untuk dikomparasi.
  static const int maxCompareSchools = 2;

  /// Daftar opsi filter jenjang yang tersedia untuk UI.
  static const List<String> daftarFilterJenjang = <String>[
    filterSemua,
    ...PpdbConstants.daftarJenjangSekolah,
  ];

  final FirestoreService _firestoreService;
  final LocationService _locationService;

  final List<SchoolModel> _schools = <SchoolModel>[];
  final List<SchoolModel> _comparedSchools = <SchoolModel>[];
  final Map<String, SchoolModel> _schoolCacheById = <String, SchoolModel>{};

  String _selectedKabupaten = filterSemuaLampung;
  String _selectedJenjang = filterSemua;
  String _searchQuery = '';

  KoordinatLokasi _currentLocation;
  KoordinatLokasi? _savedHomeLocation;
  String _savedHomeLabel = '';
  bool _isUsingSavedHome = false;
  bool _hasSyncedAuthOnce = false;
  String? _syncedHomeUserKey;
  bool _isDisposed = false;
  String _selectedFallbackKecamatan;
  String? _selectedManualKecamatan;
  String _selectedManualKabupaten;
  String? _detectedGpsKabupaten;
  bool _isUsingGps = false;
  LocationStatus? _lastLocationStatus;
  String? _locationMessage;

  bool _isLoadingSchools = false;
  bool _isSavingSchool = false;
  bool _isSyncingSchools = false;
  bool _isLoadingLocation = false;
  String? _errorMessage;
  int _loadRequestId = 0;

  /// Seluruh daftar sekolah pada wilayah aktif yang sudah terurut dari jarak
  /// terdekat.
  List<SchoolModel> get allSchools => List<SchoolModel>.unmodifiable(_schools);

  /// Seluruh daftar sekolah se-Lampung yang tersimpan di cache lokal provider
  /// (diperbarui saat muat data, tambah/edit, atau hapus sekolah oleh Admin),
  /// terurut menurut abjad nama sekolah.
  List<SchoolModel> get cachedAllSchools {
    final List<SchoolModel> items = _schoolCacheById.values.toList()
      ..sort(
        (SchoolModel a, SchoolModel b) => a.namaSekolah
            .toLowerCase()
            .compareTo(b.namaSekolah.toLowerCase()),
      );
    return List<SchoolModel>.unmodifiable(items);
  }

  /// Daftar opsi filter wilayah (`Semua Lampung` + 15 Kabupaten/Kota Lampung).
  List<String> get availableKabupaten => LampungRegions.daftarFilterWilayah;

  /// Filter kabupaten/kota aktif (default `'Semua Lampung'`).
  String get selectedKabupaten => _selectedKabupaten;

  /// Bernilai `true` apabila pengguna sedang memfilter satu kabupaten/kota.
  bool get isKabupatenFiltered => _selectedKabupaten != filterSemuaLampung;

  /// Label wilayah dinamis untuk subjudul header `HomeScreen`.
  String get activeHeaderRegionLabel => isKabupatenFiltered
      ? _selectedKabupaten
      : LampungRegions.namaProvinsi;

  /// Daftar sekolah hasil filter kabupaten, jenjang, dan pencarian nama/wilayah,
  /// terurut dari jarak terdekat terhadap [currentLocation].
  List<SchoolModel> get filteredSchools {
    final String normalizedQuery = _searchQuery.trim().toLowerCase();
    final List<SchoolModel> filtered = _schools.where((SchoolModel school) {
      final bool matchesKabupaten = !isKabupatenFiltered ||
          school.kabupaten.trim().toLowerCase() ==
              _selectedKabupaten.toLowerCase();
      if (!matchesKabupaten) return false;

      final bool matchesJenjang = _selectedJenjang == filterSemua ||
          school.jenjang.toUpperCase() == _selectedJenjang.toUpperCase();
      if (!matchesJenjang) return false;

      if (normalizedQuery.isEmpty) return true;
      return school.namaSekolah.toLowerCase().contains(normalizedQuery) ||
          school.alamatPosko.toLowerCase().contains(normalizedQuery) ||
          school.kabupaten.toLowerCase().contains(normalizedQuery) ||
          school.kecamatan.toLowerCase().contains(normalizedQuery) ||
          school.npsn.toLowerCase().contains(normalizedQuery) ||
          school.jenjang.toLowerCase().contains(normalizedQuery);
    }).toList();

    return List<SchoolModel>.unmodifiable(filtered);
  }

  /// Filter jenjang aktif (`Semua`, `SD`, `SMP`, `SMA`, atau `SMK`).
  String get selectedJenjang => _selectedJenjang;

  /// Kata kunci pencarian nama sekolah aktif.
  String get searchQuery => _searchQuery;

  /// Koordinat lokasi pengguna saat ini (hasil GPS atau fallback manual).
  KoordinatLokasi get currentLocation => _currentLocation;

  /// Nama kecamatan fallback Bandar Lampung terakhir yang dipilih.
  String get selectedFallbackKecamatan => _selectedFallbackKecamatan;

  /// Nama kecamatan Bandar Lampung aktif bila pengguna memilih titik kecamatan,
  /// atau `null` bila pengguna memilih titik pusat Kabupaten/Kota.
  String? get selectedManualKecamatan => _selectedManualKecamatan;

  /// Nama Kabupaten/Kota manual yang sedang dipilih sebagai titik acuan.
  String get selectedManualKabupaten => _selectedManualKabupaten;

  /// Kabupaten/Kota terdekat yang terdeteksi otomatis saat GPS aktif.
  String? get detectedGpsKabupaten => _detectedGpsKabupaten;

  /// Kabupaten/Kota terdekat dari [currentLocation] berdasarkan Haversine.
  String get nearestKabupatenFromCurrentLocation =>
      LampungRegions.findNearestKabupaten(
        _currentLocation.latitude,
        _currentLocation.longitude,
      );

  /// Bernilai `true` jika lokasi aktif berasal dari GPS perangkat.
  bool get isUsingGps => _isUsingGps;

  /// Koordinat titik rumah tersimpan milik akun Siswa / Orang Tua (jika ada).
  KoordinatLokasi? get savedHomeLocation => _savedHomeLocation;

  /// Label singkat titik rumah tersimpan milik akun Siswa / Orang Tua.
  String get savedHomeLabel => _savedHomeLabel;

  /// Bernilai `true` jika pengguna memiliki titik lokasi rumah tersimpan.
  bool get hasSavedHomeLocation => _savedHomeLocation != null;

  /// Bernilai `true` jika titik acuan jarak saat ini memakai rumah tersimpan.
  bool get isUsingSavedHome =>
      _isUsingSavedHome && _savedHomeLocation != null;

  /// Bernilai `true` jika titik manual saat ini berupa detail Kecamatan di
  /// Kota Bandar Lampung.
  bool get isUsingKecamatanFallback =>
      !_isUsingGps && !isUsingSavedHome && _selectedManualKecamatan != null;

  /// Judul lokasi aktif ringkas untuk kartu lokasi di `HomeScreen`.
  String get activeLocationTitle {
    if (isUsingSavedHome) {
      return _savedHomeLabel.isNotEmpty
          ? 'Rumah Tersimpan • $_savedHomeLabel'
          : 'Rumah Tersimpan';
    }
    if (_isUsingGps) {
      return _detectedGpsKabupaten != null
          ? 'GPS • $_detectedGpsKabupaten'
          : 'Lokasi GPS Perangkat';
    }
    if (_selectedManualKecamatan != null) {
      return 'Kec. $_selectedManualKecamatan, Bandar Lampung';
    }
    final LampungRegion? region =
        LampungRegions.findByName(_selectedManualKabupaten);
    if (region != null) {
      return '${region.nama} (${region.ibukota})';
    }
    return _selectedManualKabupaten;
  }

  /// Label ringkas sumber lokasi aktif untuk ditampilkan pada UI detail.
  String get locationLabel {
    if (isUsingSavedHome) {
      return _savedHomeLabel.isNotEmpty
          ? 'Rumah Tersimpan • $_savedHomeLabel'
          : 'Rumah Tersimpan';
    }
    if (_isUsingGps) {
      return _detectedGpsKabupaten != null
          ? 'GPS Perangkat ($_detectedGpsKabupaten)'
          : 'GPS Perangkat';
    }
    if (_selectedManualKecamatan != null) {
      return 'Kecamatan $_selectedManualKecamatan, Bandar Lampung (Manual)';
    }
    return '$_selectedManualKabupaten (Manual)';
  }

  /// Status terakhir percobaan pengambilan GPS.
  LocationStatus? get lastLocationStatus => _lastLocationStatus;

  /// Pesan status lokasi terbaru dalam Bahasa Indonesia.
  String? get locationMessage => _locationMessage;

  /// Menandakan proses pemuatan daftar sekolah sedang berlangsung.
  bool get isLoadingSchools => _isLoadingSchools;

  /// Menandakan proses simpan atau hapus sekolah oleh Admin sedang berlangsung.
  bool get isSavingSchool => _isSavingSchool;

  /// Menandakan proses sinkronisasi eksplisit 24 sekolah Lampung (Admin)
  /// sedang berlangsung.
  bool get isSyncingSchools => _isSyncingSchools;

  /// Menandakan proses deteksi sinyal GPS sedang berlangsung.
  bool get isLoadingLocation => _isLoadingLocation;

  /// Pesan galat terakhir apabila pemuatan data gagal.
  String? get errorMessage => _errorMessage;

  /// Bernilai `true` apabila data sekolah bersumber dari fallback in-memory.
  bool get isUsingLocalFallback => _firestoreService.isUsingLocalFallback;

  /// Bernilai `true` apabila layanan aktif terhubung ke Cloud Firestore.
  bool get isCloudConnected => _firestoreService.isCloudConnected;

  /// Mengembalikan `projectId` Firebase aktif jika terhubung ke Cloud.
  String? get firebaseProjectId => _firestoreService.firebaseProjectId;

  /// Daftar sekolah yang dipilih untuk dikomparasi (maksimal 2 sekolah).
  List<SchoolModel> get comparedSchools =>
      List<SchoolModel>.unmodifiable(_comparedSchools);

  /// Jumlah sekolah yang sedang dipilih untuk komparasi (0–2).
  int get comparedCount => _comparedSchools.length;

  /// Bernilai `true` apabila sudah terpilih tepat 2 sekolah untuk dibandingkan.
  bool get canCompare => _comparedSchools.length == maxCompareSchools;

  /// Bernilai `true` apabila slot komparasi (maksimal 2 sekolah) telah penuh.
  bool get isCompareFull => _comparedSchools.length >= maxCompareSchools;

  /// Memeriksa apakah sekolah dengan [idSchool] sedang masuk daftar komparasi.
  bool isSchoolCompared(String idSchool) {
    return _comparedSchools.any(
      (SchoolModel item) => item.idSchool == idSchool,
    );
  }

  /// Mencari sekolah berdasarkan [idSchool] pada daftar aktif atau cache lintas
  /// kabupaten agar bookmark & komparasi tetap utuh saat berpindah wilayah.
  SchoolModel? getSchoolById(String idSchool) {
    for (final SchoolModel school in _schools) {
      if (school.idSchool == idSchool) return school;
    }
    return _schoolCacheById[idSchool];
  }

  /// Menyinkronkan titik lokasi rumah tersimpan dari akun **Calon Siswa** atau
  /// **Orang Tua / Wali** (`AuthProvider.currentUser`).
  ///
  /// Jika pengguna memiliki `homeLat`/`homeLng` valid dan berubah (login atau
  /// baru disimpan), titik rumah otomatis dijadikan titik acuan jarak di
  /// Beranda (`"Rumah Tersimpan • ..."`). Pengguna tetap dapat beralih ke GPS
  /// atau pilih kabupaten/kecamatan kapan saja.
  void syncWithAuthUser(
    AppUserModel? user, {
    bool scheduleAsync = true,
  }) {
    if (_isDisposed) return;

    final bool eligibleHome = user != null &&
        (user.isSiswa || user.isOrangTua) &&
        user.hasHomeLocation;
    final String? nextKey = eligibleHome
        ? '${user.uid}::${user.homeLat}::${user.homeLng}::${user.homeLabel.trim()}'
        : null;

    if (_hasSyncedAuthOnce && _syncedHomeUserKey == nextKey) {
      return;
    }
    _hasSyncedAuthOnce = true;
    _syncedHomeUserKey = nextKey;

    if (eligibleHome) {
      final double lat = user.homeLat!;
      final double lng = user.homeLng!;
      final String resolvedLabel = _resolveHomeLabel(lat, lng, user.homeLabel);
      _savedHomeLocation = KoordinatLokasi(latitude: lat, longitude: lng);
      _savedHomeLabel = resolvedLabel;
      _isUsingSavedHome = true;
      _isUsingGps = false;
      _detectedGpsKabupaten = null;
      _currentLocation = _savedHomeLocation!;
      _locationMessage =
          'Menggunakan titik rumah tersimpan ($resolvedLabel).';
      _sortSchoolsByDistance();
      if (scheduleAsync) {
        scheduleMicrotask(_notifySafely);
      } else {
        _notifySafely();
      }
      return;
    }

    if (_savedHomeLocation != null || _isUsingSavedHome) {
      final bool wasUsingHome = _isUsingSavedHome;
      _savedHomeLocation = null;
      _savedHomeLabel = '';
      _isUsingSavedHome = false;
      if (wasUsingHome && !_isUsingGps) {
        _currentLocation = _selectedManualKecamatan != null
            ? PpdbConstants.getKoordinatFallback(_selectedManualKecamatan!)
            : LampungRegions.getKoordinat(_selectedManualKabupaten);
        _sortSchoolsByDistance();
      }
      if (scheduleAsync) {
        scheduleMicrotask(_notifySafely);
      } else {
        _notifySafely();
      }
    }
  }

  /// Menyimpan titik lokasi rumah ke state provider dan opsional langsung
  /// mengaktifkannya sebagai titik acuan jarak Beranda.
  void setSavedHomeLocation({
    required double lat,
    required double lng,
    required String label,
    bool activateNow = true,
  }) {
    if (!lat.isFinite || !lng.isFinite) return;
    final String resolvedLabel = _resolveHomeLabel(lat, lng, label);
    _savedHomeLocation = KoordinatLokasi(latitude: lat, longitude: lng);
    _savedHomeLabel = resolvedLabel;
    if (activateNow) {
      _isUsingSavedHome = true;
      _isUsingGps = false;
      _detectedGpsKabupaten = null;
      _currentLocation = _savedHomeLocation!;
      _locationMessage =
          'Menggunakan titik rumah tersimpan ($resolvedLabel).';
      _sortSchoolsByDistance();
    }
    _notifySafely();
  }

  /// Mengaktifkan kembali titik lokasi rumah tersimpan sebagai titik acuan
  /// jarak di Beranda (bila tersedia).
  void useSavedHomeLocation() {
    if (_savedHomeLocation == null) return;
    _isUsingSavedHome = true;
    _isUsingGps = false;
    _detectedGpsKabupaten = null;
    _currentLocation = _savedHomeLocation!;
    _locationMessage =
        'Menggunakan titik rumah tersimpan ($_savedHomeLabel).';
    _sortSchoolsByDistance();
    _notifySafely();
  }

  /// Menghapus cache titik lokasi rumah tersimpan di provider.
  void clearSavedHomeLocation() {
    if (_savedHomeLocation == null && !_isUsingSavedHome) return;
    final bool wasUsingHome = _isUsingSavedHome;
    _savedHomeLocation = null;
    _savedHomeLabel = '';
    _isUsingSavedHome = false;
    if (wasUsingHome && !_isUsingGps) {
      _currentLocation = _selectedManualKecamatan != null
          ? PpdbConstants.getKoordinatFallback(_selectedManualKecamatan!)
          : LampungRegions.getKoordinat(_selectedManualKabupaten);
      _sortSchoolsByDistance();
    }
    _notifySafely();
  }

  String _resolveHomeLabel(double lat, double lng, String rawLabel) {
    final String trimmed = rawLabel.trim();
    if (trimmed.isNotEmpty) return trimmed;
    return LampungRegions.shortLabel(
      LampungRegions.findNearestKabupaten(lat, lng),
    );
  }

  /// Menginisialisasi data sekolah dan mendeteksi lokasi GPS (dengan fallback
  /// otomatis ke titik rumah tersimpan atau titik manual apabila GPS nonaktif
  /// atau izin ditolak). Bila titik rumah tersimpan sudah aktif, jarak langsung
  /// dihitung dari rumah tanpa menimpanya secara diam-diam.
  Future<void> initialize() async {
    if (isUsingSavedHome) {
      await loadSchools();
      return;
    }
    await Future.wait<void>(<Future<void>>[
      loadSchools(),
      detectUserLocation().then((_) {}),
    ]);
  }

  /// Memuat daftar sekolah dari [FirestoreService.fetchSchools] sesuai
  /// [selectedKabupaten] (hemat kuota Firestore) dan mengurutkannya dari jarak
  /// terdekat di sisi Dart.
  Future<void> loadSchools({bool autoSeed = true}) async {
    final int requestId = ++_loadRequestId;
    final String targetKabupaten = _selectedKabupaten;

    _isLoadingSchools = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<SchoolModel> loaded = await _firestoreService.fetchSchools(
        kabupaten: targetKabupaten,
        autoSeed: autoSeed,
      );
      if (requestId != _loadRequestId) return;

      _schools
        ..clear()
        ..addAll(loaded);
      for (final SchoolModel school in loaded) {
        _schoolCacheById[school.idSchool] = school;
      }
      _sortSchoolsByDistance();
      _syncComparedSchools();
    } catch (error) {
      if (requestId != _loadRequestId) return;
      _errorMessage = 'Gagal memuat data sekolah: $error';
    } finally {
      if (requestId == _loadRequestId) {
        _isLoadingSchools = false;
        notifyListeners();
      }
    }
  }

  /// Memilih filter wilayah [kabupaten] (`'Semua Lampung'` atau salah satu dari
  /// 15 Kabupaten/Kota di Provinsi Lampung) dan memuat sekolah sesuai wilayah.
  Future<void> selectKabupaten(String kabupaten) async {
    final String normalized = LampungRegions.daftarFilterWilayah.firstWhere(
      (String option) =>
          option.toLowerCase() == kabupaten.trim().toLowerCase(),
      orElse: () => filterSemuaLampung,
    );
    if (_selectedKabupaten == normalized && _schools.isNotEmpty) return;

    _selectedKabupaten = normalized;
    await loadSchools();
  }

  /// Memuat seluruh sekolah se-Lampung untuk kebutuhan Dashboard Admin tanpa
  /// mengubah filter wilayah aktif pada halaman Beranda.
  Future<void> loadAllSchoolsForAdmin({bool autoSeed = true}) async {
    _isLoadingSchools = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final List<SchoolModel> loaded = await _firestoreService.fetchSchools(
        kabupaten: filterSemuaLampung,
        autoSeed: autoSeed,
      );
      _schoolCacheById
        ..clear()
        ..addEntries(
          loaded.map(
            (SchoolModel school) =>
                MapEntry<String, SchoolModel>(school.idSchool, school),
          ),
        );

      if (!isKabupatenFiltered) {
        _schools
          ..clear()
          ..addAll(loaded);
      } else {
        final String target = _selectedKabupaten.toLowerCase();
        _schools
          ..clear()
          ..addAll(
            loaded.where(
              (SchoolModel s) => s.kabupaten.trim().toLowerCase() == target,
            ),
          );
      }
      _sortSchoolsByDistance();
      _syncComparedSchools();
    } catch (error) {
      _errorMessage = 'Gagal memuat seluruh data sekolah: $error';
    } finally {
      _isLoadingSchools = false;
      notifyListeners();
    }
  }

  /// Memicu sinkronisasi eksplisit dataset **24 sekolah negeri se-Provinsi
  /// Lampung (v2)** ke Firestore oleh Admin / Operator Sekolah, lalu memuat
  /// ulang seluruh daftar sekolah agar UI langsung mutakhir.
  ///
  /// Mengembalikan [SchoolSyncResult] jika berhasil, atau `null` bila gagal
  /// (misalnya ditolak `permission-denied` atau kendala jaringan) dengan pesan
  /// terisi pada [errorMessage].
  Future<SchoolSyncResult?> syncLampungSchoolsV2ForAdmin() async {
    if (_isSyncingSchools) return null;

    _isSyncingSchools = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _firestoreService.syncLampungSchoolsV2(
        rethrowPermissionDenied: true,
        forceOverwriteSeedData: true,
      );
      final SchoolSyncResult? serviceResult = _firestoreService.lastSyncResult;
      final List<SchoolModel> loaded = await _firestoreService.fetchSchools(
        kabupaten: filterSemuaLampung,
        autoSeed: false,
      );

      _schoolCacheById
        ..clear()
        ..addEntries(
          loaded.map(
            (SchoolModel school) =>
                MapEntry<String, SchoolModel>(school.idSchool, school),
          ),
        );

      if (!isKabupatenFiltered) {
        _schools
          ..clear()
          ..addAll(loaded);
      } else {
        final String target = _selectedKabupaten.toLowerCase();
        _schools
          ..clear()
          ..addAll(
            loaded.where(
              (SchoolModel s) => s.kabupaten.trim().toLowerCase() == target,
            ),
          );
      }
      _sortSchoolsByDistance();
      _syncComparedSchools();

      return SchoolSyncResult(
        syncedSeedCount:
            serviceResult?.syncedSeedCount ?? lampungSchoolsData.length,
        totalSchoolCount: loaded.length,
        alreadyUpToDate: serviceResult?.alreadyUpToDate ?? false,
      );
    } catch (error) {
      if (FirestoreService.isPermissionDeniedError(error)) {
        _errorMessage =
            'Akses sinkronisasi ditolak Firestore Rules. Pastikan akun Anda '
            'memiliki peran Admin pada koleksi users.';
      } else {
        _errorMessage = 'Gagal menyinkronkan data sekolah Lampung: $error';
      }
      return null;
    } finally {
      _isSyncingSchools = false;
      notifyListeners();
    }
  }

  /// Menambahkan atau memperbarui data sekolah ke [FirestoreService] sekaligus
  /// menyinkronkan state daftar sekolah, cache lintas kabupaten, dan slot
  /// komparasi secara real-time.
  Future<SchoolModel?> saveSchool(SchoolModel school) async {
    _isSavingSchool = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final SchoolModel saved = await _firestoreService.saveSchool(school);
      _schoolCacheById[saved.idSchool] = saved;

      final bool matchesActiveKabupaten = !isKabupatenFiltered ||
          saved.kabupaten.trim().toLowerCase() ==
              _selectedKabupaten.toLowerCase();
      final int existingIndex = _schools.indexWhere(
        (SchoolModel item) => item.idSchool == saved.idSchool,
      );

      if (matchesActiveKabupaten) {
        if (existingIndex >= 0) {
          _schools[existingIndex] = saved;
        } else {
          _schools.add(saved);
        }
      } else if (existingIndex >= 0) {
        _schools.removeAt(existingIndex);
      }

      _sortSchoolsByDistance();
      _syncComparedSchools();
      return saved;
    } catch (error) {
      _errorMessage = 'Gagal menyimpan data sekolah: $error';
      return null;
    } finally {
      _isSavingSchool = false;
      notifyListeners();
    }
  }

  /// Menghapus sekolah berdasarkan [idSchool] dari [FirestoreService] sekaligus
  /// memperbarui state lokal, cache lintas kabupaten, dan daftar komparasi.
  Future<bool> deleteSchool(String idSchool) async {
    final String trimmedId = idSchool.trim();
    if (trimmedId.isEmpty) return false;

    _isSavingSchool = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _firestoreService.deleteSchool(trimmedId);
      _schoolCacheById.remove(trimmedId);
      _schools.removeWhere(
        (SchoolModel item) => item.idSchool == trimmedId,
      );
      _comparedSchools.removeWhere(
        (SchoolModel item) => item.idSchool == trimmedId,
      );
      return true;
    } catch (error) {
      _errorMessage = 'Gagal menghapus data sekolah: $error';
      return false;
    } finally {
      _isSavingSchool = false;
      notifyListeners();
    }
  }

  /// Mencoba mengambil lokasi GPS perangkat. Jika berhasil, otomatis mendeteksi
  /// Kabupaten/Kota terdekat di Provinsi Lampung menggunakan
  /// [LampungRegions.findNearestKabupaten]. Jika gagal/ditolak/nonaktif,
  /// otomatis menggunakan titik manual yang sedang dipilih.
  Future<LocationResult> detectUserLocation() async {
    _isLoadingLocation = true;
    notifyListeners();

    final LocationResult result = await _locationService.getCurrentLocation();
    _lastLocationStatus = result.status;

    if (result.isSuccess && result.koordinat != null) {
      _currentLocation = result.koordinat!;
      _isUsingGps = true;
      _isUsingSavedHome = false;
      _detectedGpsKabupaten = LampungRegions.findNearestKabupaten(
        _currentLocation.latitude,
        _currentLocation.longitude,
      );
      _locationMessage =
          'Lokasi GPS terdeteksi di sekitar $_detectedGpsKabupaten.';
    } else {
      _detectedGpsKabupaten = null;
      _isUsingGps = false;
      if (_isUsingSavedHome && _savedHomeLocation != null) {
        _currentLocation = _savedHomeLocation!;
      } else {
        _isUsingSavedHome = false;
        _currentLocation = _selectedManualKecamatan != null
            ? PpdbConstants.getKoordinatFallback(_selectedManualKecamatan!)
            : LampungRegions.getKoordinat(_selectedManualKabupaten);
      }
      _locationMessage = result.pesan;
    }

    _sortSchoolsByDistance();
    _isLoadingLocation = false;
    _notifySafely();
    return result;
  }

  /// Mengatur lokasi acuan manual menggunakan titik koordinat pusat salah satu
  /// dari **15 Kabupaten/Kota di Provinsi Lampung** dan mengurutkan ulang jarak.
  void setFallbackKabupaten(String kabupaten) {
    final LampungRegion resolved =
        LampungRegions.findByName(kabupaten) ?? LampungRegions.regions.first;

    _selectedManualKabupaten = resolved.nama;
    _selectedManualKecamatan = null;
    _detectedGpsKabupaten = null;
    _currentLocation = resolved.koordinat;
    _isUsingGps = false;
    _isUsingSavedHome = false;
    _locationMessage =
        'Menggunakan titik acuan ${resolved.nama} (${resolved.ibukota}).';

    _sortSchoolsByDistance();
    _notifySafely();
  }

  /// Mengatur lokasi pengguna menggunakan titik koordinat fallback kecamatan
  /// di Kota Bandar Lampung dari [PpdbConstants.koordinatFallbackKecamatan]
  /// dan mengurutkan ulang sekolah.
  void setFallbackKecamatan(String kecamatan) {
    final String resolvedKecamatan =
        PpdbConstants.koordinatFallbackKecamatan.containsKey(kecamatan)
            ? kecamatan
            : PpdbConstants.defaultKecamatanFallback;

    _selectedFallbackKecamatan = resolvedKecamatan;
    _selectedManualKecamatan = resolvedKecamatan;
    _selectedManualKabupaten = LampungRegions.defaultKabupaten;
    _detectedGpsKabupaten = null;
    _currentLocation = PpdbConstants.getKoordinatFallback(resolvedKecamatan);
    _isUsingGps = false;
    _isUsingSavedHome = false;
    _locationMessage =
        'Menggunakan titik acuan Kecamatan $resolvedKecamatan, Bandar Lampung.';

    _sortSchoolsByDistance();
    _notifySafely();
  }

  /// Mengatur koordinat lokasi pengguna secara manual dan mengurutkan ulang sekolah.
  void setCustomLocation(
    KoordinatLokasi koordinat, {
    bool isGps = false,
    String? message,
  }) {
    _currentLocation = koordinat;
    _isUsingGps = isGps;
    _isUsingSavedHome = false;
    _detectedGpsKabupaten = isGps
        ? LampungRegions.findNearestKabupaten(
            koordinat.latitude,
            koordinat.longitude,
          )
        : null;
    if (message != null) {
      _locationMessage = message;
    }
    _sortSchoolsByDistance();
    _notifySafely();
  }

  /// Mengubah filter jenjang aktif (`Semua`, `SD`, `SMP`, `SMA`, atau `SMK`).
  void setJenjangFilter(String jenjang) {
    final String normalized = daftarFilterJenjang.firstWhere(
      (String option) => option.toUpperCase() == jenjang.trim().toUpperCase(),
      orElse: () => filterSemua,
    );
    if (_selectedJenjang == normalized) return;
    _selectedJenjang = normalized;
    notifyListeners();
  }

  /// Mengubah kata kunci pencarian nama/wilayah sekolah.
  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  /// Mengatur ulang filter wilayah, jenjang, dan pencarian ke kondisi awal.
  Future<void> resetFilters() async {
    final bool kabupatenChanged = _selectedKabupaten != filterSemuaLampung;
    final bool localFilterChanged =
        _selectedJenjang != filterSemua || _searchQuery.isNotEmpty;

    if (!kabupatenChanged && !localFilterChanged) return;

    _selectedJenjang = filterSemua;
    _searchQuery = '';
    if (kabupatenChanged) {
      _selectedKabupaten = filterSemuaLampung;
      await loadSchools();
    } else {
      notifyListeners();
    }
  }

  /// Menambahkan atau menghapus [school] dari daftar komparasi (maksimal 2).
  /// Mengembalikan `true` jika perubahan berhasil dilakukan, atau `false` jika
  /// gagal menambahkan karena batas maksimal 2 sekolah telah tercapai.
  bool toggleCompareSchool(SchoolModel school) {
    final int existingIndex = _comparedSchools.indexWhere(
      (SchoolModel item) => item.idSchool == school.idSchool,
    );
    if (existingIndex >= 0) {
      _comparedSchools.removeAt(existingIndex);
      notifyListeners();
      return true;
    }

    if (_comparedSchools.length >= maxCompareSchools) {
      return false;
    }

    _schoolCacheById[school.idSchool] = school;
    _comparedSchools.add(school);
    notifyListeners();
    return true;
  }

  /// Menambahkan [school] ke daftar komparasi jika belum ada dan slot < 2.
  bool addSchoolToCompare(SchoolModel school) {
    if (isSchoolCompared(school.idSchool)) return true;
    if (_comparedSchools.length >= maxCompareSchools) return false;
    _schoolCacheById[school.idSchool] = school;
    _comparedSchools.add(school);
    notifyListeners();
    return true;
  }

  /// Mengganti sekolah dengan [oldIdSchool] pada daftar komparasi dengan
  /// [newSchool] tanpa mengubah urutan slotnya. Mengembalikan `false` jika
  /// [newSchool] sudah berada di slot komparasi lain.
  bool replaceComparedSchool(String oldIdSchool, SchoolModel newSchool) {
    if (oldIdSchool == newSchool.idSchool) return true;
    if (isSchoolCompared(newSchool.idSchool)) return false;

    final int index = _comparedSchools.indexWhere(
      (SchoolModel item) => item.idSchool == oldIdSchool,
    );
    if (index < 0) {
      return addSchoolToCompare(newSchool);
    }

    _schoolCacheById[newSchool.idSchool] = newSchool;
    _comparedSchools[index] = newSchool;
    notifyListeners();
    return true;
  }

  /// Menghapus sekolah berdasarkan [idSchool] dari daftar komparasi.
  void removeSchoolFromCompare(String idSchool) {
    final int beforeLength = _comparedSchools.length;
    _comparedSchools.removeWhere(
      (SchoolModel item) => item.idSchool == idSchool,
    );
    if (_comparedSchools.length != beforeLength) {
      notifyListeners();
    }
  }

  /// Mengosongkan daftar sekolah yang dipilih untuk dikomparasi.
  void clearComparedSchools() {
    if (_comparedSchools.isEmpty) return;
    _comparedSchools.clear();
    notifyListeners();
  }

  /// Menghitung jarak (dalam meter) dari [currentLocation] ke [school].
  double getDistanceMeters(SchoolModel school) {
    return HaversineCalculator.hitungJarakMeter(
      startLat: _currentLocation.latitude,
      startLng: _currentLocation.longitude,
      endLat: school.latitude,
      endLng: school.longitude,
    );
  }

  /// Menghitung jarak (dalam kilometer) dari [currentLocation] ke [school].
  double getDistanceKilometers(SchoolModel school) {
    return HaversineCalculator.meterKeKilometer(getDistanceMeters(school));
  }

  /// Menentukan kategori [StatusZonasi] untuk [school] berdasarkan jarak saat ini.
  StatusZonasi getStatusZonasi(SchoolModel school) {
    return HaversineCalculator.tentukanStatusZonasi(getDistanceMeters(school));
  }

  /// Mengembalikan teks jarak terformat (m / km) dari [currentLocation] ke [school].
  String getFormattedDistance(SchoolModel school) {
    return HaversineCalculator.formatJarak(getDistanceMeters(school));
  }

  /// Menjalankan evaluasi [SmartPathwayAdvisor] untuk [school] menggunakan
  /// jarak dari lokasi pengguna saat ini.
  RekomendasiJalurResult evaluatePathway({
    required SchoolModel school,
    required double rataRataRapor,
    required bool memilikiDokumenAfirmasi,
    required bool memilikiSuratMutasi,
  }) {
    return SmartPathwayAdvisor.evaluasi(
      sekolah: school,
      jarakMeter: getDistanceMeters(school),
      rataRataRapor: rataRataRapor,
      memilikiDokumenAfirmasi: memilikiDokumenAfirmasi,
      memilikiSuratMutasi: memilikiSuratMutasi,
    );
  }

  void _sortSchoolsByDistance() {
    _schools.sort((SchoolModel a, SchoolModel b) {
      final double distanceA = getDistanceMeters(a);
      final double distanceB = getDistanceMeters(b);
      final int compareDistance = distanceA.compareTo(distanceB);
      if (compareDistance != 0) return compareDistance;
      return a.namaSekolah.compareTo(b.namaSekolah);
    });
  }

  void _syncComparedSchools() {
    if (_comparedSchools.isEmpty) return;
    final List<SchoolModel> synced = <SchoolModel>[];
    for (final SchoolModel selected in _comparedSchools) {
      final SchoolModel? latest = getSchoolById(selected.idSchool);
      synced.add(latest ?? selected);
    }
    _comparedSchools
      ..clear()
      ..addAll(synced.take(maxCompareSchools));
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
