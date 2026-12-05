import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/cloudinary_constants.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/cloudinary_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/map_location_picker_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/cloudinary_photo_picker_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Formulir **Tambah Sekolah Baru** dan **Edit Sekolah** khusus Admin /
/// Operator Sekolah dengan validasi wajib dokumentasi foto gedung (`fotoUtama`)
/// dan galeri foto fasilitas via **Cloudinary**.
class AdminSchoolFormScreen extends StatefulWidget {
  const AdminSchoolFormScreen({
    super.key,
    this.existingSchool,
    this.enableNetworkTiles = true,
    this.cloudinaryService,
    this.imagePicker,
    this.locationService = const LocationService(),
  });

  /// Jika diisi, formulir terbuka pada mode **Edit Sekolah**.
  final SchoolModel? existingSchool;

  /// Mengaktifkan pemuatan ubin peta jaringan pada [MapLocationPickerScreen].
  /// Setel ke `false` pada `flutter test` agar bebas permintaan HTTP.
  final bool enableNetworkTiles;

  /// Layanan Cloudinary opsional untuk injeksi dependensi / pengujian.
  final CloudinaryService? cloudinaryService;

  /// Instance `ImagePicker` opsional untuk pengujian.
  final ImagePicker? imagePicker;

  /// Layanan GPS opsional untuk [MapLocationPickerScreen].
  final LocationService locationService;

  static const List<String> daftarAkreditasi = <String>['A', 'B', 'C'];

  /// Pesan validasi saat admin mencoba menyimpan tanpa foto utama gedung.
  static const String requiredPhotoErrorMessage =
      'Foto utama gedung sekolah wajib diunggah sebelum menyimpan data sekolah.';

  @override
  State<AdminSchoolFormScreen> createState() => _AdminSchoolFormScreenState();
}

