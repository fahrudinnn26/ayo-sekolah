import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/map_location_picker_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_page_route.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/premium_icon_badge.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

bool _isOnlineSafely(BuildContext context) {
  try {
    return context.read<ConnectivityProvider>().isOnline;
  } on ProviderNotFoundException {
    return true;
  }
}

void _showRoleProfileSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  bool isSuccess = false,
}) {
  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: isError
          ? AppTheme.adaptiveError(context)
          : (isSuccess ? AppTheme.statusAman : null),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

List<Color> jenjangBadgeGradient(String jenjang) {
  switch (jenjang.trim().toUpperCase()) {
    case 'SD':
      return const <Color>[Color(0xFF0284C7), Color(0xFF38BDF8)];
    case 'SMP':
      return const <Color>[Color(0xFF059669), Color(0xFF10B981)];
    case 'SMA':
      return const <Color>[Color(0xFF0D9488), Color(0xFF2DD4BF)];
    case 'SMK':
      return const <Color>[Color(0xFF7C3AED), Color(0xFFA78BFA)];
    default:
      return const <Color>[Color(0xFF065F46), Color(0xFF10B981)];
  }
}

/// Membuka bottom sheet rapi untuk melengkapi / mengubah **Data Akademik Saya**
/// milik akun **Calon Siswa** (`role == 'siswa'`).
Future<bool> showStudentAcademicProfileSheet(BuildContext context) async {
  final AuthProvider authProvider = context.read<AuthProvider>();
  final AppUserModel? user = authProvider.currentUser;
  if (user == null || user.isGuest) return false;

  if (!_isOnlineSafely(context)) {
    await showOfflineWarning(
      context,
      actionName: 'Simpan Data Akademik',
    );
    return false;
  }

  final bool? saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext sheetContext) {
      return _StudentAcademicFormSheet(user: user);
    },
  );

  if (saved == true && context.mounted) {
    _showRoleProfileSnackBar(
      context,
      'Data akademik berhasil disimpan.',
      isSuccess: true,
    );
    return true;
  }
  return false;
}

/// Membuka modal bottom sheet untuk menambah atau mengubah profil anak pada
/// akun **Orang Tua / Wali** (`role == 'orang_tua'`).
Future<bool> showChildProfileFormSheet(
  BuildContext context, {
  ChildProfileModel? existingChild,
}) async {
  final AuthProvider authProvider = context.read<AuthProvider>();
  final AppUserModel? user = authProvider.currentUser;
  if (user == null || !user.isOrangTua) return false;

  if (!_isOnlineSafely(context)) {
    await showOfflineWarning(
      context,
      actionName:
          existingChild != null ? 'Ubah Profil Anak' : 'Tambah Profil Anak',
    );
    return false;
  }

  final bool? saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext sheetContext) {
      return _ChildProfileFormSheet(existingChild: existingChild);
    },
  );

  if (saved == true && context.mounted) {
    _showRoleProfileSnackBar(
      context,
      existingChild != null
          ? 'Profil anak berhasil diperbarui.'
          : 'Profil anak berhasil ditambahkan.',
      isSuccess: true,
    );
    return true;
  }
  return false;
}

/// Menampilkan dialog konfirmasi sebelum menghapus profil [child] milik akun
/// **Orang Tua / Wali**.
Future<bool> confirmAndDeleteChildProfile(
  BuildContext context,
  ChildProfileModel child,
) async {
  if (!_isOnlineSafely(context)) {
    await showOfflineWarning(
      context,
      actionName: 'Hapus Profil Anak',
    );
    return false;
  }

  final bool? confirmed = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        key: const Key('child_delete_confirm_dialog'),
        icon: const Center(
          child: PremiumIconBadge.rose(
            icon: Icons.person_remove_rounded,
            size: 46,
            borderRadius: 14,
            iconSize: 22,
          ),
        ),
        title: const Text('Hapus Profil Anak?'),
        content: Text(
          'Data profil "${child.nama}" (${child.jenjangTujuan} • Rapor '
          '${child.nilaiRapor.toStringAsFixed(1)}) akan dihapus dari daftar '
          'anak Anda.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            key: const Key('child_delete_confirm_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.statusBerisiko,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Hapus'),
          ),
        ],
      );
    },
  );

  if (confirmed != true || !context.mounted) return false;

  final AuthProvider authProvider = context.read<AuthProvider>();
  final bool deleted = await authProvider.deleteChildProfile(child.id);
  if (!context.mounted) return deleted;

  if (deleted) {
    HapticFeedback.lightImpact();
    _showRoleProfileSnackBar(
      context,
      'Profil "${child.nama}" berhasil dihapus.',
    );
  } else if (authProvider.errorMessage != null) {
    _showRoleProfileSnackBar(
      context,
      authProvider.errorMessage!,
      isError: true,
    );
  }
  return deleted;
}

