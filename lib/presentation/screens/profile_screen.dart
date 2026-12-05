import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/admin_dashboard_screen.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/screens/settings_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_logo_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/app_page_route.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/cloud_status_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/profile_photo_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/user_avatar_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Tab ke-4 — Layar **Profil & Bookmark Sekolah Impian**.
///
/// Menampilkan kartu identitas pengguna (avatar inisial, nama, email/status
/// tamu, lencana peran berwarna), kartu ajakan login untuk Tamu, kartu khusus
/// Panel Admin/Operator, daftar **Sekolah Impian (Bookmark)**, informasi versi
/// aplikasi, serta tombol **Keluar Akun** dengan dialog konfirmasi.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    this.onBackToHome,
    this.onStartSandboxSimulation,
    this.enableNetworkTiles = true,
  });

  /// Callback opsional untuk berpindah ke Tab 1 (Beranda).
  final VoidCallback? onBackToHome;

  /// Callback saat pengguna menekan "Simulasi Daftar di Sekolah Ini" pada
  /// halaman detail sekolah yang dibuka dari daftar bookmark.
  final ValueChanged<SchoolModel>? onStartSandboxSimulation;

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
          avatarBackground: AppTheme.adaptivePrimary(context),
          icon: Icons.family_restroom_rounded,
        );
      case AppUserModel.roleSiswa:
        return _RoleBadgeStyle(
          background: AppTheme.adaptiveSecondaryContainer(context),
          foreground: isDark
              ? AppTheme.darkOnSecondaryContainer
              : AppTheme.secondaryDark,
          avatarBackground: AppTheme.adaptiveSecondary(context),
          icon: Icons.school_rounded,
        );
      case AppUserModel.roleAdmin:
        return _RoleBadgeStyle(
          background: AppTheme.adaptiveWaspadaBg(context),
          foreground: AppTheme.adaptiveWaspada(context),
          avatarBackground: isDark
              ? const Color(0xFFD97706)
              : AppTheme.statusWaspada,
          icon: Icons.admin_panel_settings_rounded,
        );
      case AppUserModel.roleTamu:
      default:
        return _RoleBadgeStyle(
          background: AppTheme.adaptiveElevated(context),
          foreground: AppTheme.adaptiveTextSecondary(context),
          avatarBackground: const Color(0xFF64748B),
          icon: Icons.person_outline_rounded,
        );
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
      MaterialPageRoute<void>(
        builder: (BuildContext routeContext) => AdminDashboardScreen(
          enableNetworkTiles: enableNetworkTiles,
        ),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (BuildContext routeContext) => const SettingsScreen(),
      ),
    );
  }

  Future<void> _confirmLogout(BuildContext context, AppUserModel user) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          key: const Key('profile_logout_dialog'),
          icon: const Icon(
            Icons.logout_rounded,
            color: AppTheme.statusBerisiko,
            size: 30,
          ),
          title: Text(user.isGuest ? 'Akhiri Sesi Tamu?' : 'Keluar Akun?'),
          content: Text(
            user.isGuest
                ? 'Anda akan kembali ke halaman Masuk & Daftar Akun.'
                : 'Anda akan keluar dari akun "${user.nama}" (${user.email}). '
                    'Data bookmark dan draf PPDB Anda tetap tersimpan aman.',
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
          backgroundColor: AppTheme.statusBerisiko,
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

    return Scaffold(
      key: const Key('profile_screen'),
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Profil & Bookmark'),
            Text(
              'Akun & Sekolah Impian',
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
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: <Widget>[
          // 1. Kartu Identitas Pengguna
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  UserAvatarWidget(
                    key: const Key('profile_user_avatar'),
                    nama: user.nama,
                    photoUrl: user.photoUrl,
                    radius: 30,
                    showEditBadge: !user.isGuest,
                    onTap: () => showChangeProfilePhotoSheet(context),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          user.nama,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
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
                        const SizedBox(height: 8),
                        Container(
                          key: const Key('profile_role_badge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: roleStyle.background,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                roleStyle.icon,
                                size: 14,
                                color: roleStyle.foreground,
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  user.roleLabel,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: roleStyle.foreground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 2. Kartu Ajakan Masuk / Daftar (khusus Tamu)
          if (user.isGuest) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              key: const Key('profile_guest_cta_card'),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.35),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.verified_user_outlined,
                        color: colorScheme.onPrimaryContainer,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Buka Fitur Lengkap dengan Akun',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Simpan sekolah favorit dan draf simulasi daftar Anda.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    key: const Key('profile_guest_login_button'),
                    onPressed: authProvider.isLoading
                        ? null
                        : () => _handleGuestSwitchToAuth(context),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                    icon: const Icon(Icons.login_rounded, size: 18),
                    label: const Text('Masuk / Daftar Akun'),
                  ),
                ],
              ),
            ),
          ],

          // 3. Kartu Khusus Panel Admin / Operator Sekolah
          if (user.isAdmin) ...<Widget>[
            const SizedBox(height: 14),
            Card(
              key: const Key('profile_admin_panel_card'),
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: AppTheme.statusWaspada.withValues(alpha: 0.45),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: AppTheme.adaptiveWaspadaBg(context),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.admin_panel_settings_rounded,
                            color: AppTheme.adaptiveWaspada(context),
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Panel Admin / Operator Sekolah',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onSurface,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Kelola profil sekolah & validasi draf pendaftar',
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        key: const Key('profile_admin_panel_button'),
                        onPressed: () => _openAdminDashboard(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.adaptiveWaspada(context),
                          side: BorderSide(
                            color: AppTheme.adaptiveWaspada(context),
                            width: 1.25,
                          ),
                          minimumSize: const Size.fromHeight(48),
                        ),
                        icon: const Icon(
                          Icons.dashboard_customize_outlined,
                          size: 19,
                        ),
                        label: const Text(
                          'Kelola Sekolah & Validasi Draf',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 22),

          // 4. Bagian Sekolah Impian (Bookmark)
          Row(
            children: <Widget>[
              Icon(
                Icons.bookmark_rounded,
                size: 20,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Sekolah Impian (Bookmark)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!user.isGuest)
                Container(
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
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onPrimaryContainer,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (user.isGuest)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: <Widget>[
                    const Icon(
                      Icons.bookmark_border_rounded,
                      size: 36,
                      color: AppTheme.textSecondary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Bookmark belum aktif di Mode Tamu',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Masuk untuk menyimpan sekolah favorit.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            )
          else if (bookmarkedSchools.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: <Widget>[
                    const Icon(
                      Icons.bookmark_add_outlined,
                      size: 38,
                      color: AppTheme.primaryBlue,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Belum Ada Sekolah Impian',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Ketuk ikon bookmark di Beranda atau Detail Sekolah.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall,
                    ),
                    if (onBackToHome != null) ...<Widget>[
                      const SizedBox(height: 14),
                      OutlinedButton.icon(
                        onPressed: onBackToHome,
                        icon: const Icon(Icons.explore_outlined, size: 18),
                        label: const Text('Jelajahi Sekolah'),
                      ),
                    ],
                  ],
                ),
              ),
            )
          else
            Column(
              children: bookmarkedSchools.map((SchoolModel school) {
                final double distanceMeters =
                    schoolProvider.getDistanceMeters(school);
                final String distanceText =
                    HaversineCalculator.formatJarak(distanceMeters);

                return Card(
                  key: Key('profile_bookmark_card_${school.idSchool}'),
                  margin: const EdgeInsets.only(bottom: 8),
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    onTap: () => _openSchoolDetail(context, school),
                    contentPadding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        school.jenjang,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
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
                      tooltip: 'Hapus dari bookmark',
                      onPressed: () =>
                          handleToggleSchoolBookmark(context, school),
                      icon: Icon(
                        Icons.bookmark_rounded,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

          const SizedBox(height: 22),

          // 5. Menu Pengaturan Aplikasi
          Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              key: const Key('profile_settings_menu_tile'),
              onTap: () => _openSettings(context),
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(11),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.settings_rounded,
                  size: 20,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
              title: const Text(
                'Pengaturan Aplikasi',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'Tema terang/gelap, peta default, akun, cache & FAQ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
            ),
          ),

          const SizedBox(height: 22),

          // 6. Bagian Info Aplikasi
          Text(
            'Info Aplikasi',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                ListTile(
                  leading: const AppLogoWidget(
                    size: 40,
                    showShadow: false,
                  ),
                  title: const Text(
                    'Ayo Sekolah',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Versi 2.1.0 (Rilis Final UAS • Provinsi Lampung)',
                  ),
                  trailing: CloudStatusBadge(
                    isCloudConnected: schoolProvider.isCloudConnected,
                    projectId: schoolProvider.firebaseProjectId,
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                ListTile(
                  leading: Icon(
                    Icons.map_outlined,
                    color: colorScheme.secondary,
                  ),
                  title: const Text(
                    'Direktori & Simulasi PPDB',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Sekolah terdekat, bandingkan, cek peluang & simulasi.',
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // 6. Tombol Keluar Akun dengan dialog konfirmasi
          OutlinedButton.icon(
            key: const Key('profile_logout_button'),
            onPressed: authProvider.isLoading
                ? null
                : () => _confirmLogout(context, user),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppTheme.adaptiveError(context),
              side: BorderSide(
                color: AppTheme.adaptiveError(context),
                width: 1.25,
              ),
              minimumSize: const Size.fromHeight(50),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: Text(user.isGuest ? 'Keluar dari Mode Tamu' : 'Keluar Akun'),
          ),
        ],
      ),
    );
  }
}

class _RoleBadgeStyle {
  const _RoleBadgeStyle({
    required this.background,
    required this.foreground,
    required this.avatarBackground,
    required this.icon,
  });

  final Color background;
  final Color foreground;
  final Color avatarBackground;
  final IconData icon;
}
