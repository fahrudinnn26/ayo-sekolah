import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/cloud_status_badge.dart';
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
  });

  /// Callback opsional untuk berpindah ke Tab 1 (Beranda).
  final VoidCallback? onBackToHome;

  /// Callback saat pengguna menekan "Simulasi Daftar di Sekolah Ini" pada
  /// halaman detail sekolah yang dibuka dari daftar bookmark.
  final ValueChanged<SchoolModel>? onStartSandboxSimulation;

  _RoleBadgeStyle _roleStyle(String role) {
    switch (role) {
      case AppUserModel.roleOrangTua:
        return const _RoleBadgeStyle(
          background: AppTheme.primaryContainer,
          foreground: AppTheme.primaryDark,
          avatarBackground: AppTheme.primaryBlue,
          icon: Icons.family_restroom_rounded,
        );
      case AppUserModel.roleSiswa:
        return const _RoleBadgeStyle(
          background: AppTheme.secondaryContainer,
          foreground: AppTheme.secondaryDark,
          avatarBackground: AppTheme.secondaryGreen,
          icon: Icons.school_rounded,
        );
      case AppUserModel.roleAdmin:
        return const _RoleBadgeStyle(
          background: AppTheme.statusWaspadaBackground,
          foreground: AppTheme.statusWaspada,
          avatarBackground: AppTheme.statusWaspada,
          icon: Icons.admin_panel_settings_rounded,
        );
      case AppUserModel.roleTamu:
      default:
        return const _RoleBadgeStyle(
          background: Color(0xFFE2E8F0),
          foreground: AppTheme.textSecondary,
          avatarBackground: Color(0xFF64748B),
          icon: Icons.person_outline_rounded,
        );
    }
  }

  void _openSchoolDetail(BuildContext context, SchoolModel school) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext routeContext) => SchoolDetailScreen(
          school: school,
          onStartSandboxSimulation: onStartSandboxSimulation,
        ),
      ),
    );
  }

  Future<void> _showAdminPanelInfoDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          key: const Key('admin_panel_info_dialog'),
          icon: const Icon(
            Icons.admin_panel_settings_rounded,
            color: AppTheme.statusWaspada,
            size: 32,
          ),
          title: const Text('Panel Admin / Operator'),
          content: const Text(
            'Modul kelola data sekolah, unggah dokumentasi foto sekolah, dan '
            'validasi draf PPDB secara penuh akan diaktifkan pada Sprint Minggu 6.\n\n'
            'Saat ini Anda sudah dapat memantau seluruh draf simulasi pendaftar '
            'pada tab PPDB Sandbox.',
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Mengerti'),
            ),
          ],
        );
      },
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
    final AuthProvider authProvider = context.watch<AuthProvider>();
    final SchoolProvider schoolProvider = context.watch<SchoolProvider>();
    final AppUserModel? user = authProvider.currentUser;

    if (user == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppTheme.primaryBlue),
        ),
      );
    }

    final _RoleBadgeStyle roleStyle = _roleStyle(user.role);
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
              'Akun Pengguna & Sekolah Impian',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: <Widget>[
          // 1. Kartu Identitas Pengguna
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: roleStyle.avatarBackground,
                    child: Text(
                      user.initials,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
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
                            color: AppTheme.textSecondary,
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
                              Text(
                                user.roleLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: roleStyle.foreground,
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
                color: AppTheme.primaryContainer.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.primaryBlue.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.verified_user_outlined,
                        color: AppTheme.primaryDark,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Buka Fitur Lengkap dengan Akun',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primaryDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Masuk atau daftar akun Orang Tua / Calon Siswa untuk '
                    'menyimpan daftar Sekolah Impian dan draf simulasi PPDB '
                    'Sandbox tersinkronisasi di Cloud.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppTheme.textPrimary,
                      height: 1.45,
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
                            color: AppTheme.statusWaspadaBackground,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.admin_panel_settings_rounded,
                            color: AppTheme.statusWaspada,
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
                                  color: AppTheme.textPrimary,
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
                        onPressed: () => _showAdminPanelInfoDialog(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.statusWaspada,
                          side: const BorderSide(
                            color: AppTheme.statusWaspada,
                            width: 1.25,
                          ),
                          minimumSize: const Size.fromHeight(48),
                        ),
                        icon: const Icon(Icons.dashboard_customize_outlined),
                        label: const Text('Kelola Sekolah & Validasi Draf'),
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
              const Icon(
                Icons.bookmark_rounded,
                size: 20,
                color: AppTheme.primaryBlue,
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
                    color: AppTheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${bookmarkedSchools.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.primaryDark,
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
                      'Masuk atau daftar akun agar sekolah favorit Anda '
                      'tersimpan di sini.',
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
                      'Tekan ikon bookmark pada kartu sekolah di Beranda atau '
                      'halaman Detail Sekolah untuk menyimpannya di sini.',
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
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    onTap: () => _openSchoolDetail(context, school),
                    contentPadding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
                    leading: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        school.jenjang,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.primaryDark,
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
                      icon: const Icon(
                        Icons.bookmark_rounded,
                        color: AppTheme.primaryBlue,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),

          const SizedBox(height: 22),

          // 5. Bagian Info Aplikasi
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
                  leading: const Icon(
                    Icons.info_outline_rounded,
                    color: AppTheme.primaryBlue,
                  ),
                  title: const Text(
                    'Ayo Sekolah',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Versi 2.0-dev • Skala Provinsi Lampung',
                  ),
                  trailing: CloudStatusBadge(
                    isCloudConnected: schoolProvider.isCloudConnected,
                    projectId: schoolProvider.firebaseProjectId,
                  ),
                ),
                const Divider(indent: 16, endIndent: 16),
                const ListTile(
                  leading: Icon(
                    Icons.map_outlined,
                    color: AppTheme.secondaryGreen,
                  ),
                  title: Text(
                    'Direktori & Simulasi PPDB',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Radar zonasi Haversine, komparasi sekolah, Smart Pathway Advisor, & PPDB Sandbox.',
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
              foregroundColor: AppTheme.statusBerisiko,
              side: const BorderSide(
                color: AppTheme.statusBerisiko,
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