/// Membuka modal manajemen cepat daftar anak (dipakai dari pintasan `+ Kelola`
/// pada tab Bandingkan maupun Simulasi).
Future<void> showManageChildrenSheet(BuildContext context) async {
  final AppUserModel? user = context.read<AuthProvider>().currentUser;
  if (user == null || !user.isOrangTua) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext sheetContext) {
      return const _ManageChildrenBottomSheet();
    },
  );
}

/// Membuka [MapLocationPickerScreen] untuk memilih pin lokasi rumah dan
/// menyimpannya langsung ke profil pengguna (`users/{uid}`).
Future<bool> pickAndSaveHomeLocationViaMap(
  BuildContext context, {
  bool enableNetworkTiles = true,
  bool isFamilyHome = false,
}) async {
  final AuthProvider authProvider = context.read<AuthProvider>();
  final SchoolProvider schoolProvider = context.read<SchoolProvider>();
  final AppUserModel? user = authProvider.currentUser;
  if (user == null || user.isGuest) return false;

  if (!_isOnlineSafely(context)) {
    await showOfflineWarning(
      context,
      actionName: 'Simpan Titik Rumah',
    );
    return false;
  }

  final double initLat =
      user.hasHomeLocation ? user.homeLat! : schoolProvider.currentLocation.latitude;
  final double initLng =
      user.hasHomeLocation ? user.homeLng! : schoolProvider.currentLocation.longitude;

  final LatLng? picked = await Navigator.of(context).push<LatLng>(
    AppPageRoute<LatLng>(
      builder: (BuildContext _) => MapLocationPickerScreen(
        initialLat: initLat,
        initialLng: initLng,
        enableNetworkTiles: enableNetworkTiles,
        title: isFamilyHome ? 'Pilih Lokasi Rumah Keluarga' : 'Pilih Lokasi Rumah',
        hintText: 'Geser peta atau ketuk titik lokasi rumah Anda',
      ),
    ),
  );

  if (picked == null || !context.mounted) return false;

  final String nearest = LampungRegions.findNearestKabupaten(
    picked.latitude,
    picked.longitude,
  );
  final String label = LampungRegions.shortLabel(nearest);
  final bool saved = await authProvider.updateHomeLocation(
    lat: picked.latitude,
    lng: picked.longitude,
    label: label,
  );

  if (!context.mounted) return saved;
  if (saved) {
    schoolProvider.setSavedHomeLocation(
      lat: picked.latitude,
      lng: picked.longitude,
      label: label,
      activateNow: true,
    );
    HapticFeedback.lightImpact();
    _showRoleProfileSnackBar(
      context,
      'Titik lokasi rumah disimpan ($label).',
      isSuccess: true,
    );
  } else if (authProvider.errorMessage != null) {
    _showRoleProfileSnackBar(
      context,
      authProvider.errorMessage!,
      isError: true,
    );
  }
  return saved;
}

