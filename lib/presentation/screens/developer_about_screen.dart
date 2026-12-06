import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/presentation/widgets/app_logo_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/premium_icon_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// URL profil GitHub pengembang **Ayo Sekolah**.
const String kDeveloperGithubUrl = 'https://github.com/fahrudinnn26';

/// Label ringkas tautan profil GitHub pengembang.
const String kDeveloperGithubLabel = 'github.com/fahrudinnn26';

/// Halaman **Tentang Pengembang** (`DeveloperAboutScreen`) yang menampilkan:
/// 1. **Hero Card Identitas Aplikasi** (`AppLogoWidget`, nama, versi `v2.3.1`,
///    dan misi singkat aplikasi).
/// 2. **Kartu Profil Pengembang** (**Muhammad Fahrudin**, NPM `2413025036`,
///    Program Studi Pendidikan Teknologi Informasi Angkatan 2024, FKIP
///    Universitas Lampung, Kotabumi — Lampung Utara, serta tautan GitHub).
/// 3. **Kartu Teknologi & Sumber Data** (`Flutter`, `Firebase`, `Cloudinary`,
///    `OpenStreetMap`).
class DeveloperAboutScreen extends StatefulWidget {
  const DeveloperAboutScreen({
    super.key,
    this.onLaunchUrl,
  });

  /// Callback opsional pengganti `launchUrl` untuk kebutuhan pengujian.
  final Future<bool> Function(Uri uri)? onLaunchUrl;

  @override
  State<DeveloperAboutScreen> createState() => _DeveloperAboutScreenState();
}

class _DeveloperAboutScreenState extends State<DeveloperAboutScreen> {
  bool _isLaunchingGithub = false;

  Future<void> _openGithubProfile() async {
    if (_isLaunchingGithub) return;
    HapticFeedback.selectionClick();
    setState(() => _isLaunchingGithub = true);

    final Uri uri = Uri.parse(kDeveloperGithubUrl);
    bool launched = false;
    try {
      if (widget.onLaunchUrl != null) {
        launched = await widget.onLaunchUrl!(uri);
      } else {
        try {
          launched = await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          );
        } catch (_) {
          launched = false;
        }
        if (!launched) {
          launched = await launchUrl(
            uri,
            mode: LaunchMode.platformDefault,
          );
        }
      }
    } catch (_) {
      launched = false;
    }

    if (!mounted) return;
    setState(() => _isLaunchingGithub = false);

    if (!launched) {
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: const Text(
            'Tidak dapat membuka browser untuk tautan GitHub.',
          ),
          backgroundColor: AppTheme.adaptiveError(context),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);

