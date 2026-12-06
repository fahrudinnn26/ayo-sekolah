import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/core/utils/smart_pathway_advisor.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/interactive_tutorial_overlay.dart';
import 'package:ayo_sekolah/presentation/widgets/premium_icon_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/role_profile_sheets.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Callback untuk memulai simulasi pendaftaran PPDB Sandbox dari hasil
/// rekomendasi Smart Pathway Advisor dengan parameter awal opsional.
typedef StartSandboxWithAdvisorCallback = void Function(
  SchoolModel school, {
  String? initialJalur,
  double? initialRapor,
});

/// Layar 3 — Komparasi Sekolah Side-by-Side & Smart Multi-Pathway Advisor.
///
/// Dirancang minimalis tanpa kotak penjelasan panjang:
/// 1. Matriks perbandingan maks. 2 sekolah dengan highlight hijau + ikon cek
///    langsung pada parameter yang unggul.
/// 2. Kartu ringkas **Profil Nilai Siswa** (slider + input Nilai Rapor & 2 pill
///    toggle **Afirmasi** dan **Mutasi**).
/// 3. **Banner Rekomendasi Terbaik** singkat + daftar **4 Jalur PPDB** dalam
///    format *expandable cards* (`ExpansionTile`).
class CompareAdvisorScreen extends StatefulWidget {
  const CompareAdvisorScreen({
    super.key,
    this.onBackToHome,
    this.onStartSandboxSimulation,
  });

  /// Callback untuk kembali ke Tab 1 (Beranda).
  final VoidCallback? onBackToHome;

  /// Callback opsional untuk langsung membuka form simulasi PPDB Sandbox.
  final StartSandboxWithAdvisorCallback? onStartSandboxSimulation;

  @override
  State<CompareAdvisorScreen> createState() => _CompareAdvisorScreenState();
}

class _CompareAdvisorScreenState extends State<CompareAdvisorScreen> {
  static const double _defaultRataRataRapor = 85.0;

  double _rataRataRapor = _defaultRataRataRapor;
  bool _memilikiDokumenAfirmasi = false;
  bool _memilikiSuratMutasi = false;
  String? _selectedDropdownSchoolId;
  String? _lastSyncedProfileToken;

  late final TextEditingController _raporController;