/// Mengambil posisi GPS saat ini lalu menyimpannya sebagai titik lokasi rumah
/// pengguna (`users/{uid}`).
Future<bool> saveCurrentGpsAsHomeLocation(
  BuildContext context, {
  bool isFamilyHome = false,
}) async {
  final AuthProvider authProvider = context.read<AuthProvider>();
  final SchoolProvider schoolProvider = context.read<SchoolProvider>();
  final AppUserModel? user = authProvider.currentUser;
  if (user == null || user.isGuest) return false;

  if (!_isOnlineSafely(context)) {
    await showOfflineWarning(
      context,
      actionName: 'Simpan Titik Rumah GPS',
    );
    return false;
  }

  final LocationResult result = await schoolProvider.detectUserLocation();
  if (!context.mounted) return false;

  if (!result.isSuccess || result.koordinat == null) {
    _showRoleProfileSnackBar(
      context,
      result.pesan,
      isError: true,
    );
    return false;
  }

  final double lat = result.koordinat!.latitude;
  final double lng = result.koordinat!.longitude;
  final String nearest = LampungRegions.findNearestKabupaten(lat, lng);
  final String label = LampungRegions.shortLabel(nearest);

  final bool saved = await authProvider.updateHomeLocation(
    lat: lat,
    lng: lng,
    label: label,
  );
  if (!context.mounted) return saved;

  if (saved) {
    schoolProvider.setSavedHomeLocation(
      lat: lat,
      lng: lng,
      label: label,
      activateNow: true,
    );
    HapticFeedback.lightImpact();
    _showRoleProfileSnackBar(
      context,
      isFamilyHome
          ? 'Lokasi rumah keluarga diperbarui dari GPS ($label).'
          : 'Lokasi rumah diperbarui dari GPS ($label).',
      isSuccess: true,
    );
  } else if (authProvider.errorMessage != null) {
    _showRoleProfileSnackBar(
      context,
      authProvider.errorMessage!,
      isError: true,
    );
  }
  return saved;
}

/// Dialog singkat untuk mengubah nama/label titik lokasi rumah tersimpan.
Future<bool> showEditHomeLabelDialog(BuildContext context) async {
  final AuthProvider authProvider = context.read<AuthProvider>();
  final AppUserModel? user = authProvider.currentUser;
  if (user == null || user.isGuest || !user.hasHomeLocation) return false;

  if (!_isOnlineSafely(context)) {
    await showOfflineWarning(
      context,
      actionName: 'Ubah Label Rumah',
    );
    return false;
  }

  final TextEditingController controller = TextEditingController(
    text: user.homeLabel,
  );
  final String? nextLabel = await showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        title: const Text('Label Lokasi Rumah'),
        content: TextField(
          key: const Key('home_label_textfield'),
          controller: controller,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nama singkat alamat',
            hintText: 'Contoh: Kedaton, Bandar Lampung',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            key: const Key('home_label_save_button'),
            onPressed: () =>
                Navigator.of(dialogContext).pop(controller.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      );
    },
  );
  controller.dispose();

  if (nextLabel == null || !context.mounted) return false;

  final bool saved = await authProvider.updateHomeLocation(
    lat: user.homeLat!,
    lng: user.homeLng!,
    label: nextLabel,
  );
  if (!context.mounted) return saved;
  if (saved) {
    try {
      context.read<SchoolProvider>().setSavedHomeLocation(
            lat: user.homeLat!,
            lng: user.homeLng!,
            label: nextLabel,
            activateNow: true,
          );
    } on ProviderNotFoundException {
      // Aman bila dijalankan terpisah tanpa SchoolProvider.
    }
    _showRoleProfileSnackBar(
      context,
      'Label lokasi rumah diperbarui.',
      isSuccess: true,
    );
  } else if (authProvider.errorMessage != null) {
    _showRoleProfileSnackBar(
      context,
      authProvider.errorMessage!,
      isError: true,
    );
  }
  return saved;
}

class _StudentAcademicFormSheet extends StatefulWidget {
  const _StudentAcademicFormSheet({required this.user});

  final AppUserModel user;

  @override
  State<_StudentAcademicFormSheet> createState() =>
      _StudentAcademicFormSheetState();
}