    return Scaffold(
      key: const Key('developer_about_screen'),
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Tentang Pengembang'),
            Text(
              'Identitas aplikasi & pembuat',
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
        physics: kFluidScrollPhysics,
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
        children: <Widget>[
          // ===================================================================
          // 1. HERO CARD IDENTITAS APLIKASI
          // ===================================================================
          StaggeredFadeSlide(
            index: 0,
            verticalOffset: 12,
            child: _AppIdentityHeroCard(isDark: isDark),
          ),
          const SizedBox(height: 22),

          // ===================================================================
          // 2. KARTU PROFIL PENGEMBANG
          // ===================================================================
          StaggeredFadeSlide(
            index: 1,
            verticalOffset: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Profil Pengembang',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  key: const Key('developer_about_profile_card'),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(AppTheme.radiusXl),
              border: Border.all(color: colorScheme.outlineVariant),
              boxShadow: AppTheme.adaptiveCardShadow(context),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Header Avatar Inisial dengan aksen Deep Emerald & Amber
                Container(
                  padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? const <Color>[
                              Color(0xFF0C2A21),
                              Color(0xFF172032),
                            ]
                          : const <Color>[
                              Color(0xFFECFDF5),
                              Color(0xFFFFFBEB),
                            ],
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      const _DeveloperAvatar(),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Muhammad Fahrudin',
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'M. Fahrudin',
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppTheme.darkStatusWaspadaBackground
                                    : const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: (isDark
                                          ? AppTheme.darkHighlightAmber
                                          : AppTheme.highlightAmber)
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.phone_android_rounded,
                                    size: 13,
                                    color: AppTheme.adaptiveWaspada(context),
                                  ),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: Text(
                                      'Pengembang Aplikasi (Mobile Developer)',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color:
                                            AppTheme.adaptiveWaspada(context),
                                        height: 1.2,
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
                const Divider(height: 1),

                // Detail Biodata Akademik & Asal
                const _DeveloperInfoRow(
                  badge: PremiumIconBadge.emerald(
                    icon: Icons.badge_rounded,
                    size: 36,
                    borderRadius: 10.5,
                    iconSize: 18,
                  ),
                  label: 'NPM',
                  value: '2413025036',
                ),
                const Divider(indent: 64, endIndent: 16),
                const _DeveloperInfoRow(
                  badge: PremiumIconBadge.indigo(
                    icon: Icons.menu_book_rounded,
                    size: 36,
                    borderRadius: 10.5,
                    iconSize: 18,
                  ),
                  label: 'Program Studi',
                  value: 'Pendidikan Teknologi Informasi (Angkatan 2024)',
                ),
                const Divider(indent: 64, endIndent: 16),
                const _DeveloperInfoRow(
                  badge: PremiumIconBadge.sky(
                    icon: Icons.account_balance_rounded,
                    size: 36,
                    borderRadius: 10.5,
                    iconSize: 18,
                  ),
                  label: 'Institusi',
                  value:
                      'Fakultas Keguruan dan Ilmu Pendidikan (FKIP), Universitas Lampung',
                ),
                const Divider(indent: 64, endIndent: 16),
                const _DeveloperInfoRow(
                  badge: PremiumIconBadge.amber(
                    icon: Icons.location_on_rounded,
                    size: 36,
                    borderRadius: 10.5,
                    iconSize: 18,
                  ),
                  label: 'Asal / Tempat Lahir',
                  value: 'Kotabumi, Lampung Utara, Provinsi Lampung',
                ),
                const Divider(height: 1),

                // Tautan Profil GitHub Interaktif
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: TactileScaleTap(
                    enabled: !_isLaunchingGithub,
                    child: Material(
                      color: AppTheme.adaptiveSubtleSurface(context),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(color: colorScheme.outlineVariant),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('developer_about_github_button'),
                        onTap: _isLaunchingGithub ? null : _openGithubProfile,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: AppTheme.minTouchTargetSize,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: <Widget>[
                                const PremiumIconBadge.slate(
                                  icon: Icons.code_rounded,
                                  size: 38,
                                  borderRadius: 11,
                                  iconSize: 19,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        'GitHub',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 1),
                                      Text(
                                        kDeveloperGithubLabel,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: colorScheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                if (_isLaunchingGithub)
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colorScheme.primary,
                                    ),
                                  )
                                else
                                  Icon(
                                    Icons.open_in_new_rounded,
                                    size: 18,
                                    color: colorScheme.primary,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
              ],
            ),
          ),

          const SizedBox(height: 22),

          // ===================================================================
          // 3. KARTU TEKNOLOGI & SUMBER DATA
          // ===================================================================
          StaggeredFadeSlide(
            index: 2,
            verticalOffset: 12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    'Teknologi & Sumber Data',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  key: const Key('developer_about_tech_card'),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(AppTheme.radiusLg),
                    border: Border.all(color: colorScheme.outlineVariant),
                    boxShadow: AppTheme.adaptiveCardShadow(context),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          _TechChip(
                            label: 'Flutter',
                            icon: Icons.flutter_dash_rounded,
                            accentColor: Color(0xFF0284C7),
                          ),
                          _TechChip(
                            label: 'Firebase',
                            icon: Icons.local_fire_department_rounded,
                            accentColor: Color(0xFFD97706),
                          ),
                          _TechChip(
                            label: 'Cloudinary',
                            icon: Icons.photo_library_rounded,
                            accentColor: Color(0xFF4F46E5),
                          ),
                          _TechChip(
                            label: 'OpenStreetMap',
                            icon: Icons.map_rounded,
                            accentColor: Color(0xFF059669),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Referensi lokasi dan profil sekolah berasal dari data '
                        'Dapodik Kemendikdasmen, OpenStreetMap, serta pembaruan '
                        'Operator Sekolah.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
          Text(
            'Versi 2.3.1 (Rilis Final UAS • Provinsi Lampung)',
            key: const Key('developer_about_version_footer'),
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              color: AppTheme.adaptiveTextHint(context),
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _AppIdentityHeroCard extends StatelessWidget {
  const _AppIdentityHeroCard({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      key: const Key('developer_about_hero_card'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppTheme.radiusXl),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const <Color>[
                  Color(0xFF064E3B),
                  Color(0xFF0B2F25),
                  Color(0xFF111827),
                ]
              : const <Color>[
                  Color(0xFF064E3B),
                  Color(0xFF065F46),
                  Color(0xFF047857),
                ],
        ),
        border: Border.all(
          color: isDark
              ? AppTheme.darkPrimaryEmerald.withValues(alpha: 0.35)
              : Colors.white.withValues(alpha: 0.16),
        ),
        boxShadow: isDark
            ? const <BoxShadow>[]
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x2E065F46),
                  blurRadius: 20,
                  offset: Offset(0, 8),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          Positioned(
            top: -40,
            right: -30,
            child: IgnorePointer(
              child: Container(
                width: 140,
                height: 140,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -48,
            left: -24,
            child: IgnorePointer(
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppTheme.highlightAmber.withValues(alpha: 0.12),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 24),
            child: Column(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.28),
                      width: 1.4,
                    ),
                    color: Colors.white.withValues(alpha: 0.08),
                  ),
                  child: const AppLogoWidget(
                    size: 72,
                    borderRadiusFactor: 0.27,
                    showShadow: false,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        'Ayo Sekolah',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.highlightAmber.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppTheme.highlightAmber.withValues(alpha: 0.65),
                        ),
                      ),
                      child: const Text(
                        'v2.3.1',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFFDE68A),
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Membantu orang tua dan calon siswa se-Provinsi Lampung '
                  'menemukan sekolah terdekat, membandingkan pilihan, dan '
                  'menyiapkan pendaftaran PPDB dengan lebih mudah.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFFD1FAE5),
                    fontSize: 13,
                    height: 1.5,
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

class _DeveloperAvatar extends StatelessWidget {
  const _DeveloperAvatar();

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    return SizedBox(
      width: 72,
      height: 72,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: 72,
            height: 72,
            padding: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  Color(0xFF065F46),
                  Color(0xFF10B981),
                  Color(0xFFF59E0B),
                ],
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Color(0x2E065F46),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[Color(0xFF065F46), Color(0xFF0D9488)],
                ),
                border: Border.all(
                  color: isDark ? AppTheme.darkSurfaceCard : Colors.white,
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: const Text(
                'MF',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.6,
                ),
              ),
            ),
          ),
          Positioned(
            right: -1,
            bottom: -1,
            child: Container(
              width: 25,
              height: 25,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[Color(0xFFF59E0B), Color(0xFFD97706)],
                ),
                border: Border.all(
                  color: isDark ? AppTheme.darkSurfaceCard : Colors.white,
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.terminal_rounded,
                size: 13,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeveloperInfoRow extends StatelessWidget {
  const _DeveloperInfoRow({
    required this.badge,
    required this.label,
    required this.value,
  });

  final Widget badge;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          badge,
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                    height: 1.35,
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

class _TechChip extends StatelessWidget {
  const _TechChip({
    required this.label,
    required this.icon,
    required this.accentColor,
  });

  final String label;
  final IconData icon;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final Color fg = isDark
        ? Color.lerp(accentColor, Colors.white, 0.35)!
        : accentColor;
    final Color bg = accentColor.withValues(alpha: isDark ? 0.18 : 0.10);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: accentColor.withValues(alpha: isDark ? 0.42 : 0.26),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: fg,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}