  @override
  void initState() {
    super.initState();
    _raporController = TextEditingController(
      text: _rataRataRapor.toStringAsFixed(1),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AuthProvider? authProvider = _watchAuthSafely(context);
    _syncAcademicProfileFromAuth(authProvider);
  }

  AuthProvider? _watchAuthSafely(BuildContext context) {
    try {
      return Provider.of<AuthProvider>(context);
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _applyAdvisorInputs({
    required double rapor,
    required bool isAfirmasi,
    required bool isMutasi,
  }) {
    final double clamped = rapor.clamp(0.0, 100.0);
    _rataRataRapor = clamped;
    _memilikiDokumenAfirmasi = isAfirmasi;
    _memilikiSuratMutasi = isMutasi;
    final String formatted = clamped.toStringAsFixed(1);
    if (_raporController.text != formatted) {
      _raporController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  void _syncAcademicProfileFromAuth(AuthProvider? authProvider) {
    final AppUserModel? user = authProvider?.currentUser;
    if (user == null || user.isGuest || user.isAdmin) {
      _lastSyncedProfileToken = null;
      return;
    }

    if (user.isOrangTua) {
      final ChildProfileModel? child = authProvider?.activeChild;
      if (child == null) {
        _lastSyncedProfileToken = null;
        return;
      }
      final String token =
          'child::${user.uid}::${child.id}::${child.nilaiRapor}::'
          '${child.isAfirmasi}::${child.isMutasi}';
      if (_lastSyncedProfileToken == token) return;
      _lastSyncedProfileToken = token;
      _applyAdvisorInputs(
        rapor: child.nilaiRapor,
        isAfirmasi: child.isAfirmasi,
        isMutasi: child.isMutasi,
      );
      return;
    }

    if (user.isSiswa && user.hasStudentAcademicProfile) {
      final double rapor = user.nilaiRapor ?? _defaultRataRataRapor;
      final String token =
          'siswa::${user.uid}::$rapor::${user.isAfirmasi}::${user.isMutasi}';
      if (_lastSyncedProfileToken == token) return;
      _lastSyncedProfileToken = token;
      _applyAdvisorInputs(
        rapor: rapor,
        isAfirmasi: user.isAfirmasi,
        isMutasi: user.isMutasi,
      );
    }
  }

  @override
  void dispose() {
    _raporController.dispose();
    super.dispose();
  }

  void _onRaporSliderChanged(double value) {
    final double rounded = (value * 2).round() / 2.0;
    final String formatted = rounded.toStringAsFixed(1);
    setState(() => _rataRataRapor = rounded);
    if (_raporController.text != formatted) {
      _raporController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  void _onRaporTextChanged(String rawText) {
    final String normalized = rawText.trim().replaceAll(',', '.');
    final double? parsed = double.tryParse(normalized);
    if (parsed == null) return;
    final double clamped = parsed.clamp(0.0, 100.0);
    setState(() => _rataRataRapor = clamped);
  }

  void _syncRaporTextOnComplete() {
    final String formatted = _rataRataRapor.toStringAsFixed(1);
    if (_raporController.text != formatted) {
      _raporController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
  }

  void _showCompareQuickHelp() {
    HapticFeedback.selectionClick();
    showQuickHelpSheet(
      context,
      sheetKey: const Key('compare_help_sheet'),
      title: 'Cara Pakai Bandingkan & Peluang',
      subtitle: '3 langkah singkat cek pilihan sekolah',
      badge: const PremiumIconBadge.emerald(
        icon: Icons.compare_arrows_rounded,
        size: 42,
        borderRadius: 12,
        iconSize: 21,
      ),
      steps: const <QuickHelpStep>[
        QuickHelpStep(
          title: 'Pilih sampai 2 sekolah',
          description:
              'Ketuk tombol Pilih Sekolah di halaman ini, atau tandai langsung '
              'dari daftar sekolah di Beranda.',
        ),
        QuickHelpStep(
          title: 'Masukkan nilai rapor',
          description:
              'Geser atau ketik rata-rata nilai rapor anak, lalu nyalakan '
              'pilihan KIP/PKH atau surat pindah tugas bila ada.',
        ),
        QuickHelpStep(
          title: 'Lihat jalur paling cocok',
          description:
              'Tanda hijau menunjukkan nilai yang lebih unggul. Ketuk tombol '
              'Simulasi untuk latihan daftar lewat jalur terbaik.',
        ),
      ],
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.statusBerisiko : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showSchoolPickerSheet({
    required SchoolProvider provider,
    SchoolModel? replacingSchool,
  }) async {
    final List<SchoolModel> allSchools = provider.allSchools;
    if (allSchools.isEmpty) {
      _showSnackBar(
        'Daftar sekolah belum tersedia. Muat ulang di Beranda.',
        isError: true,
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        return _SchoolPickerBottomSheet(
          provider: provider,
          replacingSchool: replacingSchool,
          onSelected: (SchoolModel chosenSchool) {
            Navigator.of(sheetContext).pop();
            if (replacingSchool != null) {
              final bool replaced = provider.replaceComparedSchool(
                replacingSchool.idSchool,
                chosenSchool,
              );
              if (replaced) {
                _showSnackBar('Diganti ke ${chosenSchool.namaSekolah}.');
              } else {
                _showSnackBar(
                  '${chosenSchool.namaSekolah} sudah dipilih di slot lain.',
                  isError: true,
                );
              }
            } else {
              final bool added = provider.addSchoolToCompare(chosenSchool);
              if (added) {
                _showSnackBar(
                  '${chosenSchool.namaSekolah} ditambahkan '
                  '(${provider.comparedCount}/${SchoolProvider.maxCompareSchools}).',
                );
              } else {
                _showSnackBar(
                  'Maksimal 2 sekolah dapat dibandingkan.',
                  isError: true,
                );
              }
            }
          },
        );
      },
    );
  }

  SchoolModel? _resolveDropdownSchool(SchoolProvider provider) {
    final List<SchoolModel> schools = provider.allSchools;
    if (schools.isEmpty) return null;

    if (_selectedDropdownSchoolId != null) {
      final SchoolModel? found =
          provider.getSchoolById(_selectedDropdownSchoolId!);
      if (found != null) return found;
    }
    return schools.first;
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SchoolProvider provider = context.watch<SchoolProvider>();
    final AuthProvider? authProvider = _watchAuthSafely(context);
    final AppUserModel? currentUser = authProvider?.currentUser;
    final List<ChildProfileModel> parentChildren =
        (currentUser != null && currentUser.isOrangTua)
            ? currentUser.children
            : const <ChildProfileModel>[];
    final ChildProfileModel? activeChild = authProvider?.activeChild;
    final String? autoFillNote = (activeChild != null)
        ? 'Terisi dari profil ${activeChild.nama} • bisa digeser manual'
        : (currentUser != null &&
                currentUser.isSiswa &&
                currentUser.hasStudentAcademicProfile)
            ? 'Terisi dari Data Akademik Saya • bisa digeser manual'
            : null;
    final List<SchoolModel> comparedSchools = provider.comparedSchools;

    final SchoolModel? fallbackAdvisorSchool =
        comparedSchools.isEmpty ? _resolveDropdownSchool(provider) : null;
    final List<SchoolModel> advisorTargets = comparedSchools.isNotEmpty
        ? comparedSchools
        : (fallbackAdvisorSchool != null
            ? <SchoolModel>[fallbackAdvisorSchool]
            : <SchoolModel>[]);

    final ColorScheme colorScheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(
          bottom: BorderSide(color: AppTheme.adaptiveBorder(context), width: 1),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Bandingkan & Peluang',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.45,
                color: colorScheme.onSurface,
              ),
            ),
            Text(
              provider.locationLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        iconTheme: IconThemeData(color: colorScheme.onSurface),
        actions: <Widget>[
          IconButton(
            key: const Key('compare_help_button'),
            onPressed: _showCompareQuickHelp,
            tooltip: 'Cara pakai halaman ini',
            icon: const Icon(Icons.help_outline_rounded),
          ),
          if (comparedSchools.isNotEmpty)
            IconButton(
              onPressed: () {
                provider.clearComparedSchools();
                _showSnackBar('Daftar perbandingan dikosongkan.');
              },
              tooltip: 'Kosongkan daftar perbandingan',
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: ListView(
        physics: kFluidScrollPhysics,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: <Widget>[
          // Pemilih Anak cepat (khusus akun Orang Tua yang memiliki daftar anak)
          if (parentChildren.isNotEmpty && authProvider != null) ...<Widget>[
            _ChildSelectorBar(
              barKey: const Key('compare_child_selector_bar'),
              manageButtonKey: const Key('compare_manage_children_button'),
              chipKeyPrefix: 'compare_child_chip',
              title: 'Pilih Anak',
              children: parentChildren,
              activeChildId: activeChild?.id,
              onSelectChild: (ChildProfileModel child) {
                HapticFeedback.selectionClick();
                authProvider.selectActiveChild(child.id);
              },
              onManage: () => showManageChildrenSheet(context),
            ),
            const SizedBox(height: 18),
          ],

          // ===================================================================
          // BAGIAN 1: KOMPARASI SEKOLAH (RINGKAS TANPA TEKS INSTRUKSI)
          // ===================================================================
          _CompactSectionTitle(
            icon: Icons.compare_arrows_rounded,
            title: 'Bandingkan Sekolah',
            trailing: comparedSchools.isNotEmpty
                ? _CountPill(
                    label:
                        '${comparedSchools.length}/${SchoolProvider.maxCompareSchools}',
                  )
                : null,
          ),
          const SizedBox(height: 10),

          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              switchInCurve: Curves.easeOutCubic,
              layoutBuilder: (Widget? current, List<Widget> previous) =>
                  current ?? const SizedBox.shrink(),
              child: comparedSchools.isEmpty
                  ? _CompareEmptyStateCard(
                      key: const ValueKey<String>('compare_empty'),
                      onPickSchool: () =>
                          _showSchoolPickerSheet(provider: provider),
                      onBackToHome: widget.onBackToHome,
                    )
                  : comparedSchools.length == 1
                      ? _SingleSchoolCompareRow(
                          key: ValueKey<String>(
                            'compare_single_${comparedSchools.first.idSchool}',
                          ),
                          school: comparedSchools.first,
                          distanceMeters: provider.getDistanceMeters(
                            comparedSchools.first,
                          ),
                          onReplaceFirst: () => _showSchoolPickerSheet(
                            provider: provider,
                            replacingSchool: comparedSchools.first,
                          ),
                          onRemoveFirst: () => provider.removeSchoolFromCompare(
                            comparedSchools.first.idSchool,
                          ),
                          onPickSecondSchool: () =>
                              _showSchoolPickerSheet(provider: provider),
                        )
                      : _SideBySideComparisonSection(
                          key: ValueKey<String>(
                            'compare_pair_${comparedSchools[0].idSchool}_${comparedSchools[1].idSchool}',
                          ),
                          schoolA: comparedSchools[0],
                          schoolB: comparedSchools[1],
                          distanceA:
                              provider.getDistanceMeters(comparedSchools[0]),
                          distanceB:
                              provider.getDistanceMeters(comparedSchools[1]),
                          onReplaceA: () => _showSchoolPickerSheet(
                            provider: provider,
                            replacingSchool: comparedSchools[0],
                          ),
                          onRemoveA: () => provider.removeSchoolFromCompare(
                            comparedSchools[0].idSchool,
                          ),
                          onReplaceB: () => _showSchoolPickerSheet(
                            provider: provider,
                            replacingSchool: comparedSchools[1],
                          ),
                          onRemoveB: () => provider.removeSchoolFromCompare(
                            comparedSchools[1].idSchool,
                          ),
                        ),
            ),
          ),

          const SizedBox(height: 22),

          // ===================================================================
          // BAGIAN 2: SMART MULTI-PATHWAY ADVISOR
          // ===================================================================
          const _CompactSectionTitle(
            icon: Icons.auto_awesome_rounded,
            title: 'Cek Peluang Masuk',
          ),
          const SizedBox(height: 10),

          // 1 Kartu Ringkas Profil Nilai Siswa (Rapor + 2 Pill Toggle)
          _AdvisorInputCard(
            rataRataRapor: _rataRataRapor,
            raporController: _raporController,
            memilikiDokumenAfirmasi: _memilikiDokumenAfirmasi,
            memilikiSuratMutasi: _memilikiSuratMutasi,
            autoFillNote: autoFillNote,
            onSliderChanged: _onRaporSliderChanged,
            onTextChanged: _onRaporTextChanged,
            onTextEditingComplete: _syncRaporTextOnComplete,
            onAfirmasiChanged: (bool value) =>
                setState(() => _memilikiDokumenAfirmasi = value),
            onMutasiChanged: (bool value) =>
                setState(() => _memilikiSuratMutasi = value),
            fallbackSchoolSelector:
                comparedSchools.isEmpty && provider.allSchools.isNotEmpty
                    ? DropdownButtonFormField<String>(
                        key: const Key('advisor_school_dropdown'),
                        initialValue: fallbackAdvisorSchool?.idSchool,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Sekolah Tujuan',
                          isDense: true,
                          prefixIcon: Icon(
                            Icons.school_outlined,
                            size: 19,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                        items: provider.allSchools.map((SchoolModel school) {
                          final String dist =
                              provider.getFormattedDistance(school);
                          return DropdownMenuItem<String>(
                            value: school.idSchool,
                            child: Text(
                              '${school.namaSekolah} ($dist)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13.5),
                            ),
                          );
                        }).toList(),
                        onChanged: (String? selectedId) {
                          if (selectedId == null) return;
                          setState(
                            () => _selectedDropdownSchoolId = selectedId,
                          );
                        },
                      )
                    : null,
          ),
          const SizedBox(height: 12),

          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: advisorTargets.isEmpty
                ? Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'Memuat data sekolah...',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: advisorTargets.asMap().entries.map((
                      MapEntry<int, SchoolModel> entry,
                    ) {
                      final SchoolModel school = entry.value;
                      final RekomendasiJalurResult result =
                          provider.evaluatePathway(
                        school: school,
                        rataRataRapor: _rataRataRapor,
                        memilikiDokumenAfirmasi: _memilikiDokumenAfirmasi,
                        memilikiSuratMutasi: _memilikiSuratMutasi,
                      );
                      return Padding(
                        key: ValueKey<String>('advisor_${school.idSchool}'),
                        padding: const EdgeInsets.only(bottom: 12),
                        child: StaggeredFadeSlide(
                          index: entry.key,
                          verticalOffset: 10,
                          child: _AdvisorRecommendationCard(
                            school: school,
                            result: result,
                            onStartSandbox:
                                widget.onStartSandboxSimulation != null
                                    ? () => widget.onStartSandboxSimulation!(
                                          school,
                                          initialJalur: result.jalurTerbaik,
                                          initialRapor: _rataRataRapor,
                                        )
                                    : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          if (advisorTargets.isNotEmpty)
            Padding(
              key: const Key('advisor_score_disclaimer'),
              padding: const EdgeInsets.only(top: 2, left: 4, right: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: AppTheme.adaptiveTextHint(context),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Skor adalah estimasi kecocokan jalur berdasarkan jarak, '
                      'nilai, dan kuota kursi.',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppTheme.adaptiveTextHint(context),
                        fontStyle: FontStyle.italic,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ChildSelectorBar extends StatelessWidget {
  const _ChildSelectorBar({
    required this.barKey,
    required this.manageButtonKey,
    required this.chipKeyPrefix,
    required this.title,
    required this.children,
    required this.activeChildId,
    required this.onSelectChild,
    required this.onManage,
  });

  final Key barKey;
  final Key manageButtonKey;
  final String chipKeyPrefix;
  final String title;
  final List<ChildProfileModel> children;
  final String? activeChildId;
  final ValueChanged<ChildProfileModel> onSelectChild;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Container(
      key: barKey,
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
        boxShadow: AppTheme.adaptiveCardShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.family_restroom_rounded,
                size: 16,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 12.5,
                  ),
                ),
              ),
              TextButton.icon(
                key: manageButtonKey,
                onPressed: onManage,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  minimumSize: const Size(0, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.add_rounded, size: 15),
                label: const Text(
                  'Kelola',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: children.map((ChildProfileModel child) {
                final bool selected = child.id == activeChildId;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: Key('${chipKeyPrefix}_${child.id}'),
                    label: Text('${child.nama} • ${child.jenjangTujuan}'),
                    selected: selected,
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    backgroundColor: AppTheme.adaptiveSubtleSurface(context),
                    selectedColor: colorScheme.primary,
                    side: BorderSide(
                      color: selected
                          ? colorScheme.primary
                          : colorScheme.outlineVariant,
                    ),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected
                          ? colorScheme.onPrimary
                          : colorScheme.onSurface,
                    ),
                    onSelected: (_) => onSelectChild(child),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactSectionTitle extends StatelessWidget {
  const _CompactSectionTitle({
    required this.icon,
    required this.title,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 17, color: colorScheme.onPrimaryContainer),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        if (trailing != null) ...<Widget>[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: AppTheme.adaptiveSecondaryContainer(context),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppTheme.adaptiveSecondaryText(context),
        ),
      ),
    );
  }
}

class _CompareEmptyStateCard extends StatelessWidget {
  const _CompareEmptyStateCard({
    super.key,
    required this.onPickSchool,
    this.onBackToHome,
  });

  final VoidCallback onPickSchool;
  final VoidCallback? onBackToHome;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
        child: Column(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: const BoxDecoration(
                color: AppTheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.balance_rounded,
                size: 28,
                color: AppTheme.primaryBlue,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Belum Ada Sekolah Dipilih',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Pilih sampai 2 sekolah untuk dibandingkan',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: onPickSchool,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Pilih Sekolah'),
                ),
                if (onBackToHome != null)
                  OutlinedButton.icon(
                    onPressed: onBackToHome,
                    icon: const Icon(Icons.explore_outlined, size: 18),
                    label: const Text('Beranda'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SingleSchoolCompareRow extends StatelessWidget {
  const _SingleSchoolCompareRow({
    super.key,
    required this.school,
    required this.distanceMeters,
    required this.onReplaceFirst,
    required this.onRemoveFirst,
    required this.onPickSecondSchool,
  });

  final SchoolModel school;
  final double distanceMeters;
  final VoidCallback onReplaceFirst;
  final VoidCallback onRemoveFirst;
  final VoidCallback onPickSecondSchool;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: _ComparedSchoolHeaderCard(
              slotLabel: 'Sekolah 1',
              school: school,
              accentColor: AppTheme.primaryBlue,
              onReplace: onReplaceFirst,
              onRemove: onRemoveFirst,
              extraLine: HaversineCalculator.formatJarak(distanceMeters),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Card(
              margin: EdgeInsets.zero,
              color: Theme.of(context)
                  .colorScheme
                  .primaryContainer
                  .withValues(alpha: 0.35),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.45),
                  width: 1.2,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const Key('compare_pick_second_slot'),
                onTap: onPickSecondSchool,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      CircleAvatar(
                        radius: 20,
                        backgroundColor:
                            Theme.of(context).colorScheme.primaryContainer,
                        child: Icon(
                          Icons.add_rounded,
                          color:
                              Theme.of(context).colorScheme.onPrimaryContainer,
                          size: 24,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Pilih Sekolah ke-2',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.adaptivePrimaryText(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum _ComparisonWinner { left, right, tie }

class _SideBySideComparisonSection extends StatelessWidget {
  const _SideBySideComparisonSection({
    super.key,
    required this.schoolA,
    required this.schoolB,
    required this.distanceA,
    required this.distanceB,
    required this.onReplaceA,
    required this.onRemoveA,
    required this.onReplaceB,
    required this.onRemoveB,
  });

  final SchoolModel schoolA;
  final SchoolModel schoolB;
  final double distanceA;
  final double distanceB;
  final VoidCallback onReplaceA;
  final VoidCallback onRemoveA;
  final VoidCallback onReplaceB;
  final VoidCallback onRemoveB;

  int _akreditasiScore(String akreditasi) {
    switch (akreditasi.trim().toUpperCase()) {
      case 'A':
        return 4;
      case 'B':
        return 3;
      case 'C':
        return 2;
      default:
        return 1;
    }
  }

  _ComparisonWinner _higherWins(num left, num right) {
    if (left > right) return _ComparisonWinner.left;
    if (right > left) return _ComparisonWinner.right;
    return _ComparisonWinner.tie;
  }

  _ComparisonWinner _lowerWins(num left, num right) {
    if (left < right) return _ComparisonWinner.left;
    if (right < left) return _ComparisonWinner.right;
    return _ComparisonWinner.tie;
  }

  _ComparisonWinner _passingGradeWinner(double left, double right) {
    if (left <= 0 || right <= 0) return _ComparisonWinner.tie;
    return _lowerWins(left, right);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final _ComparisonWinner akreditasiWinner = _higherWins(
      _akreditasiScore(schoolA.akreditasi),
      _akreditasiScore(schoolB.akreditasi),
    );
    final _ComparisonWinner distanceWinner = _lowerWins(distanceA, distanceB);
    final _ComparisonWinner passingGradeWinner = _passingGradeWinner(
      schoolA.passingGrade,
      schoolB.passingGrade,
    );
    final _ComparisonWinner totalKuotaWinner = _higherWins(
      schoolA.totalKuota,
      schoolB.totalKuota,
    );
    final _ComparisonWinner fasilitasWinner = _higherWins(
      schoolA.fasilitas.length,
      schoolB.fasilitas.length,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Header 2 Sekolah
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _ComparedSchoolHeaderCard(
                  slotLabel: 'Sekolah 1',
                  school: schoolA,
                  accentColor: AppTheme.primaryBlue,
                  onReplace: onReplaceA,
                  onRemove: onRemoveA,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _ComparedSchoolHeaderCard(
                  slotLabel: 'Sekolah 2',
                  school: schoolB,
                  accentColor: AppTheme.secondaryGreen,
                  onReplace: onReplaceB,
                  onRemove: onRemoveB,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Matriks Perbandingan Visual (highlight hijau + cek pada yang unggul)
        Card(
          key: const Key('compare_matrix_card'),
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _ComparisonMetricRow(
                  label: 'Akreditasi',
                  icon: Icons.verified_outlined,
                  winner: akreditasiWinner,
                  leftValue: 'Akreditasi ${schoolA.akreditasi}',
                  rightValue: 'Akreditasi ${schoolB.akreditasi}',
                ),
                const Divider(height: 20),

                _ComparisonCustomRow(
                  label: 'Jarak & Zonasi',
                  icon: Icons.straighten_rounded,
                  winner: distanceWinner,
                  leftChild: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        HaversineCalculator.formatJarak(distanceA),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: distanceWinner == _ComparisonWinner.left
                              ? AppTheme.adaptiveAman(context)
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 5),
                      ZonasiBadge(
                        jarakMeter: distanceA,
                        showDistance: false,
                        compact: true,
                      ),
                    ],
                  ),
                  rightChild: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        HaversineCalculator.formatJarak(distanceB),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: distanceWinner == _ComparisonWinner.right
                              ? AppTheme.adaptiveAman(context)
                              : theme.colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 5),
                      ZonasiBadge(
                        jarakMeter: distanceB,
                        showDistance: false,
                        compact: true,
                      ),
                    ],
                  ),
                ),
                const Divider(height: 20),

                _ComparisonMetricRow(
                  label: 'Passing Grade',
                  icon: Icons.school_outlined,
                  winner: passingGradeWinner,
                  leftValue: schoolA.passingGrade > 0
                      ? schoolA.passingGrade.toStringAsFixed(1)
                      : '—',
                  rightValue: schoolB.passingGrade > 0
                      ? schoolB.passingGrade.toStringAsFixed(1)
                      : '—',
                ),
                const Divider(height: 20),

                _ComparisonMetricRow(
                  label: 'Total Kuota',
                  icon: Icons.groups_2_outlined,
                  winner: totalKuotaWinner,
                  leftValue: '${schoolA.totalKuota} kursi',
                  rightValue: '${schoolB.totalKuota} kursi',
                ),
                const SizedBox(height: 12),

                // Sub-matriks Kuota 4 Jalur (tanpa border ganda di dalam Card)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.adaptiveElevated(context)
                        .withValues(alpha: AppTheme.isDark(context) ? 0.65 : 0.6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Kuota per Jalur',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppTheme.adaptivePrimaryText(context),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...PpdbConstants.daftarJalurPpdb.asMap().entries.map(
                        (MapEntry<int, String> entry) {
                          final String jalur = entry.value;
                          final int kuotaA = schoolA.kuota[jalur] ?? 0;
                          final int kuotaB = schoolB.kuota[jalur] ?? 0;
                          final _ComparisonWinner jalurWinner =
                              _higherWins(kuotaA, kuotaB);
                          final bool isLast = entry.key ==
                              PpdbConstants.daftarJalurPpdb.length - 1;

                          return Padding(
                            padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
                            child: _ComparisonMetricRow(
                              label: jalur,
                              winner: jalurWinner,
                              leftValue: kuotaA > 0 ? '$kuotaA kursi' : '—',
                              rightValue: kuotaB > 0 ? '$kuotaB kursi' : '—',
                              dense: true,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 20),

                _ComparisonCustomRow(
                  label: 'Fasilitas',
                  icon: Icons.apartment_rounded,
                  winner: fasilitasWinner,
                  leftChild: _FacilityComparisonCell(
                    fasilitas: schoolA.fasilitas,
                    isWinner: fasilitasWinner == _ComparisonWinner.left,
                  ),
                  rightChild: _FacilityComparisonCell(
                    fasilitas: schoolB.fasilitas,
                    isWinner: fasilitasWinner == _ComparisonWinner.right,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ComparedSchoolHeaderCard extends StatelessWidget {
  const _ComparedSchoolHeaderCard({
    required this.slotLabel,
    required this.school,
    required this.accentColor,
    required this.onReplace,
    required this.onRemove,
    this.extraLine,
  });

  final String slotLabel;
  final SchoolModel school;
  final Color accentColor;
  final VoidCallback onReplace;
  final VoidCallback onRemove;
  final String? extraLine;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accentColor.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(11),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                '$slotLabel • ${school.jenjang}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: accentColor,
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              school.namaSekolah,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              extraLine != null
                  ? '${school.status} • $extraLine'
                  : school.status,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
            ),
            const Spacer(),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReplace,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppTheme.minTouchTargetSize),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      textStyle: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    child: const Text(
                      'Ganti',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  onPressed: onRemove,
                  tooltip: 'Hapus ${school.namaSekolah}',
                  style: IconButton.styleFrom(
                    foregroundColor: AppTheme.adaptiveError(context),
                    backgroundColor: AppTheme.adaptiveErrorBg(context),
                    minimumSize: const Size(
                      AppTheme.minTouchTargetSize,
                      AppTheme.minTouchTargetSize,
                    ),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 18),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonMetricRow extends StatelessWidget {
  const _ComparisonMetricRow({
    required this.label,
    required this.winner,
    required this.leftValue,
    required this.rightValue,
    this.icon,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final _ComparisonWinner winner;
  final String leftValue;
  final String rightValue;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final TextStyle? valueStyle =
        dense ? theme.textTheme.bodySmall : theme.textTheme.titleSmall;

    return _ComparisonCustomRow(
      label: label,
      icon: icon,
      winner: winner,
      dense: dense,
      leftChild: Text(
        leftValue,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: valueStyle?.copyWith(
          fontWeight: FontWeight.w700,
          color: winner == _ComparisonWinner.left
              ? AppTheme.adaptiveAman(context)
              : theme.colorScheme.onSurface,
        ),
      ),
      rightChild: Text(
        rightValue,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: valueStyle?.copyWith(
          fontWeight: FontWeight.w700,
          color: winner == _ComparisonWinner.right
              ? AppTheme.adaptiveAman(context)
              : theme.colorScheme.onSurface,
        ),
      ),
    );
  }
}

class _ComparisonCustomRow extends StatelessWidget {
  const _ComparisonCustomRow({
    required this.label,
    required this.winner,
    required this.leftChild,
    required this.rightChild,
    this.icon,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final _ComparisonWinner winner;
  final Widget leftChild;
  final Widget rightChild;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(
                icon,
                size: 15,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: dense ? 11.5 : 12.5,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _ComparisonValueBox(
                  isWinner: winner == _ComparisonWinner.left,
                  dense: dense,
                  child: leftChild,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ComparisonValueBox(
                  isWinner: winner == _ComparisonWinner.right,
                  dense: dense,
                  child: rightChild,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ComparisonValueBox extends StatelessWidget {
  const _ComparisonValueBox({
    required this.isWinner,
    required this.child,
    this.dense = false,
  });

  final bool isWinner;
  final Widget child;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color aman = AppTheme.adaptiveAman(context);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: dense ? 9 : 10,
        vertical: dense ? 7 : 9,
      ),
      decoration: BoxDecoration(
        color: isWinner
            ? AppTheme.adaptiveAmanBg(context)
                .withValues(alpha: AppTheme.isDark(context) ? 0.9 : 0.72)
            : (dense
                ? theme.cardColor
                : AppTheme.adaptiveElevated(context)
                    .withValues(alpha: AppTheme.isDark(context) ? 0.55 : 0.65)),
        borderRadius: BorderRadius.circular(10),
        border: isWinner
            ? Border.all(color: aman.withValues(alpha: 0.35), width: 1)
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(child: child),
          if (isWinner) ...<Widget>[
            const SizedBox(width: 4),
            Icon(
              Icons.check_circle_rounded,
              size: 15,
              color: aman,
            ),
          ],
        ],
      ),
    );
  }
}

class _FacilityComparisonCell extends StatelessWidget {
  const _FacilityComparisonCell({
    required this.fasilitas,
    required this.isWinner,
  });

  final List<String> fasilitas;
  final bool isWinner;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<String> previewItems = fasilitas.take(3).toList();
    final int remainingCount = fasilitas.length - previewItems.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '${fasilitas.length} fasilitas',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: isWinner
                ? AppTheme.adaptiveAman(context)
                : theme.colorScheme.onSurface,
          ),
        ),
        if (previewItems.isNotEmpty) ...<Widget>[
          const SizedBox(height: 5),
          ...previewItems.map(
            (String item) => Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                '• $item',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: theme.colorScheme.onSurface,
                  height: 1.3,
                ),
              ),
            ),
          ),
          if (remainingCount > 0)
            Text(
              '+$remainingCount lainnya',
              style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ],
    );
  }
}

/// 1 Kartu ringkas **Profil Nilai Siswa**: slider + input Nilai Rapor dan
/// 2 pill toggle kompak untuk **Afirmasi** & **Mutasi**.
class _AdvisorInputCard extends StatelessWidget {
  const _AdvisorInputCard({
    required this.rataRataRapor,
    required this.raporController,
    required this.memilikiDokumenAfirmasi,
    required this.memilikiSuratMutasi,
    required this.onSliderChanged,
    required this.onTextChanged,
    required this.onTextEditingComplete,
    required this.onAfirmasiChanged,
    required this.onMutasiChanged,
    this.autoFillNote,
    this.fallbackSchoolSelector,
  });

  final double rataRataRapor;
  final TextEditingController raporController;
  final bool memilikiDokumenAfirmasi;
  final bool memilikiSuratMutasi;
  final ValueChanged<double> onSliderChanged;
  final ValueChanged<String> onTextChanged;
  final VoidCallback onTextEditingComplete;
  final ValueChanged<bool> onAfirmasiChanged;
  final ValueChanged<bool> onMutasiChanged;
  final String? autoFillNote;
  final Widget? fallbackSchoolSelector;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      key: const Key('advisor_profile_card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Baris Nilai Rapor + Input angka
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Profil Nilai Siswa',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Text(
                        'Rata-rata rapor (0–100)',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      if (autoFillNote != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          autoFillNote!,
                          key: const Key('advisor_autofill_note'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 82,
                  child: TextField(
                    key: const Key('advisor_rapor_textfield'),
                    controller: raporController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.adaptivePrimaryText(context),
                      fontFeatures: AppTheme.tabularFigures,
                    ),
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                    ],
                    onChanged: onTextChanged,
                    onEditingComplete: onTextEditingComplete,
                    decoration: InputDecoration(
                      isDense: true,
                      filled: true,
                      fillColor: AppTheme.adaptiveSubtleSurface(context),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                      hintText: '85.0',
                    ),
                  ),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 4,
                activeTrackColor: AppTheme.primaryBlue,
                inactiveTrackColor: AppTheme.dividerColor,
                thumbColor: AppTheme.primaryBlue,
                overlayColor: AppTheme.primaryBlue.withValues(alpha: 0.14),
                valueIndicatorColor: AppTheme.primaryDark,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
              ),
              child: Slider(
                key: const Key('advisor_rapor_slider'),
                value: rataRataRapor.clamp(0.0, 100.0),
                min: 0.0,
                max: 100.0,
                divisions: 200,
                label: rataRataRapor.toStringAsFixed(1),
                onChanged: onSliderChanged,
              ),
            ),

            // 2 Pill Toggle Kompak: Afirmasi & Mutasi (minHeight >= 48dp)
            Row(
              children: <Widget>[
                Expanded(
                  child: _AdvisorPillToggle(
                    key: const Key('advisor_afirmasi_switch'),
                    label: 'Afirmasi',
                    caption: 'KIP / PKH',
                    icon: Icons.volunteer_activism_outlined,
                    selected: memilikiDokumenAfirmasi,
                    activeColor: theme.colorScheme.secondary,
                    activeBackground:
                        AppTheme.adaptiveSecondaryContainer(context),
                    onTap: () => onAfirmasiChanged(!memilikiDokumenAfirmasi),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _AdvisorPillToggle(
                    key: const Key('advisor_mutasi_switch'),
                    label: 'Mutasi',
                    caption: 'SK Pindah',
                    icon: Icons.swap_horiz_rounded,
                    selected: memilikiSuratMutasi,
                    activeColor: theme.colorScheme.primary,
                    activeBackground: theme.colorScheme.primaryContainer,
                    onTap: () => onMutasiChanged(!memilikiSuratMutasi),
                  ),
                ),
              ],
            ),

            // Dropdown pilih sekolah bila komparasi masih kosong
            if (fallbackSchoolSelector != null) ...<Widget>[
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
              fallbackSchoolSelector!,
            ],
          ],
        ),
      ),
    );
  }
}

class _AdvisorPillToggle extends StatelessWidget {
  const _AdvisorPillToggle({
    super.key,
    required this.label,
    required this.caption,
    required this.icon,
    required this.selected,
    required this.activeColor,
    required this.activeBackground,
    required this.onTap,
  });

  final String label;
  final String caption;
  final IconData icon;
  final bool selected;
  final Color activeColor;
  final Color activeBackground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      toggled: selected,
      button: true,
      label: '$label ($caption)',
      child: Material(
        color: selected
            ? activeBackground
            : AppTheme.adaptiveSubtleSurface(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? activeColor : colorScheme.outlineVariant,
            width: selected ? 1.4 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppTheme.minTouchTargetSize,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                children: <Widget>[
                  Icon(
                    icon,
                    size: 18,
                    color: selected
                        ? activeColor
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                            height: 1.15,
                          ),
                        ),
                        Text(
                          caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: selected
                                ? activeColor
                                : colorScheme.onSurfaceVariant,
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.w400,
                            height: 1.15,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 18,
                    color: selected ? activeColor : colorScheme.outline,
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

class _AdvisorRecommendationCard extends StatelessWidget {
  const _AdvisorRecommendationCard({
    required this.school,
    required this.result,
    this.onStartSandbox,
  });

  final SchoolModel school;
  final RekomendasiJalurResult result;
  final VoidCallback? onStartSandbox;

  Color _peluangForeground(BuildContext context, TingkatPeluang peluang) {
    switch (peluang) {
      case TingkatPeluang.tinggi:
        return AppTheme.adaptiveAman(context);
      case TingkatPeluang.sedang:
        return AppTheme.adaptiveWaspada(context);
      case TingkatPeluang.rendah:
        return AppTheme.adaptiveError(context);
    }
  }

  Color _peluangBackground(BuildContext context, TingkatPeluang peluang) {
    switch (peluang) {
      case TingkatPeluang.tinggi:
        return AppTheme.adaptiveAmanBg(context);
      case TingkatPeluang.sedang:
        return AppTheme.adaptiveWaspadaBg(context);
      case TingkatPeluang.rendah:
        return AppTheme.adaptiveErrorBg(context);
    }
  }

  String _buildCompactConclusion(EvaluasiJalur? bestEval) {
    if (bestEval != null && !bestEval.memenuhiSyarat) {
      return 'Belum memenuhi syarat; cek dokumen atau sekolah lain.';
    }

    switch (result.jalurTerbaik) {
      case PpdbConstants.jalurZonasi:
        switch (result.tingkatPeluang) {
          case TingkatPeluang.tinggi:
            return 'Rumah sangat dekat dengan sekolah ini.';
          case TingkatPeluang.sedang:
            return 'Jarak cukup dekat; pantau pendaftar lain.';
          case TingkatPeluang.rendah:
            return 'Jarak cukup jauh; siapkan sekolah lain.';
        }
      case PpdbConstants.jalurPrestasi:
        switch (result.tingkatPeluang) {
          case TingkatPeluang.tinggi:
            return 'Nilai rapor sangat kuat di jalur ini.';
          case TingkatPeluang.sedang:
            return 'Nilai rapor cukup bersaing di jalur ini.';
          case TingkatPeluang.rendah:
            return 'Pilih sekolah yang sesuai nilai rapor.';
        }
      case PpdbConstants.jalurAfirmasi:
        switch (result.tingkatPeluang) {
          case TingkatPeluang.tinggi:
            return 'Kartu KIP/PKH/DTKS terpenuhi & rumah dekat sekolah.';
          case TingkatPeluang.sedang:
            return 'Syarat terpenuhi; kuota terbatas, jarak tetap jadi pembanding.';
          case TingkatPeluang.rendah:
            return 'Kuota terbatas & jarak jauh; siapkan sekolah cadangan.';
        }
      case PpdbConstants.jalurMutasi:
        switch (result.tingkatPeluang) {
          case TingkatPeluang.tinggi:
            return 'Surat pindah tugas terpenuhi & rumah dekat sekolah.';
          case TingkatPeluang.sedang:
            return 'Syarat terpenuhi; kursi Mutasi sangat terbatas.';
          case TingkatPeluang.rendah:
            return 'Kursi Mutasi sangat terbatas & jarak jauh.';
        }
      default:
        return 'Jalur dengan peluang terbaik saat ini.';
    }
  }

  String _requirementHint(String jalur) {
    switch (jalur) {
      case PpdbConstants.jalurZonasi:
        return 'Syarat utama: KK min. 1 tahun & koordinat domisili.';
      case PpdbConstants.jalurPrestasi:
        return 'Syarat utama: Rapor 5 semester & piagam (opsional).';
      case PpdbConstants.jalurAfirmasi:
        return 'Syarat utama: KIP / PKH / bukti terdaftar DTKS aktif.';
      case PpdbConstants.jalurMutasi:
        return 'Syarat utama: SK penugasan pindah tugas orang tua.';
      default:
        return 'Siapkan dokumen verifikasi sesuai ketentuan dinas.';
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color fg = _peluangForeground(context, result.tingkatPeluang);
    final Color bg = _peluangBackground(context, result.tingkatPeluang);
    final EvaluasiJalur? bestEval =
        result.rincianJalur.isNotEmpty ? result.rincianJalur.first : null;
    final bool isQualified = bestEval?.memenuhiSyarat ?? true;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Header Sekolah
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        school.namaSekolah,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${school.jenjang} • Akreditasi ${school.akreditasi}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 175),
                  child: ZonasiBadge(
                    jarakMeter: result.jarakMeter,
                    compact: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Banner Rekomendasi Terbaik (mencolok & super singkat)
            Container(
              key: Key('advisor_summary_box_${school.idSchool}'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: fg.withValues(alpha: 0.38)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'JALUR PALING COCOK',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                color: fg,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Jalur ${result.jalurTerbaik}',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _buildCompactConclusion(bestEval),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurface,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: fg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Text(
                              'Skor Kecocokan',
                              style: TextStyle(
                                fontSize: 8.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                                letterSpacing: 0.1,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FluidAnimatedNumber(
                              value: isQualified ? result.skorTerbaik : 0,
                              suffix: '%',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                height: 1.05,
                                letterSpacing: -0.3,
                                fontFeatures: AppTheme.tabularFigures,
                              ),
                            ),
                            const SizedBox(height: 1),
                            Text(
                              isQualified
                                  ? result.tingkatPeluang.label
                                  : 'Belum',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (onStartSandbox != null) ...<Widget>[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: onStartSandbox,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(
                          AppTheme.minTouchTargetSize,
                        ),
                      ),
                      icon: const Icon(
                        Icons.assignment_turned_in_rounded,
                        size: 18,
                      ),
                      label: Text(
                        'Simulasi Jalur ${result.jalurTerbaik}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Header Daftar Expandable 4 Jalur PPDB
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Rincian 4 Jalur Masuk',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.adaptivePrimaryText(context),
                    ),
                  ),
                ),
                Text(
                  'Ketuk untuk detail',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppTheme.adaptiveTextHint(context),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // 4 Expandable Cards terkelompok rapi dengan 1px divider halus
            Container(
              decoration: BoxDecoration(
                color: AppTheme.adaptiveElevated(context)
                    .withValues(alpha: AppTheme.isDark(context) ? 0.55 : 0.55),
                borderRadius: BorderRadius.circular(AppTheme.radiusMd),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: List<Widget>.generate(
                  result.rincianJalur.length * 2 - 1,
                  (int idx) {
                    if (idx.isOdd) {
                      return Divider(
                        height: 1,
                        thickness: 1,
                        indent: 12,
                        endIndent: 12,
                        color: AppTheme.adaptiveBorder(context),
                      );
                    }
                    final EvaluasiJalur item = result.rincianJalur[idx ~/ 2];
                    final bool isBest = item.jalur == result.jalurTerbaik &&
                        item.memenuhiSyarat;
                    final Color itemFg = item.memenuhiSyarat
                        ? _peluangForeground(context, item.tingkatPeluang)
                        : theme.colorScheme.onSurfaceVariant;
                    final Color itemBg = item.memenuhiSyarat
                        ? _peluangBackground(context, item.tingkatPeluang)
                        : AppTheme.adaptiveElevated(context);

                    return _ExpandablePathwayCard(
                      tileKey: Key(
                        'advisor_pathway_tile_${school.idSchool}_${item.jalur}',
                      ),
                      detailKey: Key(
                        'advisor_pathway_detail_${school.idSchool}_${item.jalur}',
                      ),
                      item: item,
                      isBest: isBest,
                      accentColor: itemFg,
                      badgeBackground: itemBg,
                      requirementHint: _requirementHint(item.jalur),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kartu lipat (`ExpansionTile`) untuk tiap jalur PPDB pada Smart Advisor.
///
/// Saat tertutup hanya menampilkan Nama Jalur, Kuota kursi, *progress bar*,
/// dan persentase peluang; saat diketuk menampilkan alasan & syarat jalurnya.
class _ExpandablePathwayCard extends StatelessWidget {
  const _ExpandablePathwayCard({
    required this.tileKey,
    required this.detailKey,
    required this.item,
    required this.isBest,
    required this.accentColor,
    required this.badgeBackground,
    required this.requirementHint,
  });

  final Key tileKey;
  final Key detailKey;
  final EvaluasiJalur item;
  final bool isBest;
  final Color accentColor;
  final Color badgeBackground;
  final String requirementHint;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final double progress = (item.skor / 100.0).clamp(0.0, 1.0);

    return Material(
      type: MaterialType.transparency,
      child: ExpansionTile(
        key: tileKey,
        initiallyExpanded: false,
        maintainState: false,
        tilePadding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        minTileHeight: AppTheme.minTouchTargetSize,
        shape: const Border(),
        collapsedShape: const Border(),
        backgroundColor: isBest
            ? accentColor.withValues(alpha: 0.04)
            : Colors.transparent,
        collapsedBackgroundColor: isBest
            ? accentColor.withValues(alpha: 0.04)
            : Colors.transparent,
        iconColor: colorScheme.onSurfaceVariant,
        collapsedIconColor: colorScheme.onSurfaceVariant,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          item.jalur,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${item.kuotaJalur} kursi',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBackground,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: item.memenuhiSyarat
                      ? FluidAnimatedNumber(
                          value: item.skor,
                          suffix: '%',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                            fontFeatures: AppTheme.tabularFigures,
                          ),
                        )
                      : Text(
                          '—',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                          ),
                        ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            FluidProgressBar(
              value: progress,
              height: 5.5,
              color: accentColor,
              backgroundColor: AppTheme.adaptiveBorder(context),
              semanticsLabel: 'Skor kecocokan jalur ${item.jalur}',
              semanticsValue:
                  item.memenuhiSyarat ? '${item.skor.round()}%' : '0%',
            ),
          ],
        ),
        children: <Widget>[
          const Divider(height: 12),
          Column(
            key: detailKey,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    item.memenuhiSyarat
                        ? Icons.check_circle_outline_rounded
                        : Icons.info_outline_rounded,
                    size: 14,
                    color: accentColor,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    item.memenuhiSyarat
                        ? 'Skor Kecocokan ${item.tingkatPeluang.label}'
                        : 'Belum Memenuhi Syarat',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                item.alasan,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                requirementHint,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SchoolPickerBottomSheet extends StatefulWidget {
  const _SchoolPickerBottomSheet({
    required this.provider,
    required this.onSelected,
    this.replacingSchool,
  });

  final SchoolProvider provider;
  final SchoolModel? replacingSchool;
  final ValueChanged<SchoolModel> onSelected;

  @override
  State<_SchoolPickerBottomSheet> createState() =>
      _SchoolPickerBottomSheetState();
}

class _SchoolPickerBottomSheetState extends State<_SchoolPickerBottomSheet> {
  String _searchQuery = '';

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String normalizedQuery = _searchQuery.trim().toLowerCase();
    final List<SchoolModel> schools = widget.provider.allSchools
        .where((SchoolModel school) {
          if (normalizedQuery.isEmpty) return true;
          return school.namaSekolah.toLowerCase().contains(normalizedQuery) ||
              school.jenjang.toLowerCase().contains(normalizedQuery) ||
              school.alamatPosko.toLowerCase().contains(normalizedQuery);
        })
        .toList();

    final bool isReplacing = widget.replacingSchool != null;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.48,
      maxChildSize: 0.92,
      builder: (BuildContext context, ScrollController scrollController) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    isReplacing
                        ? 'Ganti Sekolah'
                        : 'Pilih Sekolah',
                    style: theme.textTheme.titleLarge,
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    onChanged: (String value) =>
                        setState(() => _searchQuery = value),
                    decoration: const InputDecoration(
                      hintText: 'Cari nama sekolah atau jenjang...',
                      isDense: true,
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: AppTheme.primaryBlue,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(),
            Expanded(
              child: schools.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Tidak ada hasil untuk "$_searchQuery".',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      itemCount: schools.length,
                      separatorBuilder: (BuildContext context, int index) =>
                          const Divider(indent: 16, endIndent: 16),
                      itemBuilder: (BuildContext context, int index) {
                        final SchoolModel school = schools[index];
                        final double distanceMeters =
                            widget.provider.getDistanceMeters(school);
                        final bool isCurrentTarget =
                            widget.replacingSchool?.idSchool == school.idSchool;
                        final bool isAlreadyCompared =
                            widget.provider.isSchoolCompared(school.idSchool);
                        final bool isDisabled =
                            isAlreadyCompared && !isCurrentTarget;

                        return ListTile(
                          enabled: !isDisabled,
                          selected: isAlreadyCompared,
                          selectedTileColor: AppTheme.primaryContainer
                              .withValues(alpha: 0.35),
                          title: Text(
                            school.namaSekolah,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: isDisabled
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: <Widget>[
                                ZonasiBadge(
                                  jarakMeter: distanceMeters,
                                  compact: true,
                                ),
                                Text(
                                  '${school.jenjang} • Akreditasi ${school.akreditasi}',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          trailing: isAlreadyCompared
                              ? Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.secondaryContainer,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    isCurrentTarget ? 'Saat Ini' : 'Dipilih',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.secondaryDark,
                                    ),
                                  ),
                                )
                              : const Icon(
                                  Icons.add_circle_outline_rounded,
                                  color: AppTheme.primaryBlue,
                                ),
                          onTap: isDisabled
                              ? null
                              : () => widget.onSelected(school),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