class _StudentAcademicFormSheetState extends State<_StudentAcademicFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nisnController;
  late final TextEditingController _raporController;

  late String _jenjangTujuan;
  late double _nilaiRapor;
  late bool _isAfirmasi;
  late bool _isMutasi;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nisnController = TextEditingController(text: widget.user.nisn);
    _nilaiRapor =
        widget.user.nilaiRapor ?? ChildProfileModel.defaultNilaiRapor;
    _raporController = TextEditingController(
      text: _nilaiRapor.toStringAsFixed(1),
    );
    _jenjangTujuan =
        ChildProfileModel.normalizeJenjang(widget.user.jenjangTujuan);
    _isAfirmasi = widget.user.isAfirmasi;
    _isMutasi = widget.user.isMutasi;
  }

  @override
  void dispose() {
    _nisnController.dispose();
    _raporController.dispose();
    super.dispose();
  }

  void _onSliderChanged(double value) {
    final double rounded = (value * 2).round() / 2.0;
    final String formatted = rounded.toStringAsFixed(1);
    setState(() => _nilaiRapor = rounded);
    if (_raporController.text != formatted) {
      _raporController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  void _onRaporTextChanged(String raw) {
    final double? parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (parsed == null) return;
    setState(() => _nilaiRapor = parsed.clamp(0.0, 100.0));
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final double parsedRapor = double.parse(
      _raporController.text.trim().replaceAll(',', '.'),
    ).clamp(0.0, 100.0);

    setState(() => _isSaving = true);
    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool ok = await authProvider.updateStudentAcademicProfile(
      nisn: _nisnController.text.trim(),
      jenjangTujuan: _jenjangTujuan,
      nilaiRapor: parsedRapor,
      isAfirmasi: _isAfirmasi,
      isMutasi: _isMutasi,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (ok) {
      HapticFeedback.lightImpact();
      Navigator.of(context).pop(true);
    } else if (authProvider.errorMessage != null) {
      _showRoleProfileSnackBar(
        context,
        authProvider.errorMessage!,
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      key: const Key('student_academic_form_sheet'),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const PremiumIconBadge.sky(
                    icon: Icons.school_rounded,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Data Akademik Saya',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Otomatis mengisi cek peluang & simulasi daftar',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // NISN (opsional atau tepat 10 digit)
              TextFormField(
                key: const Key('student_academic_nisn_field'),
                controller: _nisnController,
                keyboardType: TextInputType.number,
                maxLength: 10,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: const InputDecoration(
                  labelText: 'NISN (10 digit, opsional)',
                  hintText: 'Contoh: 0091234567',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (String? value) {
                  final String trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) return null;
                  if (!RegExp(r'^\d{10}$').hasMatch(trimmed)) {
                    return 'NISN harus tepat 10 digit angka.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),

              // Jenjang Tujuan
              Text(
                'Jenjang Tujuan',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ChildProfileModel.validJenjang.map((String jenjang) {
                  final bool selected = _jenjangTujuan == jenjang;
                  return ChoiceChip(
                    key: Key('student_academic_jenjang_$jenjang'),
                    label: Text(jenjang),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: colorScheme.primary,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                    onSelected: (_) => setState(() => _jenjangTujuan = jenjang),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Nilai Rapor + Slider
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Rata-Rata Nilai Rapor',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 92,
                    child: TextFormField(
                      key: const Key('student_academic_rapor_field'),
                      controller: _raporController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.center,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      onChanged: _onRaporTextChanged,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                      ),
                      validator: (String? value) {
                        final double? parsed = double.tryParse(
                          (value ?? '').trim().replaceAll(',', '.'),
                        );
                        if (parsed == null || parsed < 0 || parsed > 100) {
                          return '0–100';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              Slider(
                value: _nilaiRapor.clamp(0.0, 100.0),
                min: 0,
                max: 100,
                divisions: 200,
                label: _nilaiRapor.toStringAsFixed(1),
                onChanged: _onSliderChanged,
              ),
              const SizedBox(height: 6),

              // Syarat Jalur Khusus
              Material(
                color: AppTheme.adaptiveSubtleSurface(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: <Widget>[
                    SwitchListTile(
                      key: const Key('student_academic_afirmasi_switch'),
                      value: _isAfirmasi,
                      onChanged: (bool v) => setState(() => _isAfirmasi = v),
                      title: const Text(
                        'Memenuhi Jalur Afirmasi',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: const Text(
                        'Punya kartu KIP / PKH / terdaftar DTKS aktif',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      key: const Key('student_academic_mutasi_switch'),
                      value: _isMutasi,
                      onChanged: (bool v) => setState(() => _isMutasi = v),
                      title: const Text(
                        'Memenuhi Jalur Mutasi',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: const Text(
                        'Punya surat pindah tugas resmi orang tua/wali',
                        style: TextStyle(fontSize: 11.5),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      key: const Key('student_academic_save_button'),
                      onPressed: _isSaving ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: _isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_rounded, size: 18),
                      label: const Text('Simpan Data'),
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

class _ChildProfileFormSheet extends StatefulWidget {
  const _ChildProfileFormSheet({this.existingChild});

  final ChildProfileModel? existingChild;

  @override
  State<_ChildProfileFormSheet> createState() => _ChildProfileFormSheetState();
}

class _ChildProfileFormSheetState extends State<_ChildProfileFormSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late final TextEditingController _nisnController;
  late final TextEditingController _raporController;

  late String _jenjangTujuan;
  late double _nilaiRapor;
  late bool _isAfirmasi;
  late bool _isMutasi;
  bool _isSaving = false;

  bool get _isEditing => widget.existingChild != null;

  @override
  void initState() {
    super.initState();
    final ChildProfileModel? existing = widget.existingChild;
    _namaController = TextEditingController(text: existing?.nama ?? '');
    _nisnController = TextEditingController(text: existing?.nisn ?? '');
    _nilaiRapor =
        existing?.nilaiRapor ?? ChildProfileModel.defaultNilaiRapor;
    _raporController = TextEditingController(
      text: _nilaiRapor.toStringAsFixed(1),
    );
    _jenjangTujuan = ChildProfileModel.normalizeJenjang(
      existing?.jenjangTujuan,
    );
    _isAfirmasi = existing?.isAfirmasi ?? false;
    _isMutasi = existing?.isMutasi ?? false;
  }

  @override
  void dispose() {
    _namaController.dispose();
    _nisnController.dispose();
    _raporController.dispose();
    super.dispose();
  }

  void _onSliderChanged(double value) {
    final double rounded = (value * 2).round() / 2.0;
    final String formatted = rounded.toStringAsFixed(1);
    setState(() => _nilaiRapor = rounded);
    if (_raporController.text != formatted) {
      _raporController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  void _onRaporTextChanged(String raw) {
    final double? parsed = double.tryParse(raw.trim().replaceAll(',', '.'));
    if (parsed == null) return;
    setState(() => _nilaiRapor = parsed.clamp(0.0, 100.0));
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final double parsedRapor = double.parse(
      _raporController.text.trim().replaceAll(',', '.'),
    ).clamp(0.0, 100.0);

    final ChildProfileModel payload = ChildProfileModel(
      id: widget.existingChild?.id ??
          'child_${DateTime.now().microsecondsSinceEpoch}',
      nama: _namaController.text.trim(),
      nisn: _nisnController.text.trim(),
      jenjangTujuan: _jenjangTujuan,
      nilaiRapor: parsedRapor,
      isAfirmasi: _isAfirmasi,
      isMutasi: _isMutasi,
    );

    setState(() => _isSaving = true);
    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool ok = await authProvider.saveChildProfile(payload);

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (ok) {
      HapticFeedback.lightImpact();
      Navigator.of(context).pop(true);
    } else if (authProvider.errorMessage != null) {
      _showRoleProfileSnackBar(
        context,
        authProvider.errorMessage!,
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      key: const Key('child_profile_form_sheet'),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 2, 20, 24),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const PremiumIconBadge.emerald(
                    icon: Icons.child_care_rounded,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _isEditing ? 'Edit Profil Anak' : 'Tambah Profil Anak',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Bisa dipilih otomatis di tab Bandingkan & Simulasi',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Nama Anak
              TextFormField(
                key: const Key('child_form_nama_field'),
                controller: _namaController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nama Anak',
                  hintText: 'Contoh: Andi Pratama',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (String? value) {
                  final String trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) return 'Nama anak wajib diisi.';
                  if (trimmed.length < 2) return 'Minimal 2 karakter.';
                  return null;
                },
              ),
              const SizedBox(height: 12),

              // NISN
              TextFormField(
                key: const Key('child_form_nisn_field'),
                controller: _nisnController,
                keyboardType: TextInputType.number,
                maxLength: 10,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: const InputDecoration(
                  labelText: 'NISN (10 digit, opsional)',
                  hintText: 'Contoh: 0091234567',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (String? value) {
                  final String trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) return null;
                  if (!RegExp(r'^\d{10}$').hasMatch(trimmed)) {
                    return 'NISN harus tepat 10 digit angka.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),

              // Jenjang Tujuan
              Text(
                'Jenjang Tujuan',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: ChildProfileModel.validJenjang.map((String jenjang) {
                  final bool selected = _jenjangTujuan == jenjang;
                  return ChoiceChip(
                    key: Key('child_form_jenjang_$jenjang'),
                    label: Text(jenjang),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: colorScheme.primary,
                    labelStyle: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                    onSelected: (_) => setState(() => _jenjangTujuan = jenjang),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),

              // Nilai Rapor + Slider
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'Rata-Rata Nilai Rapor',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 92,
                    child: TextFormField(
                      key: const Key('child_form_rapor_field'),
                      controller: _raporController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.center,
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      onChanged: _onRaporTextChanged,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 10,
                        ),
                      ),
                      validator: (String? value) {
                        final double? parsed = double.tryParse(
                          (value ?? '').trim().replaceAll(',', '.'),
                        );
                        if (parsed == null || parsed < 0 || parsed > 100) {
                          return '0–100';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              Slider(
                value: _nilaiRapor.clamp(0.0, 100.0),
                min: 0,
                max: 100,
                divisions: 200,
                label: _nilaiRapor.toStringAsFixed(1),
                onChanged: _onSliderChanged,
              ),
              const SizedBox(height: 6),

              // Toggle Afirmasi & Mutasi
              Material(
                color: AppTheme.adaptiveSubtleSurface(context),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppTheme.radiusMd),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: <Widget>[
                    SwitchListTile(
                      key: const Key('child_form_afirmasi_switch'),
                      value: _isAfirmasi,
                      onChanged: (bool v) => setState(() => _isAfirmasi = v),
                      title: const Text(
                        'Syarat Afirmasi (KIP/PKH/DTKS)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      key: const Key('child_form_mutasi_switch'),
                      value: _isMutasi,
                      onChanged: (bool v) => setState(() => _isMutasi = v),
                      title: const Text(
                        'Syarat Mutasi (Pindah Tugas)',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(false),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      key: const Key('child_form_save_button'),
                      onPressed: _isSaving ? null : _submit,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: _isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_rounded, size: 18),
                      label: Text(_isEditing ? 'Simpan Perubahan' : 'Simpan Anak'),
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

class _ManageChildrenBottomSheet extends StatelessWidget {
  const _ManageChildrenBottomSheet();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final List<ChildProfileModel> children =
        authProvider.currentUser?.children ?? const <ChildProfileModel>[];
    final String? activeId = authProvider.activeChildId;

    return Padding(
      key: const Key('manage_children_sheet'),
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Kelola Daftar Anak',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => showChildProfileFormSheet(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Tambah'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (children.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'Belum ada data anak. Ketuk Tambah untuk mulai menambahkan.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall,
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: children.length,
                separatorBuilder: (_, int _) => const Divider(height: 1),
                itemBuilder: (BuildContext itemContext, int index) {
                  final ChildProfileModel child = children[index];
                  final bool isActive = child.id == activeId;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    selected: isActive,
                    leading: PremiumIconBadge(
                      icon: Icons.school_rounded,
                      label: child.jenjangTujuan,
                      gradientColors: jenjangBadgeGradient(child.jenjangTujuan),
                      size: 38,
                    ),
                    title: Text(
                      child.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      'Rapor ${child.nilaiRapor.toStringAsFixed(1)}'
                      '${child.isAfirmasi ? ' • Afirmasi' : ''}'
                      '${child.isMutasi ? ' • Mutasi' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        IconButton(
                          tooltip: 'Edit ${child.nama}',
                          onPressed: () => showChildProfileFormSheet(
                            context,
                            existingChild: child,
                          ),
                          icon: Icon(
                            Icons.edit_outlined,
                            size: 20,
                            color: colorScheme.primary,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Hapus ${child.nama}',
                          onPressed: () =>
                              confirmAndDeleteChildProfile(context, child),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: AppTheme.adaptiveError(context),
                          ),
                        ),
                      ],
                    ),
                    onTap: () {
                      authProvider.selectActiveChild(child.id);
                      Navigator.of(context).pop();
                    },
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
