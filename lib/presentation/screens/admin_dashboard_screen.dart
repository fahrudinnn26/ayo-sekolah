import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/registration_draft_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/cloudinary_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/admin_school_form_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Dashboard **Admin / Operator Sekolah** dengan proteksi peran
/// (`AuthProvider.currentUser?.isAdmin == true`) dan 2 tab utama:
/// 1. **Kelola Sekolah**: ringkasan angka se-Lampung, pencarian & filter 15
///    Kabupaten/Kota, tambah/edit (`AdminSchoolFormScreen`), dan hapus sekolah.
/// 2. **Validasi Draf PPDB**: pantau seluruh draf simulasi pendaftar dari
///    [SandboxProvider], filter tahap 1–4, dan validasi status + catatan
///    operator.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({
    super.key,
    this.initialTabIndex = 0,
    this.enableNetworkTiles = true,
    this.cloudinaryService,
    this.imagePicker,
    this.locationService = const LocationService(),
  });

  /// Indeks tab awal (`0` = Kelola Sekolah, `1` = Validasi Draf PPDB).
  final int initialTabIndex;

  /// Meneruskan flag pemuatan ubin peta jaringan ke formulir & map picker agar
  /// aman saat dijalankan di `flutter test`.
  final bool enableNetworkTiles;

  /// Layanan Cloudinary opsional untuk injeksi dependensi / pengujian.
  final CloudinaryService? cloudinaryService;

  /// Instance `ImagePicker` opsional untuk pengujian.
  final ImagePicker? imagePicker;

  /// Layanan GPS opsional untuk [AdminSchoolFormScreen].
  final LocationService locationService;

  /// Label status seleksi khusus tampilan validasi operator (tahap 1–4).
  static String operatorStageLabel(int statusSeleksi) {
    switch (statusSeleksi) {
      case PpdbConstants.statusDrafTersimpan:
        return 'Draf Tersimpan';
      case PpdbConstants.statusKelengkapanBerkas:
        return 'Kelengkapan Berkas';
      case PpdbConstants.statusSiapVerifikasi:
        return 'Siap Verifikasi';
      case PpdbConstants.statusTerkirimSimulasi:
        return 'Terverifikasi / Selesai';
      default:
        return PpdbConstants.getLabelStatusSeleksi(statusSeleksi);
    }
  }

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final TextEditingController _schoolSearchController = TextEditingController();
  String _schoolSearchQuery = '';
  String _selectedKabupatenFilter = LampungRegions.semuaLampung;
  int? _selectedDraftStatusFilter; // null = Semua, 1..4 = Tahap tertentu
  bool _hasTriggeredInitialLoad = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _hasTriggeredInitialLoad) return;
      final AppUserModel? user = _readCurrentUser(listen: false);
      if (user == null || !user.isAdmin) return;
      _hasTriggeredInitialLoad = true;
      _loadInitialAdminData();
    });
  }

  @override
  void dispose() {
    _schoolSearchController.dispose();
    super.dispose();
  }

  AppUserModel? _readCurrentUser({required bool listen}) {
    try {
      return listen
          ? context.select<AuthProvider, AppUserModel?>(
              (AuthProvider provider) => provider.currentUser,
            )
          : context.read<AuthProvider>().currentUser;
    } on ProviderNotFoundException {
      return null;
    }
  }

  bool _isOnlineInContext() {
    try {
      return context.read<ConnectivityProvider>().isOnline;
    } on ProviderNotFoundException {
      return true;
    }
  }

  bool _hasConnectivityProvider() {
    try {
      context.read<ConnectivityProvider>();
      return true;
    } on ProviderNotFoundException {
      return false;
    }
  }

  Future<void> _loadInitialAdminData() async {
    final SchoolProvider schoolProvider = context.read<SchoolProvider>();
    final SandboxProvider sandboxProvider = context.read<SandboxProvider>();

    await Future.wait<void>(<Future<void>>[
      schoolProvider.loadAllSchoolsForAdmin(),
      if (!sandboxProvider.hasLoadedOnce && !sandboxProvider.isLoading)
        sandboxProvider.loadDrafts(),
    ]);
  }

  Future<void> _handleSyncLampungSchools() async {
    if (!_isOnlineInContext()) {
      await showOfflineWarning(
        context,
        actionName: 'Sinkronkan 24 Sekolah Lampung',
      );
      return;
    }

    final SchoolProvider schoolProvider = context.read<SchoolProvider>();
    final SchoolSyncResult? result =
        await schoolProvider.syncLampungSchoolsV2ForAdmin();
    if (!mounted) return;

    if (result != null) {
      final String message = result.alreadyUpToDate
          ? 'Seluruh ${result.syncedSeedCount} sekolah Lampung sudah tersinkron '
              '(total ${result.totalSchoolCount} sekolah di direktori).'
          : 'Berhasil menyinkronkan ${result.syncedSeedCount} sekolah Lampung '
              '(total ${result.totalSchoolCount} sekolah di direktori).';
      _showSnackBar(message);
    } else {
      _showSnackBar(
        schoolProvider.errorMessage ??
            'Gagal menyinkronkan 24 sekolah Lampung.',
        isError: true,
      );
    }
  }

  Future<void> _openSchoolForm({SchoolModel? existingSchool}) async {
    await Navigator.of(context).push<SchoolModel>(
      MaterialPageRoute<SchoolModel>(
        builder: (BuildContext routeContext) => AdminSchoolFormScreen(
          existingSchool: existingSchool,
          enableNetworkTiles: widget.enableNetworkTiles,
          cloudinaryService: widget.cloudinaryService,
          imagePicker: widget.imagePicker,
          locationService: widget.locationService,
        ),
      ),
    );
  }

  Future<void> _confirmDeleteSchool(SchoolModel school) async {
    if (!_isOnlineInContext()) {
      await showOfflineWarning(
        context,
        actionName: 'Hapus Data Sekolah',
      );
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          key: const Key('admin_delete_school_dialog'),
          icon: const Icon(
            Icons.delete_forever_rounded,
            color: AppTheme.statusBerisiko,
            size: 32,
          ),
          title: const Text('Hapus Data Sekolah?'),
          content: Text(
            'Sekolah "${school.namaSekolah}" (${school.kabupaten}) akan '
            'dihapus dari direktori Firestore. Tindakan ini tidak dapat '
            'dibatalkan.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton.icon(
              key: const Key('admin_confirm_delete_school_button'),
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

    if (confirmed != true || !mounted) return;
    if (!_isOnlineInContext()) {
      await showOfflineWarning(
        context,
        actionName: 'Hapus Data Sekolah',
      );
      return;
    }

    final SchoolProvider schoolProvider = context.read<SchoolProvider>();
    final bool deleted = await schoolProvider.deleteSchool(school.idSchool);
    if (!mounted) return;

    if (deleted) {
      _showSnackBar('Sekolah "${school.namaSekolah}" berhasil dihapus.');
    } else {
      _showSnackBar(
        schoolProvider.errorMessage ?? 'Gagal menghapus data sekolah.',
        isError: true,
      );
    }
  }

  Future<void> _openValidateDraftModal(
    RegistrationDraftModel draft,
    AppUserModel adminUser,
  ) async {
    if (!_isOnlineInContext()) {
      await showOfflineWarning(
        context,
        actionName: 'Validasi Draf PPDB',
      );
      return;
    }

    final _ValidationSubmission? submission =
        await showModalBottomSheet<_ValidationSubmission>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) {
        return _ValidateDraftSheet(draft: draft);
      },
    );

    if (submission == null || !mounted) return;
    if (!_isOnlineInContext()) {
      await showOfflineWarning(
        context,
        actionName: 'Validasi Draf PPDB',
      );
      return;
    }

    final SandboxProvider sandboxProvider = context.read<SandboxProvider>();
    final RegistrationDraftModel? updated =
        await sandboxProvider.validateDraftByAdmin(
      idRegistrasi: draft.idRegistrasi,
      statusSeleksi: submission.statusSeleksi,
      catatanOperator: submission.catatanOperator,
      validatedBy: adminUser.nama.trim().isNotEmpty
          ? adminUser.nama.trim()
          : adminUser.email,
    );

    if (!mounted) return;
    if (updated != null) {
      _showSnackBar(
        'Draf "${updated.namaSiswa}" diperbarui ke Tahap '
        '${updated.statusSeleksi}: '
        '${AdminDashboardScreen.operatorStageLabel(updated.statusSeleksi)}.',
      );
    } else {
      _showSnackBar(
        sandboxProvider.errorMessage ?? 'Gagal menyimpan validasi draf.',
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
    final AppUserModel? currentUser = _readCurrentUser(listen: true);

    if (currentUser == null || !currentUser.isAdmin) {
      return const _AccessDeniedScaffold();
    }

    final int clampedInitialTab = widget.initialTabIndex.clamp(0, 1);
    final bool hasConnectivity = _hasConnectivityProvider();

    return DefaultTabController(
      length: 2,
      initialIndex: clampedInitialTab,
      child: Scaffold(
        key: const Key('admin_dashboard_screen'),
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Text('Dashboard Operator Sekolah'),
              Text(
                'Admin: ${currentUser.nama}',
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
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            indicatorWeight: 3,
            labelStyle: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
            tabs: <Widget>[
              Tab(
                key: Key('admin_tab_schools'),
                icon: Icon(Icons.apartment_rounded, size: 18),
                text: 'Kelola Sekolah',
              ),
              Tab(
                key: Key('admin_tab_drafts'),
                icon: Icon(Icons.fact_check_outlined, size: 18),
                text: 'Validasi Draf PPDB',
              ),
            ],
          ),
        ),
        body: Column(
          children: <Widget>[
            if (hasConnectivity) const OfflineBanner(),
            Expanded(
              child: TabBarView(
                children: <Widget>[
                  _buildManageSchoolsTab(context),
                  _buildValidateDraftsTab(context, currentUser),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManageSchoolsTab(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SchoolProvider schoolProvider = context.watch<SchoolProvider>();
    final List<SchoolModel> sourceSchools = schoolProvider.cachedAllSchools;

    final int totalSchools = sourceSchools.length;
    final int coveredKabupaten = sourceSchools
        .map((SchoolModel s) => s.kabupaten.trim().toLowerCase())
        .where((String k) => k.isNotEmpty)
        .toSet()
        .length;
    final int verifiedPhotoCount = sourceSchools
        .where(
          (SchoolModel s) =>
              s.isPhotoVerified || SchoolModel.isCloudinaryPhotoUrl(s.fotoUtama),
        )
        .length;

    final String query = _schoolSearchQuery.trim().toLowerCase();
    final List<SchoolModel> filteredSchools = sourceSchools.where((
      SchoolModel school,
    ) {
      final bool matchesKabupaten =
          _selectedKabupatenFilter == LampungRegions.semuaLampung ||
              school.kabupaten.trim().toLowerCase() ==
                  _selectedKabupatenFilter.toLowerCase();
      if (!matchesKabupaten) return false;
      if (query.isEmpty) return true;
      return school.namaSekolah.toLowerCase().contains(query) ||
          school.kabupaten.toLowerCase().contains(query) ||
          school.kecamatan.toLowerCase().contains(query) ||
          school.npsn.toLowerCase().contains(query) ||
          school.jenjang.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('admin_add_school_fab'),
        onPressed: () => _openSchoolForm(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Sekolah'),
      ),
      body: RefreshIndicator(
        color: AppTheme.primaryBlue,
        onRefresh: () => schoolProvider.loadAllSchoolsForAdmin(),
        child: ListView(
          key: const Key('admin_schools_list_view'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            104 + MediaQuery.paddingOf(context).bottom,
          ),
          children: <Widget>[
            // Ringkasan angka singkat
            Row(
              children: <Widget>[
                Expanded(
                  child: _StatSummaryTile(
                    key: const Key('admin_stat_total_schools'),
                    label: 'Total Sekolah',
                    value: '$totalSchools',
                    icon: Icons.school_rounded,
                    color: theme.colorScheme.primary,
                    background: theme.colorScheme.primaryContainer,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatSummaryTile(
                    key: const Key('admin_stat_kabupaten'),
                    label: 'Kab/Kota',
                    value: '$coveredKabupaten/${LampungRegions.daftarKabupaten.length}',
                    icon: Icons.map_rounded,
                    color: AppTheme.adaptiveSecondaryText(context),
                    background: AppTheme.adaptiveSecondaryContainer(context),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _StatSummaryTile(
                    key: const Key('admin_stat_verified_photos'),
                    label: 'Foto Verified',
                    value: '$verifiedPhotoCount',
                    icon: Icons.verified_rounded,
                    color: AppTheme.adaptiveAman(context),
                    background: AppTheme.adaptiveAmanBg(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Tombol sinkronisasi eksplisit 24 sekolah Lampung (khusus Admin)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const Key('admin_sync_schools_button'),
                onPressed: schoolProvider.isSyncingSchools ||
                        schoolProvider.isSavingSchool
                    ? null
                    : _handleSyncLampungSchools,
                style: OutlinedButton.styleFrom(
                  foregroundColor: theme.colorScheme.primary,
                  backgroundColor: theme.cardColor,
                  side: BorderSide(color: theme.colorScheme.outlineVariant),
                  minimumSize: const Size.fromHeight(48),
                ),
                icon: schoolProvider.isSyncingSchools
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.primaryBlue,
                        ),
                      )
                    : const Icon(Icons.cloud_sync_outlined, size: 19),
                label: Text(
                  schoolProvider.isSyncingSchools
                      ? 'Menyinkronkan data sekolah...'
                      : 'Sinkronkan 24 Sekolah Lampung',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(height: 12),

            // Kolom pencarian & filter Kabupaten/Kota
            TextField(
              key: const Key('admin_school_search_field'),
              controller: _schoolSearchController,
              onChanged: (String value) {
                setState(() => _schoolSearchQuery = value);
              },
              decoration: InputDecoration(
                hintText: 'Cari nama sekolah, NPSN, atau kecamatan...',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _schoolSearchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Bersihkan pencarian',
                        onPressed: () {
                          _schoolSearchController.clear();
                          setState(() => _schoolSearchQuery = '');
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              key: const Key('admin_school_kabupaten_filter'),
              initialValue: _selectedKabupatenFilter,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Filter Kabupaten / Kota',
                prefixIcon: Icon(Icons.filter_list_rounded, size: 20),
                isDense: true,
              ),
              items: LampungRegions.daftarFilterWilayah
                  .map(
                    (String option) => DropdownMenuItem<String>(
                      value: option,
                      child: Text(
                        option,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (String? value) {
                if (value != null) {
                  setState(() => _selectedKabupatenFilter = value);
                }
              },
            ),
            const SizedBox(height: 12),

            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Menampilkan ${filteredSchools.length} dari $totalSchools sekolah',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (_schoolSearchQuery.isNotEmpty ||
                    _selectedKabupatenFilter != LampungRegions.semuaLampung)
                  TextButton(
                    onPressed: () {
                      _schoolSearchController.clear();
                      setState(() {
                        _schoolSearchQuery = '';
                        _selectedKabupatenFilter = LampungRegions.semuaLampung;
                      });
                    },
                    child: const Text('Reset'),
                  ),
              ],
            ),
            const SizedBox(height: 6),

            if (schoolProvider.isLoadingSchools && sourceSchools.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 48),
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primaryBlue),
                ),
              )
            else if (filteredSchools.isEmpty)
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: <Widget>[
                      const Icon(
                        Icons.search_off_rounded,
                        size: 40,
                        color: AppTheme.textSecondary,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Tidak ada sekolah yang cocok',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Ubah kata kunci pencarian, filter wilayah, atau tekan tombol "+ Tambah Sekolah".',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              )
            else
              ...filteredSchools.map(
                (SchoolModel school) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _AdminSchoolCard(
                    key: Key('admin_school_card_${school.idSchool}'),
                    school: school,
                    onEdit: () => _openSchoolForm(existingSchool: school),
                    onDelete: () => _confirmDeleteSchool(school),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildValidateDraftsTab(
    BuildContext context,
    AppUserModel adminUser,
  ) {
    final ThemeData theme = Theme.of(context);
    final SandboxProvider sandboxProvider = context.watch<SandboxProvider>();
    final List<RegistrationDraftModel> allDrafts = sandboxProvider.drafts;

    final List<RegistrationDraftModel> filteredDrafts =
        _selectedDraftStatusFilter == null
            ? allDrafts
            : allDrafts
                .where(
                  (RegistrationDraftModel d) =>
                      d.statusSeleksi == _selectedDraftStatusFilter,
                )
                .toList();

    int countByStage(int stage) => allDrafts
        .where((RegistrationDraftModel d) => d.statusSeleksi == stage)
        .length;

    return RefreshIndicator(
      color: AppTheme.primaryBlue,
      onRefresh: sandboxProvider.loadDrafts,
      child: ListView(
        key: const Key('admin_drafts_list_view'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          16,
          16,
          16,
          28 + MediaQuery.paddingOf(context).bottom,
        ),
        children: <Widget>[
          // Filter chip tahap 1–4
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                ChoiceChip(
                  key: const Key('admin_draft_filter_all'),
                  label: Text('Semua (${allDrafts.length})'),
                  selected: _selectedDraftStatusFilter == null,
                  onSelected: (_) {
                    setState(() => _selectedDraftStatusFilter = null);
                  },
                ),
                const SizedBox(width: 8),
                for (int stage = 1; stage <= 4; stage++) ...<Widget>[
                  ChoiceChip(
                    key: Key('admin_draft_filter_stage_$stage'),
                    label: Text(
                      'T$stage: ${AdminDashboardScreen.operatorStageLabel(stage)} (${countByStage(stage)})',
                    ),
                    selected: _selectedDraftStatusFilter == stage,
                    onSelected: (_) {
                      setState(() => _selectedDraftStatusFilter = stage);
                    },
                  ),
                  if (stage < 4) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          Text(
            'Draf Pendaftar PPDB Sandbox (${filteredDrafts.length})',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),

          if (sandboxProvider.isLoading && allDrafts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(
                child: CircularProgressIndicator(color: AppTheme.primaryBlue),
              ),
            )
          else if (filteredDrafts.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: <Widget>[
                    const Icon(
                      Icons.assignment_turned_in_outlined,
                      size: 40,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      allDrafts.isEmpty
                          ? 'Belum Ada Draf Pendaftar'
                          : 'Tidak ada draf pada tahap ini',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      allDrafts.isEmpty
                          ? 'Draf simulasi yang dibuat oleh Orang Tua / Calon Siswa akan muncul di sini untuk divalidasi.'
                          : 'Pilih filter tahap lain atau "Semua" untuk melihat seluruh draf pendaftar.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            )
          else
            ...filteredDrafts.map(
              (RegistrationDraftModel draft) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _AdminDraftValidationCard(
                  key: Key('admin_draft_card_${draft.idRegistrasi}'),
                  draft: draft,
                  isBusy: sandboxProvider.isSaving,
                  onValidate: () => _openValidateDraftModal(draft, adminUser),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AccessDeniedScaffold extends StatelessWidget {
  const _AccessDeniedScaffold();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Scaffold(
      key: const Key('admin_access_denied_view'),
      appBar: AppBar(
        title: const Text('Dashboard Operator'),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: const BoxDecoration(
                      color: AppTheme.statusBerisikoBackground,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      size: 36,
                      color: AppTheme.statusBerisiko,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Akses Ditolak',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.statusBerisiko,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Halaman Dashboard Admin / Operator Sekolah hanya dapat '
                    'diakses oleh akun dengan peran Admin / Operator.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.arrow_back_rounded, size: 18),
                    label: const Text('Kembali'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatSummaryTile extends StatelessWidget {
  const _StatSummaryTile({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.background,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: color,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _AdminSchoolCard extends StatelessWidget {
  const _AdminSchoolCard({
    super.key,
    required this.school,
    required this.onEdit,
    required this.onDelete,
  });

  final SchoolModel school;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isVerified = school.isPhotoVerified ||
        SchoolModel.isCloudinaryPhotoUrl(school.fotoUtama);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Stack(
                  children: <Widget>[
                    SchoolPhotoView(
                      imageUrl: school.fotoUtama,
                      width: 72,
                      height: 72,
                      borderRadius: BorderRadius.circular(12),
                      showFallbackLabel: false,
                    ),
                    if (isVerified)
                      Positioned(
                        right: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.verified_rounded,
                            size: 14,
                            color: AppTheme.statusAman,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: <Widget>[
                          _MiniTag(
                            label: school.jenjang,
                            background: theme.colorScheme.primaryContainer,
                            foreground: theme.colorScheme.onPrimaryContainer,
                          ),
                          _MiniTag(
                            label: 'Akred. ${school.akreditasi}',
                            background:
                                AppTheme.adaptiveSecondaryContainer(context),
                            foreground: AppTheme.adaptiveSecondaryText(context),
                          ),
                          if (isVerified)
                            _MiniTag(
                              label: 'Cloudinary',
                              background: AppTheme.adaptiveAmanBg(context),
                              foreground: AppTheme.adaptiveAman(context),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        school.namaSekolah,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        LampungRegions.shortLabel(school.kabupaten),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${school.galeriFasilitas.length} foto fasilitas • Kuota ${school.totalKuota}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppTheme.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('admin_edit_school_${school.idSchool}'),
                    onPressed: onEdit,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppTheme.minTouchTargetSize),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: Key('admin_delete_school_${school.idSchool}'),
                    onPressed: onDelete,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.adaptiveError(context),
                      side: BorderSide(color: AppTheme.adaptiveError(context)),
                      minimumSize: const Size(0, AppTheme.minTouchTargetSize),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text('Hapus'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminDraftValidationCard extends StatelessWidget {
  const _AdminDraftValidationCard({
    super.key,
    required this.draft,
    required this.isBusy,
    required this.onValidate,
  });

  final RegistrationDraftModel draft;
  final bool isBusy;
  final VoidCallback onValidate;

  ({Color bg, Color fg, IconData icon}) _stageStyle(
    BuildContext context,
    int stage,
  ) {
    switch (stage) {
      case PpdbConstants.statusTerkirimSimulasi:
        return (
          bg: AppTheme.adaptiveAmanBg(context),
          fg: AppTheme.adaptiveAman(context),
          icon: Icons.verified_rounded,
        );
      case PpdbConstants.statusSiapVerifikasi:
        return (
          bg: AppTheme.adaptiveWaspadaBg(context),
          fg: AppTheme.adaptiveWaspada(context),
          icon: Icons.pending_actions_rounded,
        );
      case PpdbConstants.statusKelengkapanBerkas:
        return (
          bg: AppTheme.adaptiveInfoBg(context),
          fg: AppTheme.adaptiveInfo(context),
          icon: Icons.folder_copy_outlined,
        );
      case PpdbConstants.statusDrafTersimpan:
      default:
        return (
          bg: AppTheme.adaptiveElevated(context),
          fg: Theme.of(context).colorScheme.onSurfaceVariant,
          icon: Icons.description_outlined,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ({Color bg, Color fg, IconData icon}) style =
        _stageStyle(context, draft.statusSeleksi);
    final String stageLabel =
        AdminDashboardScreen.operatorStageLabel(draft.statusSeleksi);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        draft.namaSiswa,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'NISN: ${draft.nisn}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: style.bg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(style.icon, size: 13, color: style.fg),
                      const SizedBox(width: 4),
                      Text(
                        'T${draft.statusSeleksi} • $stageLabel',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: style.fg,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.adaptiveSubtleSurface(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.school_outlined,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          draft.namaSekolah,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      _MiniTag(
                        label: 'Jalur ${draft.jalurPilihan}',
                        background: theme.colorScheme.primaryContainer,
                        foreground: theme.colorScheme.onPrimaryContainer,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      ZonasiBadge(jarakMeter: draft.jarakMeter, compact: true),
                      _MiniTag(
                        label: 'Rapor: ${draft.rataRataRapor.toStringAsFixed(1)}',
                        background: theme.cardColor,
                        foreground: theme.colorScheme.onSurface,
                        bordered: true,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (draft.hasCatatanOperator) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                key: Key('admin_draft_note_${draft.idRegistrasi}'),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.adaptiveAmanBg(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.adaptiveAman(context).withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.verified_rounded,
                        size: 16,
                        color: AppTheme.adaptiveAman(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            draft.validatedBy != null &&
                                    draft.validatedBy!.trim().isNotEmpty
                                ? 'Catatan Operator • ${draft.validatedBy}'
                                : 'Catatan Operator',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.adaptiveAman(context),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            draft.catatanOperator!.trim(),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: theme.colorScheme.onSurface,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            FilledButton.icon(
              key: Key('admin_validate_draft_btn_${draft.idRegistrasi}'),
              onPressed: isBusy ? null : onValidate,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(AppTheme.minTouchTargetSize),
              ),
              icon: const Icon(Icons.fact_check_outlined, size: 18),
              label: const Text('Validasi / Ubah Status'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({
    required this.label,
    required this.background,
    required this.foreground,
    this.bordered = false,
  });

  final String label;
  final Color background;
  final Color foreground;
  final bool bordered;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: bordered
            ? Border.all(color: Theme.of(context).colorScheme.outlineVariant)
            : null,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
      ),
    );
  }
}

class _ValidationSubmission {
  const _ValidationSubmission({
    required this.statusSeleksi,
    required this.catatanOperator,
  });

  final int statusSeleksi;
  final String catatanOperator;
}

class _ValidateDraftSheet extends StatefulWidget {
  const _ValidateDraftSheet({required this.draft});

  final RegistrationDraftModel draft;

  @override
  State<_ValidateDraftSheet> createState() => _ValidateDraftSheetState();
}

class _ValidateDraftSheetState extends State<_ValidateDraftSheet> {
  late int _selectedStage;
  late final TextEditingController _catatanController;

  static const List<({int stage, String title, String subtitle})> _stages =
      <({int stage, String title, String subtitle})>[
    (
      stage: 1,
      title: 'Tahap 1: Draf Tersimpan',
      subtitle: 'Pendaftar baru menyimpan data simulasi awal.',
    ),
    (
      stage: 2,
      title: 'Tahap 2: Kelengkapan Berkas',
      subtitle: 'Sedang melengkapi dokumen sesuai jalur PPDB.',
    ),
    (
      stage: 3,
      title: 'Tahap 3: Siap Verifikasi',
      subtitle: 'Berkas telah lengkap dan siap diperiksa operator.',
    ),
    (
      stage: 4,
      title: 'Tahap 4: Terverifikasi / Selesai',
      subtitle: 'Draf simulasi dinyatakan terverifikasi oleh operator.',
    ),
  ];

  static const List<String> _quickNotes = <String>[
    'Berkas simulasi lengkap dan sesuai jalur.',
    'Mohon periksa ulang titik koordinat KK.',
    'Lengkapi scan rapor/dokumen pendukung.',
  ];

  @override
  void initState() {
    super.initState();
    _selectedStage = widget.draft.statusSeleksi;
    _catatanController = TextEditingController(
      text: widget.draft.catatanOperator ?? '',
    );
  }

  @override
  void dispose() {
    _catatanController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final double bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Validasi Draf PPDB',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${widget.draft.namaSiswa} (${widget.draft.nisn}) • '
              '${widget.draft.namaSekolah} • Jalur ${widget.draft.jalurPilihan}',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Text(
              'Pilih Tahap Seleksi (1–4)',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            ..._stages.map((({int stage, String title, String subtitle}) item) {
              final bool isSelected = _selectedStage == item.stage;
              final Color activeColor = item.stage == 4
                  ? AppTheme.adaptiveAman(context)
                  : theme.colorScheme.primary;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: InkWell(
                  key: Key('admin_validate_stage_option_${item.stage}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _selectedStage = item.stage),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? activeColor.withValues(alpha: 0.12)
                          : AppTheme.adaptiveSubtleSurface(context),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected
                            ? activeColor
                            : theme.colorScheme.outlineVariant,
                        width: isSelected ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          isSelected
                              ? Icons.radio_button_checked_rounded
                              : Icons.radio_button_unchecked_rounded,
                          color: isSelected
                              ? activeColor
                              : theme.colorScheme.onSurfaceVariant,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                item.title,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: isSelected
                                      ? activeColor
                                      : theme.colorScheme.onSurface,
                                ),
                              ),
                              Text(
                                item.subtitle,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
            TextFormField(
              key: const Key('admin_validate_note_field'),
              controller: _catatanController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Catatan Operator (Opsional)',
                hintText:
                    'Tuliskan hasil verifikasi atau arahan berkas untuk siswa/orang tua...',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _quickNotes.map((String template) {
                return ActionChip(
                  label: Text(
                    template,
                    style: const TextStyle(fontSize: 11),
                  ),
                  onPressed: () {
                    setState(() => _catatanController.text = template);
                  },
                );
              }).toList(),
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
                    key: const Key('admin_validate_save_button'),
                    onPressed: () {
                      Navigator.of(context).pop<_ValidationSubmission>(
                        _ValidationSubmission(
                          statusSeleksi: _selectedStage,
                          catatanOperator: _catatanController.text.trim(),
                        ),
                      );
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.secondaryGreen,
                      foregroundColor: Colors.white,
                    ),
                    icon: const Icon(Icons.check_circle_outline_rounded),
                    label: const Text('Simpan Validasi'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
