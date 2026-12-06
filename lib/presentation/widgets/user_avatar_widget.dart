import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/utils/user_level_helper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

/// Widget reusable avatar profil pengguna dengan dukungan foto jaringan
/// (`CachedNetworkImage`), fallback inisial nama berlatar gradien Deep Emerald,
/// bingkai cincin gradasi tipis opsional sesuai [levelInfo] (termasuk ikon
/// perisai mini halus untuk Admin), lencana kamera (`showEditBadge`), dan aksi
/// `onTap`.
class UserAvatarWidget extends StatelessWidget {
  const UserAvatarWidget({
    super.key,
    required this.nama,
    this.photoUrl = '',
    this.radius = 32,
    this.showEditBadge = false,
    this.isLoading = false,
    this.onTap,
    this.onEditBadgeTap,
    this.heroTag,
    this.gradientColors,
    this.borderColor,
    this.borderWidth = 0,
    this.levelInfo,
    this.ringGradientColors,
    this.ringWidth,
    this.showAdminShield = true,
    this.semanticsLabel,
  });

  /// Nama pengguna untuk membentuk inisial 1–2 huruf saat foto kosong/gagal muat.
  final String nama;

  /// URL foto profil (HTTPS/HTTP). Kosong = tampilkan inisial nama.
  final String photoUrl;

  /// Jari-jari avatar lingkaran dalam dp (diameter = `radius * 2`).
  final double radius;

  /// Menampilkan lencana ikon kamera elegan di pojok kanan bawah avatar.
  final bool showEditBadge;

  /// Menampilkan indikator loading di atas avatar saat unggah/hapus foto.
  final bool isLoading;

  /// Aksi saat area utama avatar diketuk (mis. buka pratinjau zoom layar penuh).
  final VoidCallback? onTap;

  /// Aksi terpisah saat ikon kamera kecil di pojok kanan bawah diketuk
  /// (mis. buka modal ganti foto profil). Jika `null`, mewarisi [onTap].
  final VoidCallback? onEditBadgeTap;

  /// Tag `Hero` opsional untuk memuluskan transisi zoom avatar layar penuh.
  final Object? heroTag;

  /// Warna gradien khusus untuk fallback inisial (default: Deep Emerald).
  final List<Color>? gradientColors;

  /// Warna bingkai tipis di sekeliling avatar (opsional).
  final Color? borderColor;

  /// Ketebalan bingkai luar avatar.
  final double borderWidth;

  /// Informasi level pengguna opsional untuk menampilkan cincin gradasi tipis
  /// elegan di sekeliling avatar (serta ikon perisai mini khusus Admin).
  final UserLevelInfo? levelInfo;

  /// Warna gradasi cincin kustom (menggantikan warna dari [levelInfo] bila diisi).
  final List<Color>? ringGradientColors;

  /// Ketebalan cincin gradasi level opsional.
  final double? ringWidth;

  /// Menampilkan ikon perisai mini halus apabila [levelInfo?.isAdminBadge] `true`.
  final bool showAdminShield;

  /// Label aksesibilitas kustom.
  final String? semanticsLabel;

  static bool _isValidHttpUrl(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return false;
    return uri.scheme == 'http' || uri.scheme == 'https';
  }

  /// Menghitung inisial 1–2 huruf kapital dari [rawName].
  static String initialsFromName(String rawName) {
    final List<String> parts = rawName
        .trim()
        .split(RegExp(r'\s+'))
        .where((String part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts[1].substring(0, 1)}'
        .toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = AppTheme.isDark(context);
    final double diameter = radius * 2;
    final String normalizedUrl = photoUrl.trim();
    final bool hasValidUrl = _isValidHttpUrl(normalizedUrl);
    final String initials = initialsFromName(nama);

    final List<Color> resolvedGradient = gradientColors ??
        (isDark
            ? const <Color>[Color(0xFF047857), Color(0xFF10B981)]
            : const <Color>[Color(0xFF065F46), Color(0xFF0D9488)]);

    final double badgeSize = (radius * 0.72).clamp(22.0, 30.0);
    final double badgeIconSize = (badgeSize * 0.54).clamp(12.0, 16.0);

    Widget buildInitialsFallback() {
      return Container(
        key: const Key('user_avatar_initials_fallback'),
        width: diameter,
        height: diameter,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: resolvedGradient,
          ),
        ),
        child: Text(
          initials,
          style: TextStyle(
            fontSize: (radius * 0.72).clamp(13.0, 88.0),
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: 0.4,
            height: 1.0,
          ),
        ),
      );
    }

    final List<Color>? effectiveRingColors =
        ringGradientColors != null && ringGradientColors!.length >= 2
            ? ringGradientColors
            : (levelInfo != null && !levelInfo!.isGuestBadge
                ? levelInfo!.gradientColors
                : null);
    final bool hasLevelRing = effectiveRingColors != null;
    final double effectiveRingWidth =
        ringWidth ?? (radius >= 28 ? 2.6 : 1.9);
    final double effectiveRingGap = radius >= 28 ? 2.0 : 1.3;
    final double outerDiameter = hasLevelRing
        ? diameter + (effectiveRingWidth + effectiveRingGap) * 2
        : diameter;
    final bool shouldShowAdminShield =
        showAdminShield && (levelInfo?.isAdminBadge ?? false) && !isLoading;
    final double shieldSize = (radius * 0.56).clamp(15.0, 22.0);
    final double shieldIconSize = (shieldSize * 0.60).clamp(9.0, 13.0);

