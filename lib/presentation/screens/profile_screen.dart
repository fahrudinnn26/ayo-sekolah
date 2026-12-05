import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/admin_dashboard_screen.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/screens/settings_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_page_route.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/cloud_status_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/premium_icon_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/profile_photo_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/user_avatar_widget.dart';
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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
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
              bookmarkCount: bookmarkedSchools.length,
              isCloudConnected: schoolProvider.isCloudConnected,
              projectId: schoolProvider.firebaseProjectId,
              onAvatarTap: () => showChangeProfilePhotoSheet(context),
            ),
          ),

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

          const SizedBox(height: 22),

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
                    'Tur singkat 4 fitur utama',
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
            'Ayo Sekolah $kSettingsAppVersionLabel',
            key: const Key('profile_version_footer'),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppTheme.adaptiveTextHint(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  const _ProfileHeaderCard({
    required this.user,
    required this.roleStyle,
    required this.bookmarkCount,
    required this.isCloudConnected,
    this.projectId,
    required this.onAvatarTap,
  });

  final AppUserModel user;
  final _RoleBadgeStyle roleStyle;
  final int bookmarkCount;
  final bool isCloudConnected;
  final String? projectId;
  final VoidCallback onAvatarTap;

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
                      radius: 34,
                      showEditBadge: !user.isGuest,
                      gradientColors: roleStyle.avatarGradient,
                      borderColor: isDark
                          ? AppTheme.darkSurfaceCard
                          : Colors.white,
                      borderWidth: 2.5,
                      onTap: onAvatarTap,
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
                          'Ketuk foto untuk mengganti foto profil',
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
