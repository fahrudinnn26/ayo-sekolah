import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/core/utils/user_level_helper.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/review_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/admin_dashboard_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_photo_viewer_screen.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/screens/settings_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_page_route.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/cloud_status_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/premium_icon_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/profile_photo_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/role_profile_sheets.dart';
import 'package:ayo_sekolah/presentation/widgets/user_avatar_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/user_level_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Tab ke-4 — Layar **Profil**.
///
/// Menampilkan tata letak terstruktur yang lega dan adaptif Light/Dark Mode:
/// 1. **Kartu Header Profil Modern** berlatar gradien halus dengan
///    [UserAvatarWidget] (dapat diketuk untuk ganti foto bagi akun terdaftar),
///    nama lengkap, email, dan *pill badge* peran berwarna jelas.
/// 2. **Bagian Akses Cepat (Grouped Card)**: kartu menonjol **Panel Admin &
///    Operator** (khusus Admin) dan tile **Pengaturan Aplikasi**.
/// 3. **Bagian Sekolah Disimpan (Bookmark)** dengan *empty state* bersih.
/// 4. **Tombol Keluar Akun** (atau **Masuk / Daftar Akun** untuk Tamu) di bawah.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    this.onBackToHome,
    this.onStartSandboxSimulation,
    this.onReplayTutorial,
    this.enableNetworkTiles = true,
  });

  /// Callback opsional untuk berpindah ke Tab 1 (Beranda).
  final VoidCallback? onBackToHome;

  /// Callback saat pengguna menekan "Simulasi Daftar" pada halaman detail
  /// sekolah yang dibuka dari daftar tersimpan.
  final ValueChanged<SchoolModel>? onStartSandboxSimulation;

  /// Callback opsional untuk langsung kembali ke Beranda dan memutar ulang
  /// tutorial sorot 4 langkah.
  final VoidCallback? onReplayTutorial;

  /// Mengaktifkan pemuatan ubin peta jaringan saat membuka layar turunan
  /// (misal [AdminDashboardScreen] / [SchoolDetailScreen]).
  final bool enableNetworkTiles;

  _RoleBadgeStyle _roleStyle(BuildContext context, String role) {
    final bool isDark = AppTheme.isDark(context);
    switch (role) {
      case AppUserModel.roleOrangTua:
        return _RoleBadgeStyle(
          background: AppTheme.adaptivePrimaryContainer(context),
          foreground: isDark
              ? AppTheme.darkOnPrimaryContainer
              : AppTheme.primaryDark,
          border: AppTheme.adaptivePrimary(context).withValues(alpha: 0.28),
          avatarGradient: isDark
              ? const <Color>[Color(0xFF047857), Color(0xFF10B981)]
              : const <Color>[Color(0xFF065F46), Color(0xFF10B981)],
          icon: Icons.family_restroom_rounded,
        );
      case AppUserModel.roleSiswa:
        return _RoleBadgeStyle(
          background: AppTheme.adaptiveInfoBg(context),
          foreground: AppTheme.adaptiveInfo(context),
          border: AppTheme.adaptiveInfo(context).withValues(alpha: 0.28),
          avatarGradient: const <Color>[Color(0xFF0284C7), Color(0xFF0D9488)],
          icon: Icons.school_rounded,
        );
      case AppUserModel.roleAdmin:
        return _RoleBadgeStyle(
          background: AppTheme.adaptiveWaspadaBg(context),
          foreground: AppTheme.adaptiveWaspada(context),
          border: AppTheme.adaptiveWaspada(context).withValues(alpha: 0.34),
          avatarGradient: const <Color>[Color(0xFFB45309), Color(0xFFF59E0B)],
          icon: Icons.admin_panel_settings_rounded,
        );
      case AppUserModel.roleTamu:
      default:
        return _RoleBadgeStyle(
          background: AppTheme.adaptiveElevated(context),
          foreground: AppTheme.adaptiveTextSecondary(context),
          border: Theme.of(context).colorScheme.outlineVariant,
          avatarGradient: const <Color>[Color(0xFF475569), Color(0xFF64748B)],
          icon: Icons.person_outline_rounded,
        );
    }
  }

  List<Color> _jenjangGradient(String jenjang) {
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

  void _openSchoolDetail(BuildContext context, SchoolModel school) {
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (BuildContext routeContext) => SchoolDetailScreen(
          school: school,
          onStartSandboxSimulation: onStartSandboxSimulation,
          enableNetworkTiles: enableNetworkTiles,
        ),
      ),
    );
  }

  void _openAdminDashboard(BuildContext context) {
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (BuildContext routeContext) => AdminDashboardScreen(
          enableNetworkTiles: enableNetworkTiles,
        ),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (BuildContext routeContext) => SettingsScreen(
          onReplayTutorial: onReplayTutorial != null
              ? () {
                  if (Navigator.of(routeContext).canPop()) {
                    Navigator.of(routeContext).pop();
                  }
                  onReplayTutorial!();
                }
              : null,
        ),
      ),
    );
  }

  void _handleReplayTutorial(BuildContext context) {
    if (onReplayTutorial != null) {
      onReplayTutorial!();
      return;
    }
    try {
      context.read<SettingsProvider>().triggerReplayTutorial();
    } on ProviderNotFoundException {
      // Aman bila ProfileScreen dijalankan terpisah tanpa SettingsProvider.
    }
    onBackToHome?.call();
  }

  Future<void> _confirmLogout(BuildContext context, AppUserModel user) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          key: const Key('profile_logout_dialog'),
          icon: const Center(
            child: PremiumIconBadge.rose(
              icon: Icons.logout_rounded,
              size: 46,
              borderRadius: 14,
              iconSize: 23,
            ),
          ),
          title: Text(user.isGuest ? 'Akhiri Sesi Tamu?' : 'Keluar Akun?'),
          content: Text(
            user.isGuest
                ? 'Anda akan kembali ke halaman Masuk & Daftar Akun.'
                : 'Anda akan keluar dari akun "${user.nama}" (${user.email}). '
                    'Sekolah tersimpan dan draf simulasi Anda tetap aman.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton.icon(
              key: const Key('profile_logout_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.statusBerisiko,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Keluar'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool success = await authProvider.logout();
    if (!context.mounted || success) return;

    if (authProvider.errorMessage != null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(authProvider.errorMessage!),
          backgroundColor: AppTheme.adaptiveError(context),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _handleGuestSwitchToAuth(BuildContext context) async {
    await context.read<AuthProvider>().logout();
  }

  int _watchTotalDraftsSafely(BuildContext context) {
    try {
      return context.select<SandboxProvider, int>(
        (SandboxProvider p) => p.totalDrafts,
      );
    } on ProviderNotFoundException {
      return 0;
    }
  }

  int _watchUserReviewCountSafely(BuildContext context, String userId) {
    if (userId.trim().isEmpty) return 0;
    try {
      return context.select<ReviewProvider, int>(
        (ReviewProvider p) => p.userReviewCount(userId),
      );
    } on ProviderNotFoundException {
      return 0;
    }
  }

  void _showHowToLevelUpSheet(
    BuildContext context, {
    required AppUserModel user,
    required UserLevelInfo levelInfo,
    required UserXpBreakdown breakdown,
  }) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return _LevelGuideBottomSheet(
          user: user,
          levelInfo: levelInfo,
          breakdown: breakdown,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final SchoolProvider schoolProvider = context.watch<SchoolProvider>();
    final AppUserModel? user = authProvider.currentUser;

    if (user == null) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: colorScheme.primary),
        ),
      );
    }

    final int totalDrafts =
        user.isGuest ? 0 : _watchTotalDraftsSafely(context);
    final int userReviewCount =
        user.isGuest ? 0 : _watchUserReviewCountSafely(context, user.uid);
    final UserLevelInfo levelInfo = calculateUserLevel(
      user: user,
      bookmarkCount: user.bookmarks.length,
      draftCount: totalDrafts,
      reviewCount: userReviewCount,
    );
    final UserXpBreakdown? xpBreakdown = (user.isSiswa || user.isOrangTua)
        ? UserLevelHelper.calculateBreakdown(
            user: user,
            bookmarkCount: user.bookmarks.length,
            draftCount: totalDrafts,
            reviewCount: userReviewCount,
          )
        : null;
    final int totalDraftsForAdmin = user.isAdmin ? totalDrafts : 0;
    final List<SchoolModel> allCachedSchools =
        user.isAdmin ? schoolProvider.cachedAllSchools : const <SchoolModel>[];
    final int verifiedPhotoSchoolCount = user.isAdmin
        ? allCachedSchools.where((SchoolModel s) => s.isPhotoVerified).length
        : 0;

    final _RoleBadgeStyle roleStyle = _roleStyle(context, user.role);
    final List<SchoolModel> bookmarkedSchools = <SchoolModel>[];
    if (!user.isGuest) {
      for (final String schoolId in user.bookmarks) {
        final SchoolModel? school = schoolProvider.getSchoolById(schoolId);
        if (school != null) {
          bookmarkedSchools.add(school);
        }
      }
    }

    final Color errorColor = AppTheme.adaptiveError(context);
    final Color waspadaColor = AppTheme.adaptiveWaspada(context);

    return Scaffold(
      key: const Key('profile_screen'),
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Profil'),
            Text(
              'Akun & sekolah disimpan',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('profile_settings_appbar_button'),
            tooltip: 'Pengaturan',
            onPressed: () => _openSettings(context),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
          // ===================================================================
          // 1. KARTU HEADER PROFIL MODERN
          // ===================================================================
          StaggeredFadeSlide(
            index: 0,
            verticalOffset: 12,
            child: _ProfileHeaderCard(
              user: user,
              roleStyle: roleStyle,
              levelInfo: levelInfo,
              bookmarkCount: bookmarkedSchools.length,
              isCloudConnected: schoolProvider.isCloudConnected,
              projectId: schoolProvider.firebaseProjectId,
              onAvatarTap: () => openProfilePhotoViewer(
                context,
                nama: user.nama,
                photoUrl: user.photoUrl,
                isGuest: user.isGuest,
                heroTag: profileAvatarHeroTag(user.uid),
                levelInfo: user.isGuest ? null : levelInfo,
                avatarGradient: roleStyle.avatarGradient,
              ),
              onEditPhotoTap: user.isGuest
                  ? null
                  : () => showChangeProfilePhotoSheet(context),
            ),
          ),

          // Kartu ringkas Lencana & Level Saya khusus akun terdaftar non-Admin
          if ((user.isSiswa || user.isOrangTua) &&
              xpBreakdown != null) ...<Widget>[
            const SizedBox(height: 12),
            StaggeredFadeSlide(
              index: 0,
              verticalOffset: 10,
              child: _UserLevelProgressCard(
                levelInfo: levelInfo,
                onTapGuide: () => _showHowToLevelUpSheet(
                  context,
                  user: user,
                  levelInfo: levelInfo,
                  breakdown: xpBreakdown,
                ),
              ),
            ),
          ],

          // Ajakan masuk khusus Tamu
          if (user.isGuest) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              key: const Key('profile_guest_cta_card'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const <Color>[Color(0xFF0A2E24), Color(0xFF111827)]
                      : const <Color>[Color(0xFFECFDF5), Color(0xFFD1FAE5)],
                ),
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.30),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const PremiumIconBadge.emerald(
                    icon: Icons.verified_user_rounded,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Buka Fitur Lengkap',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pasang foto profil, simpan sekolah favorit, dan buat simulasi daftar.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            key: const Key('profile_guest_login_button'),
                            onPressed: authProvider.isLoading
                                ? null
                                : () => _handleGuestSwitchToAuth(context),
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                            ),
                            icon: const Icon(Icons.login_rounded, size: 18),
                            label: const Text('Masuk / Daftar Akun'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          // ===================================================================
          // 1B. FITUR PROFIL SPESIFIK PER PERAN (SISWA / ORANG TUA / ADMIN)
          // ===================================================================
          if (user.isSiswa) ...<Widget>[
            const SizedBox(height: 14),
            const _ProfileSectionLabel(title: 'Data Akademik & Lokasi'),
            const SizedBox(height: 8),
            StaggeredFadeSlide(
              index: 1,
              verticalOffset: 12,
              child: _StudentAcademicProfileCard(
                user: user,
                onEdit: () => showStudentAcademicProfileSheet(context),
              ),
            ),
            const SizedBox(height: 10),
            StaggeredFadeSlide(
              index: 1,
              verticalOffset: 12,
              child: _HomeLocationProfileCard(
                user: user,
                title: 'Titik Lokasi Rumah',
                isLoading:
                    authProvider.isLoading || schoolProvider.isLoadingLocation,
                onPickMap: () => pickAndSaveHomeLocationViaMap(
                  context,
                  enableNetworkTiles: enableNetworkTiles,
                  isFamilyHome: false,
                ),
                onUseGps: () => saveCurrentGpsAsHomeLocation(
                  context,
                  isFamilyHome: false,
                ),
                onEditLabel: () => showEditHomeLabelDialog(context),
              ),
            ),
          ] else if (user.isOrangTua) ...<Widget>[
            const SizedBox(height: 14),
            _ProfileSectionLabel(
              title: 'Daftar Anak',
              trailing: TextButton.icon(
                key: const Key('profile_add_child_button'),
                onPressed: authProvider.isLoading
                    ? null
                    : () => showChildProfileFormSheet(context),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: const Text(
                  'Tambah Anak',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 6),
            StaggeredFadeSlide(
              index: 1,
              verticalOffset: 12,
              child: _ParentChildrenCard(
                children: user.children,
                activeChildId: authProvider.activeChildId,
                onSelectChild: authProvider.selectActiveChild,
                onAddChild: () => showChildProfileFormSheet(context),
                onEditChild: (ChildProfileModel child) =>
                    showChildProfileFormSheet(context, existingChild: child),
                onDeleteChild: (ChildProfileModel child) =>
                    confirmAndDeleteChildProfile(context, child),
              ),
            ),
            const SizedBox(height: 10),
            StaggeredFadeSlide(
              index: 1,
              verticalOffset: 12,
              child: _HomeLocationProfileCard(
                user: user,
                title: 'Titik Lokasi Rumah Keluarga',
                isLoading:
                    authProvider.isLoading || schoolProvider.isLoadingLocation,
                onPickMap: () => pickAndSaveHomeLocationViaMap(
                  context,
                  enableNetworkTiles: enableNetworkTiles,
                  isFamilyHome: true,
                ),
                onUseGps: () => saveCurrentGpsAsHomeLocation(
                  context,
                  isFamilyHome: true,
                ),
                onEditLabel: () => showEditHomeLabelDialog(context),
              ),
            ),
          ] else if (user.isAdmin) ...<Widget>[
            const SizedBox(height: 14),
            const _ProfileSectionLabel(title: 'Ringkasan Operasional'),
            const SizedBox(height: 6),
            StaggeredFadeSlide(
              index: 1,
              verticalOffset: 10,
              child: _AdminOperationalSummaryCard(
                totalSchools: allCachedSchools.length,
                verifiedPhotos: verifiedPhotoSchoolCount,
                totalDrafts: totalDraftsForAdmin,
              ),
            ),
          ],

          SizedBox(height: user.isAdmin ? 14 : 22),

          // ===================================================================
          // 2. BAGIAN AKSES CEPAT (GROUPED CARD)
          // ===================================================================
          const _ProfileSectionLabel(title: 'Akses Cepat'),
          const SizedBox(height: 8),

          if (user.isAdmin) ...<Widget>[
            Container(
              key: const Key('profile_admin_panel_card'),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? const <Color>[Color(0xFF2B2009), Color(0xFF111827)]
                      : const <Color>[Color(0xFFFFFBEB), Color(0xFFFFFFFF)],
                ),
                borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                border: Border.all(
                  color: waspadaColor.withValues(alpha: 0.42),
                  width: 1.2,
                ),
                boxShadow: AppTheme.adaptiveCardShadow(context),
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const Key('profile_admin_panel_button'),
                  onTap: () => _openAdminDashboard(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    child: Row(
                      children: <Widget>[
                        const PremiumIconBadge.amber(
                          icon: Icons.admin_panel_settings_rounded,
                          size: 42,
                          borderRadius: 12,
                          iconSize: 22,
                        ),
                        const SizedBox(width: 13),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Panel Admin & Operator',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Kelola data sekolah & validasi pendaftar',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: AppTheme.adaptiveWaspadaBg(context),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: waspadaColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],

          StaggeredFadeSlide(
            index: 1,
            verticalOffset: 12,
            child: _GroupedSurfaceCard(
              children: <Widget>[
                ListTile(
                  key: const Key('profile_settings_menu_tile'),
                  onTap: () => _openSettings(context),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  leading: const PremiumIconBadge.emerald(
                    icon: Icons.settings_rounded,
                  ),
                  title: const Text(
                    'Pengaturan Aplikasi',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                  ),
                  subtitle: const Text(
                    'Tema, peta, akun',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const Divider(indent: 66, endIndent: 14),
                ListTile(
                  key: const Key('profile_replay_tutorial_tile'),
                  onTap: () => _handleReplayTutorial(context),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  leading: const PremiumIconBadge.teal(
                    icon: Icons.tour_rounded,
                  ),
                  title: const Text(
                    'Ulangi Tutorial Aplikasi',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5),
                  ),
                  subtitle: const Text(
                    'Tur interaktif lintas 4 tab (6 langkah)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // ===================================================================
          // 3. BAGIAN SEKOLAH DISIMPAN (BOOKMARK)
          // ===================================================================
          _ProfileSectionLabel(
            title: 'Sekolah Disimpan',
            trailing: !user.isGuest
                ? Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${bookmarkedSchools.length}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  )
                : null,
          ),
          const SizedBox(height: 8),

          if (user.isGuest)
            StaggeredFadeSlide(
              index: 2,
              verticalOffset: 12,
              child: _GroupedSurfaceCard(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 22,
                    ),
                    child: Column(
                      children: <Widget>[
                        const PremiumIconBadge.slate(
                          icon: Icons.bookmark_border_rounded,
                          size: 46,
                          borderRadius: 14,
                          iconSize: 23,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Belum aktif di Mode Tamu',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Masuk akun untuk menyimpan sekolah favorit Anda.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
          else if (bookmarkedSchools.isEmpty)
            StaggeredFadeSlide(
              index: 2,
              verticalOffset: 12,
              child: _GroupedSurfaceCard(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 24,
                    ),
                    child: Column(
                      children: <Widget>[
                        const PremiumIconBadge.sky(
                          icon: Icons.bookmark_add_rounded,
                          size: 48,
                          borderRadius: 14,
                          iconSize: 24,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Belum Ada Sekolah Disimpan',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Ketuk ikon simpan pada sekolah yang Anda minati di Beranda.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                        if (onBackToHome != null) ...<Widget>[
                          const SizedBox(height: 14),
                          OutlinedButton.icon(
                            onPressed: onBackToHome,
                            icon: const Icon(Icons.explore_outlined, size: 18),
                            label: const Text('Cari Sekolah'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            StaggeredFadeSlide(
              index: 2,
              verticalOffset: 12,
              child: _GroupedSurfaceCard(
                children: List<Widget>.generate(
                  bookmarkedSchools.length * 2 - 1,
                  (int idx) {
                    if (idx.isOdd) {
                      return const Divider(indent: 68, endIndent: 16);
                    }
                    final SchoolModel school = bookmarkedSchools[idx ~/ 2];
                    final double distanceMeters =
                        schoolProvider.getDistanceMeters(school);
                    final String distanceText =
                        HaversineCalculator.formatJarak(distanceMeters);

                    return ListTile(
                      key: Key('profile_bookmark_card_${school.idSchool}'),
                      onTap: () => _openSchoolDetail(context, school),
                      contentPadding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                      leading: PremiumIconBadge(
                        icon: Icons.school_rounded,
                        label: school.jenjang,
                        gradientColors: _jenjangGradient(school.jenjang),
                        size: 40,
                        borderRadius: 11.5,
                      ),
                      title: Text(
                        school.namaSekolah,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Akreditasi ${school.akreditasi} • $distanceText • '
                        'Kuota ${school.totalKuota}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                      trailing: IconButton(
                        key: Key('profile_unbookmark_${school.idSchool}'),
                        tooltip: 'Hapus dari daftar simpan',
                        onPressed: () =>
                            handleToggleSchoolBookmark(context, school),
                        icon: Icon(
                          Icons.bookmark_rounded,
                          color: colorScheme.primary,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

          const SizedBox(height: 26),

          // ===================================================================
          // 4. TOMBOL KELUAR AKUN / MASUK AKUN
          // ===================================================================
          StaggeredFadeSlide(
            index: 3,
            verticalOffset: 12,
            child: user.isGuest
                ? TactileScaleTap(
                    enabled: !authProvider.isLoading,
                    child: OutlinedButton.icon(
                      key: const Key('profile_logout_button'),
                      onPressed: authProvider.isLoading
                          ? null
                          : () => _confirmLogout(context, user),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: colorScheme.primary,
                        side: BorderSide(
                          color: colorScheme.primary.withValues(alpha: 0.65),
                          width: 1.25,
                        ),
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      icon: const Icon(Icons.login_rounded, size: 19),
                      label: const Text('Keluar dari Mode Tamu'),
                    ),
                  )
                : TactileScaleTap(
                    enabled: !authProvider.isLoading,
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                        border: Border.all(
                          color: errorColor.withValues(alpha: 0.30),
                        ),
                        boxShadow: AppTheme.adaptiveCardShadow(context),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          key: const Key('profile_logout_button'),
                          enabled: !authProvider.isLoading,
                          onTap: () => _confirmLogout(context, user),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          leading: const PremiumIconBadge.rose(
                            icon: Icons.logout_rounded,
                            size: 38,
                            borderRadius: 11,
                            iconSize: 19,
                          ),
                          title: Text(
                            'Keluar Akun',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: errorColor,
                            ),
                          ),
                          trailing: Icon(
                            Icons.chevron_right_rounded,
                            color: errorColor.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),

          const SizedBox(height: 18),
          Text(
            kSettingsAppVersionLabel,
            key: const Key('profile_version_footer'),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppTheme.adaptiveTextHint(context),
            ),
          ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  const _ProfileHeaderCard({
    required this.user,
    required this.roleStyle,
    required this.levelInfo,
    required this.bookmarkCount,
    required this.isCloudConnected,
    this.projectId,
    required this.onAvatarTap,
    this.onEditPhotoTap,
  });

  final AppUserModel user;
  final _RoleBadgeStyle roleStyle;
  final UserLevelInfo levelInfo;
  final int bookmarkCount;
  final bool isCloudConnected;
  final String? projectId;
  final VoidCallback onAvatarTap;
  final VoidCallback? onEditPhotoTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);

    return Container(
      key: const Key('profile_header_card'),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const <Color>[Color(0xFF0C2A21), Color(0xFF111827)]
              : const <Color>[
                  Color(0xFFECFDF5),
                  Color(0xFFF8FAFC),
                  Color(0xFFFFFFFF),
                ],
        ),
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        border: Border.all(
          color: isDark
              ? AppTheme.darkPrimaryEmerald.withValues(alpha: 0.28)
              : AppTheme.primaryEmerald.withValues(alpha: 0.16),
        ),
        boxShadow: isDark
            ? const <BoxShadow>[]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x12065F46),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          // Aksen lingkaran dekoratif halus di pojok kanan atas
          Positioned(
            top: -36,
            right: -28,
            child: IgnorePointer(
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (isDark
                          ? AppTheme.darkPrimaryEmerald
                          : AppTheme.primaryEmerald)
                      .withValues(alpha: isDark ? 0.08 : 0.05),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    UserAvatarWidget(
                      key: const Key('profile_user_avatar'),
                      nama: user.nama,
                      photoUrl: user.photoUrl,
                      radius: 32,
                      showEditBadge: !user.isGuest,
                      levelInfo: user.isGuest ? null : levelInfo,
                      heroTag: profileAvatarHeroTag(user.uid),
                      gradientColors: roleStyle.avatarGradient,
                      borderColor: isDark
                          ? AppTheme.darkSurfaceCard
                          : Colors.white,
                      borderWidth: 2.5,
                      onTap: onAvatarTap,
                      onEditBadgeTap: onEditPhotoTap,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            user.nama,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            user.isGuest || user.email.isEmpty
                                ? 'Akses Tanpa Akun'
                                : user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 9),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Container(
                                key: const Key('profile_role_badge'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: roleStyle.background,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: roleStyle.border),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      roleStyle.icon,
                                      size: 13.5,
                                      color: roleStyle.foreground,
                                    ),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        user.roleLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: roleStyle.foreground,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (!user.isGuest)
                                UserLevelBadge(
                                  key: const Key('profile_level_badge'),
                                  levelInfo: levelInfo,
                                  compact: true,
                                ),
                              CloudStatusBadge(
                                isCloudConnected: isCloudConnected,
                                projectId: projectId,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (!user.isGuest) ...<Widget>[
                  const SizedBox(height: 14),
                  Divider(
                    height: 1,
                    color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.touch_app_outlined,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Ketuk foto untuk perbesar • Ikon kamera untuk ganti',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$bookmarkCount disimpan',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UserLevelProgressCard extends StatelessWidget {
  const _UserLevelProgressCard({
    required this.levelInfo,
    required this.onTapGuide,
  });

  final UserLevelInfo levelInfo;
  final VoidCallback onTapGuide;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);
    final Color primary = levelInfo.primaryColor;
    final Color secondary = levelInfo.secondaryColor;
    final Color accentText = isDark
        ? (Color.lerp(secondary, Colors.white, 0.25) ?? secondary)
        : (Color.lerp(primary, const Color(0xFF0F172A), 0.18) ?? primary);

    final String xpText = levelInfo.isMaxLevel
        ? '${levelInfo.xp} XP • Maksimal'
        : '${levelInfo.xp} / ${levelInfo.nextLevelXp} XP';
    final String hintText = levelInfo.isMaxLevel
        ? 'Lencana tertinggi tercapai. Terima kasih telah aktif berbagi!'
        : 'Butuh ${levelInfo.xpToNextLevel} XP lagi menuju '
            'Lv. ${levelInfo.level + 1} • ${levelInfo.nextLevelTitle}';

    return Container(
      key: const Key('profile_level_progress_card'),
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(
          color: (isDark ? secondary : primary).withValues(alpha: 0.28),
        ),
        boxShadow: AppTheme.adaptiveCardShadow(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Lencana & Level Saya',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                type: MaterialType.transparency,
                child: InkWell(
                  key: const Key('profile_how_to_level_up_button'),
                  onTap: onTapGuide,
                  borderRadius: BorderRadius.circular(999),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.info_outline_rounded,
                          size: 13.5,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Cara Naik Level',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: UserLevelBadge(
                    levelInfo: levelInfo,
                    compact: false,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                xpText,
                key: const Key('profile_level_xp_label'),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: accentText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: 'Progres XP level',
            value: '${(levelInfo.progress * 100).round()}%',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: Container(
                height: 7,
                color: AppTheme.adaptiveElevated(context),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: levelInfo.progress.clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: levelInfo.gradientColors,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            hintText,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 11,
              color: colorScheme.onSurfaceVariant,
              height: 1.25,
            ),
          ),
        ],
      ),
    );
  }
}

class _LevelGuideBottomSheet extends StatelessWidget {
  const _LevelGuideBottomSheet({
    required this.user,
    required this.levelInfo,
    required this.breakdown,
  });

  final AppUserModel user;
  final UserLevelInfo levelInfo;
  final UserXpBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);

    final String profileSourceTitle = user.isOrangTua
        ? 'Tambah Profil Anak'
        : 'Lengkapi Data Akademik';
    final String profileSourceSubtitle = user.isOrangTua
        ? 'Tambahkan minimal 1 data anak di menu Profil'
        : 'Isi nilai rapor & NISN pada kartu Data Akademik';

    return SafeArea(
      key: const Key('level_guide_bottom_sheet'),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (BuildContext context, ScrollController scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Cara Naik Level & Lencana',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'XP dihitung otomatis dari aktivitas nyata Anda di Ayo Sekolah.',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.adaptiveSubtleSurface(context),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: colorScheme.outlineVariant),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Status Saat Ini',
                            style: theme.textTheme.labelSmall,
                          ),
                          const SizedBox(height: 6),
                          UserLevelBadge(levelInfo: levelInfo),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        Text(
                          '${levelInfo.xp} XP',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: colorScheme.primary,
                          ),
                        ),
                        Text(
                          levelInfo.isMaxLevel
                              ? 'Level Maksimal'
                              : 'Menuju ${levelInfo.nextLevelXp} XP',
                          style: theme.textTheme.labelSmall,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Sumber XP Aktivitas',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              _GroupedSurfaceCard(
                children: <Widget>[
                  _XpSourceTile(
                    icon: user.isOrangTua
                        ? Icons.family_restroom_rounded
                        : Icons.school_rounded,
                    title: profileSourceTitle,
                    subtitle: profileSourceSubtitle,
                    xpBadge: '+${UserLevelHelper.xpProfileComplete} XP',
                    statusText: breakdown.profileCompleted
                        ? 'Tercapai (+${breakdown.profileXp} XP)'
                        : 'Belum diisi',
                    isDone: breakdown.profileCompleted,
                  ),
                  const Divider(indent: 56, endIndent: 14),
                  _XpSourceTile(
                    icon: Icons.home_rounded,
                    title: 'Simpan Titik Lokasi Rumah',
                    subtitle: 'Atur lokasi rumah lewat peta atau GPS',
                    xpBadge: '+${UserLevelHelper.xpHomeLocation} XP',
                    statusText: breakdown.homeLocationSaved
                        ? 'Tercapai (+${breakdown.homeLocationXp} XP)'
                        : 'Belum diatur',
                    isDone: breakdown.homeLocationSaved,
                  ),
                  const Divider(indent: 56, endIndent: 14),
                  _XpSourceTile(
                    icon: Icons.rate_review_rounded,
                    title: 'Tulis Ulasan Sekolah',
                    subtitle: 'Bagikan pengalaman asli per sekolah',
                    xpBadge: '+${UserLevelHelper.xpPerReview} XP / ulasan',
                    statusText:
                        '${breakdown.reviewCount} ulasan (+${breakdown.reviewXp} XP)',
                    isDone: breakdown.reviewCount > 0,
                  ),
                  const Divider(indent: 56, endIndent: 14),
                  _XpSourceTile(
                    icon: Icons.assignment_turned_in_rounded,
                    title: 'Simulasi Daftar PPDB',
                    subtitle:
                        'Maksimal ${UserLevelHelper.maxDraftCountForXp} draf (+${UserLevelHelper.xpPerDraft * UserLevelHelper.maxDraftCountForXp} XP)',
                    xpBadge: '+${UserLevelHelper.xpPerDraft} XP / draf',
                    statusText:
                        '${breakdown.countedDrafts}/${UserLevelHelper.maxDraftCountForXp} draf (+${breakdown.draftXp} XP)',
                    isDone: breakdown.countedDrafts >=
                        UserLevelHelper.maxDraftCountForXp,
                  ),
                  const Divider(indent: 56, endIndent: 14),
                  _XpSourceTile(
                    icon: Icons.bookmark_rounded,
                    title: 'Simpan Sekolah Favorit',
                    subtitle:
                        'Maksimal ${UserLevelHelper.maxBookmarkCountForXp} sekolah (+${UserLevelHelper.xpPerBookmark * UserLevelHelper.maxBookmarkCountForXp} XP)',
                    xpBadge: '+${UserLevelHelper.xpPerBookmark} XP / sekolah',
                    statusText:
                        '${breakdown.countedBookmarks}/${UserLevelHelper.maxBookmarkCountForXp} disimpan (+${breakdown.bookmarkXp} XP)',
                    isDone: breakdown.countedBookmarks >=
                        UserLevelHelper.maxBookmarkCountForXp,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                '4 Tingkatan Lencana',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              ...UserLevelHelper.tiers.map((UserLevelTierSpec spec) {
                final bool isCurrent = spec.level == levelInfo.level;
                final bool isUnlocked = levelInfo.level >= spec.level;
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? (isDark
                            ? spec.primaryColor.withValues(alpha: 0.16)
                            : spec.primaryColor.withValues(alpha: 0.07))
                        : theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isCurrent
                          ? spec.primaryColor.withValues(alpha: 0.55)
                          : colorScheme.outlineVariant,
                      width: isCurrent ? 1.3 : 1.0,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: <Color>[
                              spec.primaryColor,
                              spec.secondaryColor,
                            ],
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Icon(spec.icon, size: 18, color: Colors.white),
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
                                    'Lv. ${spec.level} • ${spec.title}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                                if (isCurrent) ...<Widget>[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Aktif',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              spec.description,
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          Text(
                            spec.xpRangeLabel,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isUnlocked
                                  ? (isDark
                                      ? spec.secondaryColor
                                      : spec.primaryColor)
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          if (isUnlocked)
                            Icon(
                              Icons.check_circle_rounded,
                              size: 15,
                              color: isDark
                                  ? spec.secondaryColor
                                  : spec.primaryColor,
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
              const SizedBox(height: 6),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Mengerti'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _XpSourceTile extends StatelessWidget {
  const _XpSourceTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.xpBadge,
    required this.statusText,
    required this.isDone,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final String xpBadge;
  final String statusText;
  final bool isDone;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Color amanColor = AppTheme.adaptiveAman(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isDone
                  ? AppTheme.adaptiveAmanBg(context)
                  : AppTheme.adaptiveElevated(context),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Icon(
              isDone ? Icons.check_rounded : icon,
              size: 18,
              color: isDone ? amanColor : colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      xpBadge,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                ),
                const SizedBox(height: 2),
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isDone ? amanColor : colorScheme.onSurfaceVariant,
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

class _ProfileSectionLabel extends StatelessWidget {
  const _ProfileSectionLabel({
    required this.title,
    this.trailing,
  });

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class _GroupedSurfaceCard extends StatelessWidget {
  const _GroupedSurfaceCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: AppTheme.adaptiveCardShadow(context),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class _RoleBadgeStyle {
  const _RoleBadgeStyle({
    required this.background,
    required this.foreground,
    required this.border,
    required this.avatarGradient,
    required this.icon,
  });

  final Color background;
  final Color foreground;
  final Color border;
  final List<Color> avatarGradient;
  final IconData icon;
}

class _StudentAcademicProfileCard extends StatelessWidget {
  const _StudentAcademicProfileCard({
    required this.user,
    required this.onEdit,
  });

  final AppUserModel user;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isComplete = user.hasStudentAcademicProfile;

    return _GroupedSurfaceCard(
      children: <Widget>[
        Padding(
          key: const Key('profile_student_academic_card'),
          padding: const EdgeInsets.all(14),
          child: Column(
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
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isComplete
                              ? 'Terhubung otomatis ke Bandingkan & Simulasi'
                              : 'Profil nilai & jalur pribadi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    key: const Key('profile_student_academic_edit_button'),
                    onPressed: onEdit,
                    style: FilledButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    child: Text(isComplete ? 'Ubah' : 'Lengkapi'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!isComplete)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.adaptiveInfoBg(context),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text(
                    'Lengkapi data agar cek peluang & simulasi terisi otomatis',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.adaptiveInfo(context),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                )
              else ...<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _MiniProfileMetric(
                        label: 'Jenjang',
                        value: user.jenjangTujuan,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MiniProfileMetric(
                        label: 'Nilai Rapor',
                        value: user.nilaiRapor != null
                            ? user.nilaiRapor!.toStringAsFixed(1)
                            : '-',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _MiniProfileMetric(
                        label: 'NISN',
                        value: user.nisn.isNotEmpty ? user.nisn : 'Belum diisi',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    _StatusMiniBadge(
                      label: user.isAfirmasi
                          ? 'Afirmasi (KIP/PKH) • Aktif'
                          : 'Afirmasi: Tidak',
                      isActive: user.isAfirmasi,
                      activeColor: colorScheme.secondary,
                      activeBg: AppTheme.adaptiveSecondaryContainer(context),
                    ),
                    _StatusMiniBadge(
                      label: user.isMutasi
                          ? 'Mutasi (Pindah Tugas) • Aktif'
                          : 'Mutasi: Tidak',
                      isActive: user.isMutasi,
                      activeColor: colorScheme.primary,
                      activeBg: colorScheme.primaryContainer,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ParentChildrenCard extends StatelessWidget {
  const _ParentChildrenCard({
    required this.children,
    required this.activeChildId,
    required this.onSelectChild,
    required this.onAddChild,
    required this.onEditChild,
    required this.onDeleteChild,
  });

  final List<ChildProfileModel> children;
  final String? activeChildId;
  final ValueChanged<String> onSelectChild;
  final VoidCallback onAddChild;
  final ValueChanged<ChildProfileModel> onEditChild;
  final ValueChanged<ChildProfileModel> onDeleteChild;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    if (children.isEmpty) {
      return _GroupedSurfaceCard(
        children: <Widget>[
          Padding(
            key: const Key('profile_children_card'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: <Widget>[
                const PremiumIconBadge.emerald(
                  icon: Icons.family_restroom_rounded,
                  size: 42,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Belum ada profil anak',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tambahkan data anak agar cek peluang & simulasi otomatis terisi.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return Container(
      key: const Key('profile_children_card'),
      child: _GroupedSurfaceCard(
        children: List<Widget>.generate(children.length * 2 - 1, (int idx) {
          if (idx.isOdd) {
            return const Divider(indent: 66, endIndent: 14, height: 1);
          }
          final ChildProfileModel child = children[idx ~/ 2];
          final bool isActive = child.id == activeChildId;

          return InkWell(
            key: Key('profile_child_item_${child.id}'),
            onTap: () => onSelectChild(child.id),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  PremiumIconBadge(
                    icon: Icons.school_rounded,
                    label: child.jenjangTujuan,
                    gradientColors: jenjangBadgeGradient(child.jenjangTujuan),
                    size: 40,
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
                                child.nama,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (isActive) ...<Widget>[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1.5,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Aktif',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onPrimaryContainer,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${child.jenjangTujuan} • Rapor '
                          '${child.nilaiRapor.toStringAsFixed(1)}'
                          '${child.nisn.isNotEmpty ? ' • ${child.nisn}' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                        if (child.isAfirmasi || child.isMutasi) ...<Widget>[
                          const SizedBox(height: 5),
                          Wrap(
                            spacing: 5,
                            runSpacing: 4,
                            children: <Widget>[
                              if (child.isAfirmasi)
                                _StatusMiniBadge(
                                  label: 'Afirmasi',
                                  isActive: true,
                                  activeColor: colorScheme.secondary,
                                  activeBg:
                                      AppTheme.adaptiveSecondaryContainer(context),
                                ),
                              if (child.isMutasi)
                                _StatusMiniBadge(
                                  label: 'Mutasi',
                                  isActive: true,
                                  activeColor: colorScheme.primary,
                                  activeBg: colorScheme.primaryContainer,
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    key: Key('profile_edit_child_${child.id}'),
                    tooltip: 'Edit ${child.nama}',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onEditChild(child),
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 19,
                      color: colorScheme.primary,
                    ),
                  ),
                  IconButton(
                    key: Key('profile_delete_child_${child.id}'),
                    tooltip: 'Hapus ${child.nama}',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onDeleteChild(child),
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 19,
                      color: AppTheme.adaptiveError(context),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _HomeLocationProfileCard extends StatelessWidget {
  const _HomeLocationProfileCard({
    required this.user,
    required this.title,
    required this.isLoading,
    required this.onPickMap,
    required this.onUseGps,
    required this.onEditLabel,
  });

  final AppUserModel user;
  final String title;
  final bool isLoading;
  final VoidCallback onPickMap;
  final VoidCallback onUseGps;
  final VoidCallback onEditLabel;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool hasHome = user.hasHomeLocation;
    final String resolvedLabel = hasHome
        ? (user.homeLabel.trim().isNotEmpty
            ? user.homeLabel.trim()
            : LampungRegions.shortLabel(
                LampungRegions.findNearestKabupaten(
                  user.homeLat!,
                  user.homeLng!,
                ),
              ))
        : '';

    return _GroupedSurfaceCard(
      children: <Widget>[
        Padding(
          key: const Key('profile_home_location_card'),
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const PremiumIconBadge.teal(
                    icon: Icons.home_rounded,
                    size: 40,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          hasHome
                              ? '$resolvedLabel (${user.homeLat!.toStringAsFixed(4)}, ${user.homeLng!.toStringAsFixed(4)})'
                              : 'Belum diatur • Jarak di Beranda bisa dihitung dari rumah',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: hasHome
                                ? colorScheme.primary
                                : colorScheme.onSurfaceVariant,
                            fontWeight:
                                hasHome ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasHome)
                    IconButton(
                      key: const Key('profile_edit_home_label_button'),
                      tooltip: 'Ubah label rumah',
                      visualDensity: VisualDensity.compact,
                      onPressed: isLoading ? null : onEditLabel,
                      icon: Icon(
                        Icons.edit_location_alt_outlined,
                        size: 19,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('profile_pick_home_map_button'),
                      onPressed: isLoading ? null : onPickMap,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.pin_drop_outlined, size: 17),
                      label: const Text(
                        'Pilih di Peta',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonalIcon(
                      key: const Key('profile_pick_home_gps_button'),
                      onPressed: isLoading ? null : onUseGps,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      icon: const Icon(Icons.my_location_rounded, size: 17),
                      label: const Text(
                        'Pakai GPS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AdminOperationalSummaryCard extends StatelessWidget {
  const _AdminOperationalSummaryCard({
    required this.totalSchools,
    required this.verifiedPhotos,
    required this.totalDrafts,
  });

  final int totalSchools;
  final int verifiedPhotos;
  final int totalDrafts;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;

    return _GroupedSurfaceCard(
      children: <Widget>[
        Padding(
          key: const Key('profile_admin_summary_card'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: <Widget>[
              Expanded(
                child: _AdminStatTile(
                  icon: Icons.school_rounded,
                  value: '$totalSchools',
                  label: 'Total Sekolah',
                  accent: colorScheme.primary,
                ),
              ),
              Container(
                width: 1,
                height: 36,
                color: colorScheme.outlineVariant,
              ),
              Expanded(
                child: _AdminStatTile(
                  icon: Icons.verified_rounded,
                  value: '$verifiedPhotos',
                  label: 'Foto Terverifikasi',
                  accent: AppTheme.adaptiveAman(context),
                ),
              ),
              Container(
                width: 1,
                height: 36,
                color: colorScheme.outlineVariant,
              ),
              Expanded(
                child: _AdminStatTile(
                  icon: Icons.assignment_turned_in_rounded,
                  value: '$totalDrafts',
                  label: 'Draf PPDB Masuk',
                  accent: AppTheme.adaptiveWaspada(context),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AdminStatTile extends StatelessWidget {
  const _AdminStatTile({
    required this.icon,
    required this.value,
    required this.label,
    required this.accent,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 14, color: accent),
            const SizedBox(width: 4),
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: accent,
                height: 1.1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              height: 1.15,
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _MiniProfileMetric extends StatelessWidget {
  const _MiniProfileMetric({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: AppTheme.adaptiveSubtleSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 10,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusMiniBadge extends StatelessWidget {
  const _StatusMiniBadge({
    required this.label,
    required this.isActive,
    required this.activeColor,
    required this.activeBg,
  });

  final String label;
  final bool isActive;
  final Color activeColor;
  final Color activeBg;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isActive ? activeBg : AppTheme.adaptiveElevated(context),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isActive
              ? activeColor.withValues(alpha: 0.35)
              : colorScheme.outlineVariant,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
          color: isActive ? activeColor : colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