    final Widget avatarCore = Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: !hasLevelRing && borderWidth > 0 && borderColor != null
            ? Border.all(color: borderColor!, width: borderWidth)
            : null,
        boxShadow: isDark
            ? const <BoxShadow>[
                BoxShadow(
                  color: Color(0x3D000000),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ]
            : <BoxShadow>[
                BoxShadow(
                  color: (hasLevelRing
                          ? effectiveRingColors.first
                          : const Color(0xFF065F46))
                      .withValues(alpha: 0.16),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (hasValidUrl)
              CachedNetworkImage(
                imageUrl: normalizedUrl,
                width: diameter,
                height: diameter,
                fit: BoxFit.cover,
                fadeInDuration: const Duration(milliseconds: 200),
                fadeOutDuration: const Duration(milliseconds: 120),
                errorListener: (_) {},
                placeholder: (BuildContext context, String url) =>
                    buildInitialsFallback(),
                errorWidget:
                    (BuildContext context, String url, Object error) =>
                        buildInitialsFallback(),
              )
            else
              buildInitialsFallback(),
            if (isLoading)
              ColoredBox(
                color: Colors.black.withValues(alpha: 0.48),
                child: Center(
                  child: SizedBox(
                    width: radius * 0.65,
                    height: radius * 0.65,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    final Widget framedAvatar = hasLevelRing
        ? Container(
            key: const Key('user_avatar_level_ring'),
            width: outerDiameter,
            height: outerDiameter,
            padding: EdgeInsets.all(effectiveRingWidth),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: effectiveRingColors,
              ),
            ),
            child: Container(
              padding: EdgeInsets.all(effectiveRingGap),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: borderColor ?? theme.cardColor,
              ),
              child: avatarCore,
            ),
          )
        : avatarCore;

    final Widget heroAwareAvatar = heroTag != null
        ? Hero(
            tag: heroTag!,
            child: Material(
              type: MaterialType.transparency,
              child: framedAvatar,
            ),
          )
        : framedAvatar;

    final Widget tappableMainAvatar = onTap == null
        ? heroAwareAvatar
        : Tooltip(
            message: onEditBadgeTap != null
                ? 'Lihat foto profil'
                : (showEditBadge ? 'Ganti foto profil' : 'Foto profil'),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                onTap: isLoading ? null : onTap,
                customBorder: const CircleBorder(),
                child: heroAwareAvatar,
              ),
            ),
          );

    final VoidCallback? resolvedEditTap = onEditBadgeTap ?? onTap;

    Widget buildEditBadgeCircle() {
      return Container(
        key: const Key('user_avatar_edit_badge'),
        width: badgeSize,
        height: badgeSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFF059669), Color(0xFF065F46)],
          ),
          border: Border.all(
            color: borderColor ?? theme.cardColor,
            width: 2.2,
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x330F172A),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.camera_alt_rounded,
          size: badgeIconSize,
          color: Colors.white,
        ),
      );
    }

    final Widget stacked = SizedBox(
      width: outerDiameter,
      height: outerDiameter,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          tappableMainAvatar,
          if (shouldShowAdminShield)
            Positioned(
              right: -1,
              top: showEditBadge ? -1 : null,
              bottom: showEditBadge ? null : -1,
              child: IgnorePointer(
                child: Container(
                  key: const Key('user_avatar_admin_shield'),
                  width: shieldSize,
                  height: shieldSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        UserLevelHelper.adminPrimaryColor,
                        UserLevelHelper.adminSecondaryColor,
                      ],
                    ),
                    border: Border.all(
                      color: borderColor ?? theme.cardColor,
                      width: 1.6,
                    ),
                    boxShadow: const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x2E0F172A),
                        blurRadius: 4,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.verified_user_rounded,
                    size: shieldIconSize,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          if (showEditBadge && !isLoading)
            Positioned(
              right: -5,
              bottom: -5,
              child: resolvedEditTap != null
                  ? Semantics(
                      label: 'Ubah foto profil',
                      button: true,
                      child: Tooltip(
                        message: 'Ganti foto profil',
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: isLoading ? null : resolvedEditTap,
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: buildEditBadgeCircle(),
                          ),
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.all(3),
                      child: buildEditBadgeCircle(),
                    ),
            ),
        ],
      ),
    );

    final String effectiveLabel = semanticsLabel ??
        (onTap != null
            ? (onEditBadgeTap != null
                ? 'Foto profil $nama. Ketuk untuk perbesar'
                : 'Foto profil $nama. Ketuk untuk ganti foto')
            : 'Foto profil $nama');

    if (onTap == null) {
      return Semantics(
        label: effectiveLabel,
        image: true,
        child: stacked,
      );
    }

    return Semantics(
      label: effectiveLabel,
      button: true,
      child: stacked,
    );
  }
}