class _AdminSchoolFormScreenState extends State<AdminSchoolFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _namaController;
  late final TextEditingController _npsnController;
  late final TextEditingController _kecamatanController;
  late final TextEditingController _alamatPoskoController;
  late final TextEditingController _passingGradeController;
  late final TextEditingController _kuotaZonasiController;
  late final TextEditingController _kuotaPrestasiController;
  late final TextEditingController _kuotaAfirmasiController;
  late final TextEditingController _kuotaMutasiController;
  late final TextEditingController _urlPortalController;
  late final TextEditingController _websiteResmiController;
  late final TextEditingController _kontakWaController;

  late String _selectedJenjang;
  late String _selectedStatus;
  late String _selectedAkreditasi;
  late String _selectedKabupaten;
  late double _latitude;
  late double _longitude;
  late bool _hasCustomCoordinates;

  late String _fotoUtamaUrl;
  String? _fotoUtamaError;
  late List<FacilityDocModel> _galeriFasilitas;
  late List<String> _nonGalleryFasilitas;

  bool _isSubmitting = false;

  bool get _isEditMode => widget.existingSchool != null;

  @override
  void initState() {
    super.initState();
    final SchoolModel? school = widget.existingSchool;

    _selectedJenjang = _normalizeOption(
      school?.jenjang,
      PpdbConstants.daftarJenjangSekolah,
      'SMA',
    );
    _selectedStatus = _normalizeOption(
      school?.status,
      PpdbConstants.daftarStatusSekolah,
      'Negeri',
    );
    _selectedAkreditasi = _normalizeOption(
      school?.akreditasi,
      AdminSchoolFormScreen.daftarAkreditasi,
      'A',
    );
    _selectedKabupaten = _normalizeOption(
      school?.kabupaten,
      LampungRegions.daftarKabupaten,
      LampungRegions.defaultKabupaten,
    );

    final KoordinatLokasi defaultCoord =
        LampungRegions.getKoordinat(_selectedKabupaten);
    if (school != null &&
        school.latitude != 0.0 &&
        school.longitude != 0.0 &&
        school.latitude.isFinite &&
        school.longitude.isFinite) {
      _latitude = school.latitude;
      _longitude = school.longitude;
      _hasCustomCoordinates = true;
    } else {
      _latitude = defaultCoord.latitude;
      _longitude = defaultCoord.longitude;
      _hasCustomCoordinates = false;
    }

    _namaController = TextEditingController(text: school?.namaSekolah ?? '');
    _npsnController = TextEditingController(text: school?.npsn ?? '');
    _kecamatanController = TextEditingController(text: school?.kecamatan ?? '');
    _alamatPoskoController =
        TextEditingController(text: school?.alamatPosko ?? '');
    _passingGradeController = TextEditingController(
      text: school != null
          ? school.passingGrade.toStringAsFixed(1)
          : '80.0',
    );
    _kuotaZonasiController = TextEditingController(
      text: '${school?.kuota[PpdbConstants.jalurZonasi] ?? 100}',
    );
    _kuotaPrestasiController = TextEditingController(
      text: '${school?.kuota[PpdbConstants.jalurPrestasi] ?? 45}',
    );
    _kuotaAfirmasiController = TextEditingController(
      text: '${school?.kuota[PpdbConstants.jalurAfirmasi] ?? 30}',
    );
    _kuotaMutasiController = TextEditingController(
      text: '${school?.kuota[PpdbConstants.jalurMutasi] ?? 15}',
    );
    _urlPortalController =
        TextEditingController(text: school?.urlPortalPpdb ?? '');
    _websiteResmiController =
        TextEditingController(text: school?.websiteResmi ?? '');
    _kontakWaController = TextEditingController(text: school?.kontakWa ?? '');

    _fotoUtamaUrl = school?.fotoUtama.trim() ?? '';
    _galeriFasilitas = List<FacilityDocModel>.from(
      school?.galeriFasilitas ?? const <FacilityDocModel>[],
    );

    // Simpan nama fasilitas teks lama yang tidak berasal dari item galeri
    // agar data komparasi tetap utuh namun penghapusan item galeri ikut
    // tersinkronisasi.
    final Set<String> galleryNamesLower = _galeriFasilitas
        .map((FacilityDocModel item) => item.nama.trim().toLowerCase())
        .where((String name) => name.isNotEmpty)
        .toSet();
    _nonGalleryFasilitas = (school?.fasilitas ?? const <String>[])
        .map((String name) => name.trim())
        .where(
          (String name) =>
              name.isNotEmpty &&
              !galleryNamesLower.contains(name.toLowerCase()),
        )
        .toList();
  }

  @override
  void dispose() {
    _namaController.dispose();
    _npsnController.dispose();
    _kecamatanController.dispose();
    _alamatPoskoController.dispose();
    _passingGradeController.dispose();
    _kuotaZonasiController.dispose();
    _kuotaPrestasiController.dispose();
    _kuotaAfirmasiController.dispose();
    _kuotaMutasiController.dispose();
    _urlPortalController.dispose();
    _websiteResmiController.dispose();
    _kontakWaController.dispose();
    super.dispose();
  }

  String _normalizeOption(
    String? raw,
    List<String> validOptions,
    String fallback,
  ) {
    final String trimmed = raw?.trim() ?? '';
    for (final String option in validOptions) {
      if (option.toLowerCase() == trimmed.toLowerCase()) {
        return option;
      }
    }
    return fallback;
  }

  static bool _isValidHttpUrl(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return false;
    return uri.scheme == 'http' || uri.scheme == 'https';
  }

  bool _isOnlineInContext() {
    try {
      return context.read<ConnectivityProvider>().isOnline;
    } on ProviderNotFoundException {
      return true;
    }
  }

  int _parseKuota(TextEditingController controller) {
    return int.tryParse(controller.text.trim()) ?? 0;
  }

  int get _liveTotalKuota =>
      _parseKuota(_kuotaZonasiController) +
      _parseKuota(_kuotaPrestasiController) +
      _parseKuota(_kuotaAfirmasiController) +
      _parseKuota(_kuotaMutasiController);

  /// Daftar nama fasilitas tersinkronisasi untuk tabel komparasi sekolah
  /// (`galeriFasilitas` + fasilitas teks non-galeri tanpa duplikat).
  List<String> get _syncedFasilitasNames {
    final List<String> result = <String>[];
    final Set<String> seenLower = <String>{};

    for (final String legacy in _nonGalleryFasilitas) {
      final String trimmed = legacy.trim();
      final String key = trimmed.toLowerCase();
      if (trimmed.isNotEmpty && seenLower.add(key)) {
        result.add(trimmed);
      }
    }
    for (final FacilityDocModel doc in _galeriFasilitas) {
      final String trimmed = doc.nama.trim();
      final String key = trimmed.toLowerCase();
      if (trimmed.isNotEmpty && seenLower.add(key)) {
        result.add(trimmed);
      }
    }
    return result;
  }

  void _handleKabupatenChanged(String? nextKabupaten) {
    if (nextKabupaten == null) return;
    setState(() {
      _selectedKabupaten = nextKabupaten;
      if (!_isEditMode && !_hasCustomCoordinates) {
        final KoordinatLokasi coord =
            LampungRegions.getKoordinat(nextKabupaten);
        _latitude = coord.latitude;
        _longitude = coord.longitude;
      }
    });
  }

  Future<void> _openMapCoordinatePicker() async {
    final LatLng? picked = await Navigator.of(context).push<LatLng>(
      MaterialPageRoute<LatLng>(
        builder: (BuildContext routeContext) => MapLocationPickerScreen(
          initialLat: _latitude,
          initialLng: _longitude,
          enableNetworkTiles: widget.enableNetworkTiles,
          locationService: widget.locationService,
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _latitude = picked.latitude;
      _longitude = picked.longitude;
      _hasCustomCoordinates = true;
    });
    _showSnackBar(
      'Koordinat diperbarui: '
      '${picked.latitude.toStringAsFixed(5)}, '
      '${picked.longitude.toStringAsFixed(5)}',
    );
  }

  Future<void> _openAddFacilityPhotoSheet() async {
    final FacilityDocModel? newFacility =
        await showModalBottomSheet<FacilityDocModel>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) {
        return _AddFacilityPhotoSheet(
          cloudinaryService: widget.cloudinaryService,
          imagePicker: widget.imagePicker,
        );
      },
    );

    if (newFacility == null || !mounted) return;
    setState(() {
      _galeriFasilitas.add(newFacility);
      // Hapus dari _nonGalleryFasilitas bila namanya sama agar kini terkelola
      // oleh item galeri berfoto.
      _nonGalleryFasilitas.removeWhere(
        (String name) =>
            name.trim().toLowerCase() == newFacility.nama.trim().toLowerCase(),
      );
    });
    _showSnackBar('Foto fasilitas "${newFacility.nama}" ditambahkan.');
  }

  void _removeFacilityAt(int index) {
    if (index < 0 || index >= _galeriFasilitas.length) return;
    final FacilityDocModel removed = _galeriFasilitas[index];
    setState(() {
      _galeriFasilitas.removeAt(index);
    });
    _showSnackBar('Fasilitas "${removed.nama}" dihapus dari galeri.');
  }

  String? _validateOptionalUrl(String? value, String label) {
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return null;
    if (!_isValidHttpUrl(trimmed)) {
      return '$label harus diawali https:// atau http://';
    }
    return null;
  }

  String? _validateKuota(String? value, String jalur) {
    final String trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) return 'Isi kuota $jalur (min. 0)';
    final int? parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 0) return 'Angka kuota tidak valid';
    return null;
  }

  String? _validateFotoUtamaValue(String url) {
    final String trimmed = url.trim();
    if (trimmed.isEmpty) {
      return AdminSchoolFormScreen.requiredPhotoErrorMessage;
    }
    if (!_isValidHttpUrl(trimmed)) {
      return 'URL foto utama tidak valid. Gunakan foto hasil unggah Cloudinary atau tautan https://.';
    }
    return null;
  }

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;

    final bool formValid = _formKey.currentState?.validate() ?? false;
    final String? photoError = _validateFotoUtamaValue(_fotoUtamaUrl);

    setState(() {
      _fotoUtamaError = photoError;
    });

    if (!formValid || photoError != null) {
      _showSnackBar(
        photoError != null && formValid
            ? photoError
            : 'Periksa kembali isian formulir dan pastikan foto utama gedung sudah diunggah.',
        isError: true,
      );
      return;
    }

    if (!_isOnlineInContext()) {
      await showOfflineWarning(
        context,
        actionName: 'Simpan Data Sekolah',
      );
      return;
    }

    final String trimmedFotoUtama = _fotoUtamaUrl.trim();
    final bool isVerifiedPhoto =
        SchoolModel.isCloudinaryPhotoUrl(trimmedFotoUtama);
    final double parsedPassingGrade =
        double.tryParse(_passingGradeController.text.trim().replaceAll(',', '.')) ??
            0.0;

    final SchoolModel payload = SchoolModel(
      idSchool: widget.existingSchool?.idSchool ?? '',
      namaSekolah: _namaController.text.trim(),
      npsn: _npsnController.text.trim(),
      jenjang: _selectedJenjang,
      status: _selectedStatus,
      akreditasi: _selectedAkreditasi,
      kabupaten: _selectedKabupaten,
      kecamatan: _kecamatanController.text.trim(),
      alamatPosko: _alamatPoskoController.text.trim(),
      latitude: _latitude,
      longitude: _longitude,
      passingGrade: parsedPassingGrade.clamp(0.0, 100.0),
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: _parseKuota(_kuotaZonasiController),
        PpdbConstants.jalurPrestasi: _parseKuota(_kuotaPrestasiController),
        PpdbConstants.jalurAfirmasi: _parseKuota(_kuotaAfirmasiController),
        PpdbConstants.jalurMutasi: _parseKuota(_kuotaMutasiController),
      },
      urlPortalPpdb: _urlPortalController.text.trim(),
      websiteResmi: _websiteResmiController.text.trim(),
      kontakWa: _kontakWaController.text.trim(),
      fotoUtama: trimmedFotoUtama,
      galeriFasilitas: List<FacilityDocModel>.from(_galeriFasilitas),
      fasilitas: _syncedFasilitasNames,
      isPhotoVerified: isVerifiedPhoto,
    );

    setState(() => _isSubmitting = true);

    final SchoolProvider schoolProvider = context.read<SchoolProvider>();
    final SchoolModel? saved = await schoolProvider.saveSchool(payload);

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (saved != null) {
      _showSnackBar(
        _isEditMode
            ? 'Data "${saved.namaSekolah}" berhasil diperbarui.'
            : 'Sekolah "${saved.namaSekolah}" berhasil ditambahkan.',
      );
      Navigator.of(context).pop<SchoolModel>(saved);
    } else {
      _showSnackBar(
        schoolProvider.errorMessage ?? 'Gagal menyimpan data sekolah.',
        isError: true,
      );
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? AppTheme.statusBerisiko : AppTheme.statusAman,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<String> syncedFasilitas = _syncedFasilitasNames;
    final String nearestRegion =
        LampungRegions.findNearestKabupaten(_latitude, _longitude);

    return Scaffold(
      key: const Key('admin_school_form_screen'),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(_isEditMode ? 'Edit Data Sekolah' : 'Tambah Sekolah Baru'),
            Text(
              _isEditMode
                  ? widget.existingSchool!.namaSekolah
                  : 'Direktori Resmi Provinsi Lampung',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          key: const Key('admin_school_form_list_view'),
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: <Widget>[
            // =================================================================
            // BAGIAN 1: Identitas & Wilayah Sekolah
            // =================================================================
            _FormSectionCard(
              stepNumber: '1',
              title: 'Identitas & Wilayah Sekolah',
              subtitle: 'Lengkapi nama resmi, NPSN, jenjang, dan kabupaten/kota.',
              icon: Icons.school_outlined,
              children: <Widget>[
                TextFormField(
                  key: const Key('admin_school_nama_field'),
                  controller: _namaController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama Sekolah *',
                    hintText: 'Contoh: SMAN 3 Metro',
                    prefixIcon: Icon(Icons.apartment_rounded, size: 20),
                  ),
                  validator: (String? value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama sekolah wajib diisi.';
                    }
                    if (value.trim().length < 3) {
                      return 'Nama sekolah minimal 3 karakter.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('admin_school_npsn_field'),
                  controller: _npsnController,
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(8),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'NPSN (Opsional, 8 digit)',
                    hintText: 'Contoh: 10807060',
                    prefixIcon: Icon(Icons.badge_outlined, size: 20),
                  ),
                  validator: (String? value) {
                    final String trimmed = value?.trim() ?? '';
                    if (trimmed.isEmpty) return null;
                    if (!RegExp(r'^\d{8}$').hasMatch(trimmed)) {
                      return 'NPSN harus terdiri dari tepat 8 digit angka.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: const Key('admin_school_jenjang_dropdown'),
                        initialValue: _selectedJenjang,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Jenjang *',
                        ),
                        items: PpdbConstants.daftarJenjangSekolah
                            .map(
                              (String item) => DropdownMenuItem<String>(
                                value: item,
                                child: Text(item),
                              ),
                            )
                            .toList(),
                        onChanged: (String? value) {
                          if (value != null) {
                            setState(() => _selectedJenjang = value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        key: const Key('admin_school_status_dropdown'),
                        initialValue: _selectedStatus,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Status *',
                        ),
                        items: PpdbConstants.daftarStatusSekolah
                            .map(
                              (String item) => DropdownMenuItem<String>(
                                value: item,
                                child: Text(item),
                              ),
                            )
                            .toList(),
                        onChanged: (String? value) {
                          if (value != null) {
                            setState(() => _selectedStatus = value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 88,
                      child: DropdownButtonFormField<String>(
                        key: const Key('admin_school_akreditasi_dropdown'),
                        initialValue: _selectedAkreditasi,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Akred. *',
                        ),
                        items: AdminSchoolFormScreen.daftarAkreditasi
                            .map(
                              (String item) => DropdownMenuItem<String>(
                                value: item,
                                child: Text(item),
                              ),
                            )
                            .toList(),
                        onChanged: (String? value) {
                          if (value != null) {
                            setState(() => _selectedAkreditasi = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: const Key('admin_school_kabupaten_dropdown'),
                  initialValue: _selectedKabupaten,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Kabupaten / Kota (Provinsi Lampung) *',
                    prefixIcon: Icon(Icons.location_city_outlined, size: 20),
                  ),
                  items: LampungRegions.daftarKabupaten
                      .map(
                        (String region) => DropdownMenuItem<String>(
                          value: region,
                          child: Text(
                            region,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: _handleKabupatenChanged,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('admin_school_kecamatan_field'),
                  controller: _kecamatanController,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Kecamatan',
                    hintText: 'Contoh: Metro Pusat / Kedaton',
                    prefixIcon: Icon(Icons.map_outlined, size: 20),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('admin_school_alamat_field'),
                  controller: _alamatPoskoController,
                  maxLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Alamat Posko PPDB *',
                    hintText: 'Jl. Pendidikan No. 1, Kel. ..., Kec. ...',
                    prefixIcon: Icon(Icons.place_outlined, size: 20),
                    alignLabelWithHint: true,
                  ),
                  validator: (String? value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Alamat posko PPDB wajib diisi.';
                    }
                    return null;
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),

            // =================================================================
            // BAGIAN 2: Koordinat Lokasi Presisi
            // =================================================================
            _FormSectionCard(
              stepNumber: '2',
              title: 'Koordinat Lokasi Presisi',
              subtitle:
                  'Digunakan untuk perhitungan jarak Haversine & radar zonasi.',
              icon: Icons.pin_drop_outlined,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceBackground,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.dividerColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _CoordReadout(
                              label: 'Latitude',
                              valueKey: const Key('admin_school_lat_text'),
                              value: _latitude.toStringAsFixed(6),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _CoordReadout(
                              label: 'Longitude',
                              valueKey: const Key('admin_school_lng_text'),
                              value: _longitude.toStringAsFixed(6),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.near_me_outlined,
                            size: 14,
                            color: AppTheme.primaryBlue,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              _hasCustomCoordinates
                                  ? 'Titik peta aktif • Sekitar $nearestRegion'
                                  : 'Default pusat $_selectedKabupaten (disarankan pilih titik presisi di peta)',
                              style: theme.textTheme.bodySmall,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('admin_school_pick_map_button'),
                  onPressed: _openMapCoordinatePicker,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.add_location_alt_outlined, size: 20),
                  label: const Text('Pilih Titik di Peta'),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // =================================================================
            // BAGIAN 3: Daya Tampung & Portal
            // =================================================================
            _FormSectionCard(
              stepNumber: '3',
              title: 'Daya Tampung & Portal',
              subtitle:
                  'Atur passing grade, kuota 4 jalur PPDB, serta tautan resmi.',
              icon: Icons.groups_outlined,
              children: <Widget>[
                TextFormField(
                  key: const Key('admin_school_passing_grade_field'),
                  controller: _passingGradeController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Passing Grade (0–100) *',
                    hintText: 'Contoh: 86.5',
                    prefixIcon: Icon(Icons.grade_outlined, size: 20),
                  ),
                  validator: (String? value) {
                    final String trimmed =
                        (value ?? '').trim().replaceAll(',', '.');
                    final double? parsed = double.tryParse(trimmed);
                    if (parsed == null || parsed < 0 || parsed > 100) {
                      return 'Masukkan nilai passing grade antara 0 hingga 100.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'Kuota Penerimaan (4 Jalur)',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      key: const Key('admin_school_total_kuota_badge'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Total: $_liveTotalKuota kursi',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primaryDark,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextFormField(
                        key: const Key('admin_school_kuota_zonasi_field'),
                        controller: _kuotaZonasiController,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Kuota Zonasi',
                          isDense: true,
                        ),
                        validator: (String? v) => _validateKuota(v, 'Zonasi'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        key: const Key('admin_school_kuota_prestasi_field'),
                        controller: _kuotaPrestasiController,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Kuota Prestasi',
                          isDense: true,
                        ),
                        validator: (String? v) => _validateKuota(v, 'Prestasi'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextFormField(
                        key: const Key('admin_school_kuota_afirmasi_field'),
                        controller: _kuotaAfirmasiController,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Kuota Afirmasi',
                          isDense: true,
                        ),
                        validator: (String? v) => _validateKuota(v, 'Afirmasi'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        key: const Key('admin_school_kuota_mutasi_field'),
                        controller: _kuotaMutasiController,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Kuota Mutasi',
                          isDense: true,
                        ),
                        validator: (String? v) => _validateKuota(v, 'Mutasi'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('admin_school_portal_url_field'),
                  controller: _urlPortalController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'URL Portal Resmi PPDB',
                    hintText: 'https://lampung.spmb.id',
                    prefixIcon: Icon(Icons.public_rounded, size: 20),
                  ),
                  validator: (String? v) =>
                      _validateOptionalUrl(v, 'URL Portal PPDB'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('admin_school_website_field'),
                  controller: _websiteResmiController,
                  keyboardType: TextInputType.url,
                  decoration: const InputDecoration(
                    labelText: 'Website Resmi Sekolah (Opsional)',
                    hintText: 'https://sman1metro.sch.id',
                    prefixIcon: Icon(Icons.language_rounded, size: 20),
                  ),
                  validator: (String? v) =>
                      _validateOptionalUrl(v, 'Website resmi'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  key: const Key('admin_school_wa_field'),
                  controller: _kontakWaController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Kontak WA Resmi Panitia (Opsional)',
                    hintText: 'Contoh: 6281234567890 (kosongkan jika belum ada)',
                    helperText:
                        'Tidak wajib diisi jika sekolah belum merilis nomor resmi.',
                    prefixIcon: Icon(Icons.chat_outlined, size: 20),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // =================================================================
            // BAGIAN 4: Wajib Dokumentasi Foto Gedung & Galeri Fasilitas
            // =================================================================
            _FormSectionCard(
              stepNumber: '4',
              title: 'Wajib Dokumentasi Foto & Fasilitas',
              subtitle:
                  'Unggah foto asli gedung utama (wajib) dan foto fasilitas via Cloudinary.',
              icon: Icons.photo_camera_back_outlined,
              children: <Widget>[
                CloudinaryPhotoPickerWidget(
                  key: const Key('admin_school_main_photo_picker'),
                  label: 'Foto Utama Gedung Sekolah',
                  helperText:
                      'Wajib terisi. Foto dari Cloudinary (x4dvinpt) otomatis diberi lencana terverifikasi.',
                  isRequired: true,
                  imageUrl: _fotoUtamaUrl,
                  errorText: _fotoUtamaError,
                  folder: '${CloudinaryConstants.folder}/gedung',
                  uploadButtonLabel: _fotoUtamaUrl.isEmpty
                      ? 'Unggah Foto Gedung'
                      : 'Ganti Foto Gedung',
                  fallbackLabel: 'Foto utama gedung wajib diunggah',
                  cloudinaryService: widget.cloudinaryService,
                  imagePicker: widget.imagePicker,
                  onImageUrlChanged: (String newUrl) {
                    setState(() {
                      _fotoUtamaUrl = newUrl.trim();
                      if (_fotoUtamaUrl.isNotEmpty) {
                        _fotoUtamaError = null;
                      }
                    });
                  },
                ),
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 14),

                // Galeri Dokumentasi Foto Fasilitas
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Dokumentasi Foto Fasilitas (${_galeriFasilitas.length})',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Nama fasilitas otomatis disinkronkan ke tabel komparasi.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_galeriFasilitas.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppTheme.surfaceBackground,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.dividerColor),
                    ),
                    child: const Row(
                      children: <Widget>[
                        Icon(
                          Icons.collections_outlined,
                          color: AppTheme.textSecondary,
                          size: 20,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Belum ada foto fasilitas. Tambahkan dokumentasi Lab, Perpustakaan, Lapangan, dll.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Column(
                    children: _galeriFasilitas.asMap().entries.map(
                      (MapEntry<int, FacilityDocModel> entry) {
                        final int index = entry.key;
                        final FacilityDocModel doc = entry.value;
                        return Container(
                          key: Key('admin_facility_item_$index'),
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceBackground,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.dividerColor),
                          ),
                          child: Row(
                            children: <Widget>[
                              SchoolPhotoView(
                                imageUrl: doc.fotoUrl,
                                width: 64,
                                height: 64,
                                borderRadius: BorderRadius.circular(10),
                                showFallbackLabel: false,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Flexible(
                                          child: Text(
                                            doc.nama,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        if (doc.isCloudinaryVerified) ...<Widget>[
                                          const SizedBox(width: 4),
                                          const Icon(
                                            Icons.verified_rounded,
                                            size: 14,
                                            color: AppTheme.statusAman,
                                          ),
                                        ],
                                      ],
                                    ),
                                    if (doc.keterangan.isNotEmpty) ...<Widget>[
                                      const SizedBox(height: 2),
                                      Text(
                                        doc.keterangan,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              IconButton(
                                key: Key('admin_remove_facility_$index'),
                                tooltip: 'Hapus foto fasilitas',
                                onPressed: () => _removeFacilityAt(index),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppTheme.statusBerisiko,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ).toList(),
                  ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('admin_add_facility_photo_button'),
                  onPressed: _openAddFacilityPhotoSheet,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.secondaryDark,
                    side: const BorderSide(
                      color: AppTheme.secondaryGreen,
                      width: 1.25,
                    ),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('+ Tambah Foto Fasilitas'),
                ),

                if (syncedFasilitas.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    'Sinkronisasi daftar fasilitas (Komparasi):',
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: syncedFasilitas
                        .map(
                          (String item) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.secondaryContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              item,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppTheme.secondaryDark,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 20),

            // Tombol Simpan Data Sekolah
            FilledButton.icon(
              key: const Key('admin_school_save_button'),
              onPressed: _isSubmitting ? null : _handleSubmit,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.secondaryGreen,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
              ),
              icon: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label: Text(
                _isSubmitting ? 'Menyimpan Data...' : 'Simpan Data Sekolah',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FormSectionCard extends StatelessWidget {
  const _FormSectionCard({
    required this.stepNumber,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.children,
  });

  final String stepNumber;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: AppTheme.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    stepNumber,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(subtitle, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                Icon(icon, size: 20, color: AppTheme.primaryBlue),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _CoordReadout extends StatelessWidget {
  const _CoordReadout({
    required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.dividerColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            key: valueKey,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddFacilityPhotoSheet extends StatefulWidget {
  const _AddFacilityPhotoSheet({
    this.cloudinaryService,
    this.imagePicker,
  });

  final CloudinaryService? cloudinaryService;
  final ImagePicker? imagePicker;

  @override
  State<_AddFacilityPhotoSheet> createState() => _AddFacilityPhotoSheetState();
}

class _AddFacilityPhotoSheetState extends State<_AddFacilityPhotoSheet> {
  final GlobalKey<FormState> _sheetFormKey = GlobalKey<FormState>();
  final TextEditingController _namaController = TextEditingController();
  final TextEditingController _keteranganController = TextEditingController();
  String _fotoUrl = '';
  String? _fotoError;

  @override
  void dispose() {
    _namaController.dispose();
    _keteranganController.dispose();
    super.dispose();
  }

  void _handleAdd() {
    final bool formOk = _sheetFormKey.currentState?.validate() ?? false;
    final String trimmedUrl = _fotoUrl.trim();
    final Uri? parsedUri = Uri.tryParse(trimmedUrl);
    final bool urlOk = trimmedUrl.isNotEmpty &&
        parsedUri != null &&
        parsedUri.host.isNotEmpty &&
        (parsedUri.scheme == 'http' || parsedUri.scheme == 'https');

    setState(() {
      _fotoError = urlOk
          ? null
          : 'Unggah foto fasilitas atau masukkan URL foto yang valid.';
    });

    if (!formOk || !urlOk) return;

    Navigator.of(context).pop<FacilityDocModel>(
      FacilityDocModel(
        nama: _namaController.text.trim(),
        fotoUrl: trimmedUrl,
        keterangan: _keteranganController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _sheetFormKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Tambah Foto Fasilitas',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                'Foto dan nama fasilitas akan tampil di galeri profil & tabel komparasi.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 14),
              CloudinaryPhotoPickerWidget(
                key: const Key('admin_facility_photo_picker'),
                label: 'Foto Fasilitas',
                isRequired: true,
                previewHeight: 150,
                imageUrl: _fotoUrl,
                errorText: _fotoError,
                folder: '${CloudinaryConstants.folder}/fasilitas',
                uploadButtonLabel: 'Unggah Foto Fasilitas',
                fallbackLabel: 'Pilih foto fasilitas sekolah',
                cloudinaryService: widget.cloudinaryService,
                imagePicker: widget.imagePicker,
                onImageUrlChanged: (String url) {
                  setState(() {
                    _fotoUrl = url.trim();
                    if (_fotoUrl.isNotEmpty) _fotoError = null;
                  });
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('admin_facility_nama_field'),
                controller: _namaController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Fasilitas *',
                  hintText: 'Contoh: Lab Komputer, Perpustakaan, Masjid',
                  prefixIcon: Icon(Icons.category_outlined, size: 20),
                ),
                validator: (String? value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama fasilitas wajib diisi.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('admin_facility_keterangan_field'),
                controller: _keteranganController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Keterangan Singkat (Opsional)',
                  hintText: 'Contoh: 40 unit PC ber-AC dengan koneksi fiber optik',
                  prefixIcon: Icon(Icons.notes_rounded, size: 20),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      key: const Key('admin_facility_confirm_button'),
                      onPressed: _handleAdd,
                      icon: const Icon(Icons.add_circle_outline_rounded),
                      label: const Text('Tambahkan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
