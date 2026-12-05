import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

/// Label default jujur saat sekolah belum memiliki dokumentasi foto asli.
const String kEmptySchoolPhotoLabel = 'Foto asli belum tersedia';

/// Widget reusable untuk menampilkan foto gedung atau fasilitas sekolah
/// berbasis [CachedNetworkImage] dengan:
/// - *loading placeholder* berefek `Shimmer` halus,
/// - *fallback* placeholder arsitektur sekolah adaptif Light/Dark Mode yang
///   bersih bila URL kosong (`''`), tidak valid, offline, atau gagal dimuat,
/// - dukungan [borderRadius] dan [fit] (default [BoxFit.cover]).
class SchoolPhotoView extends StatelessWidget {
  const SchoolPhotoView({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.borderRadius,
    this.fit = BoxFit.cover,
    this.fallbackLabel,
    this.fallbackIcon = Icons.apartment_rounded,
    this.darkSurface = false,
    this.showFallbackLabel = true,
    this.heroTag,
  });

  /// Tag `Hero` opsional agar foto meluncur mulus antar layar. Gunakan tag
  /// unik (mis. `schoolHeroTag(id, 'home')`); `null` = tanpa animasi Hero.
  final Object? heroTag;

  final String imageUrl;
  final double? width;
  final double? height;
  final BorderRadius? borderRadius;
  final BoxFit fit;
  final String? fallbackLabel;
  final IconData fallbackIcon;
  final bool darkSurface;
  final bool showFallbackLabel;

  static bool _isValidHttpUrl(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return false;
    return uri.scheme == 'http' || uri.scheme == 'https';
  }

  @override
  Widget build(BuildContext context) {
    final String normalizedUrl = imageUrl.trim();
    final Widget content = _isValidHttpUrl(normalizedUrl)
        ? CachedNetworkImage(
            imageUrl: normalizedUrl,
            width: width,
            height: height,
            fit: fit,
            fadeInDuration: const Duration(milliseconds: 220),
            fadeOutDuration: const Duration(milliseconds: 120),
            errorListener: (_) {},
            placeholder: (BuildContext context, String url) =>
                SchoolPhotoPlaceholder(
              width: width,
              height: height,
              darkSurface: darkSurface,
            ),
            errorWidget: (BuildContext context, String url, Object error) =>
                SchoolPhotoFallback(
              width: width,
              height: height,
              icon: fallbackIcon,
              label: showFallbackLabel
                  ? (fallbackLabel?.trim().isNotEmpty == true
                      ? fallbackLabel!
                      : 'Foto sekolah belum termuat')
                  : null,
              darkSurface: darkSurface,
            ),
          )
        : SchoolPhotoFallback(
            width: width,
            height: height,
            icon: fallbackIcon,
            label: showFallbackLabel
                ? (fallbackLabel?.trim().isNotEmpty == true
                    ? fallbackLabel!
                    : kEmptySchoolPhotoLabel)
                : null,
            darkSurface: darkSurface,
          );

    final Widget framed = borderRadius != null
        ? ClipRRect(borderRadius: borderRadius!, child: content)
        : content;

    if (heroTag != null) {
      return Hero(tag: heroTag!, child: framed);
    }
    return framed;
  }
}

/// Placeholder lembut saat gambar jaringan sedang diunduh.
class SchoolPhotoPlaceholder extends StatelessWidget {
  const SchoolPhotoPlaceholder({
    super.key,
    this.width,
    this.height,
    this.darkSurface = false,
  });

  final double? width;
  final double? height;
  final bool darkSurface;

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        darkSurface || Theme.of(context).brightness == Brightness.dark;
    final Color base =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    final Color highlight =
        isDark ? const Color(0xFF334155) : const Color(0xFFF8FAFC);

    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Shimmer.fromColors(
            baseColor: base,
            highlightColor: highlight,
            // Dibatasi beberapa putaran agar tidak menahan `pumpAndSettle`
            // pada widget test saat unduhan tak kunjung selesai.
            loop: 3,
            child: Container(color: Colors.white),
          ),
          Center(
            child: Icon(
              Icons.photo_outlined,
              size: 30,
              color: isDark
                  ? Colors.white38
                  : AppTheme.primaryBlue.withValues(alpha: 0.35),
            ),
          ),
        ],
      ),
    );
  }
}

/// Placeholder arsitektur sekolah yang bersih & adaptif Light/Dark Mode ketika
/// URL foto asli kosong (`''`), offline, atau gagal dimuat.
class SchoolPhotoFallback extends StatelessWidget {
  const SchoolPhotoFallback({
    super.key,
    this.width,
    this.height,
    this.icon = Icons.apartment_rounded,
    this.label,
    this.darkSurface = false,
  });

  final double? width;
  final double? height;
  final IconData icon;
  final String? label;
  final bool darkSurface;

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        darkSurface || Theme.of(context).brightness == Brightness.dark;
    final bool isCompact = height != null && height! < 110;
    final bool isBanner =
        height != null && height! >= 110 && height! <= 165;

    final List<Color> gradientColors = isDark
        ? const <Color>[
            Color(0xFF0D2821),
            Color(0xFF111827),
            Color(0xFF1E293B),
          ]
        : const <Color>[
            Color(0xFFECFDF5),
            Color(0xFFD1FAE5),
            Color(0xFFE2E8F0),
          ];

    final Color accentRingColor = isDark
        ? AppTheme.darkPrimaryEmerald.withValues(alpha: 0.12)
        : AppTheme.primaryEmerald.withValues(alpha: 0.08);
    final Color badgeBg = isDark
        ? AppTheme.darkPrimaryEmerald.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.88);
    final Color badgeBorder = isDark
        ? AppTheme.darkPrimaryEmerald.withValues(alpha: 0.34)
        : AppTheme.primaryEmerald.withValues(alpha: 0.16);
    final Color iconColor =
        isDark ? AppTheme.darkOnPrimaryContainer : AppTheme.primaryEmerald;
    final Color labelBg = isDark
        ? const Color(0xFF0F172A).withValues(alpha: 0.56)
        : Colors.white.withValues(alpha: 0.72);
    final Color textColor =
        isDark ? const Color(0xFFCBD5E1) : AppTheme.primaryEmeraldDark;

    final double iconPadding = isCompact ? 8 : (isBanner ? 9 : 13);
    final double iconSize = isCompact ? 22 : (isBanner ? 24 : 30);

    return ClipRect(
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: gradientColors,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            // Aksen arsitektur geometris lembut agar tidak terasa kosong/rusak
            Positioned(
              top: -28,
              right: -24,
              child: Container(
                width: isCompact ? 56 : 112,
                height: isCompact ? 56 : 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: accentRingColor, width: 1.5),
                  color: accentRingColor.withValues(alpha: isDark ? 0.06 : 0.05),
                ),
              ),
            ),
            Positioned(
              bottom: -34,
              left: -20,
              child: Container(
                width: isCompact ? 52 : 98,
                height: isCompact ? 52 : 98,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: accentRingColor, width: 1.2),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.symmetric(
                horizontal: 14,
                vertical: isCompact ? 6 : (isBanner ? 8 : 14),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    padding: EdgeInsets.all(iconPadding),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: badgeBorder),
                      boxShadow: isDark
                          ? null
                          : const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x12065F46),
                                blurRadius: 10,
                                offset: Offset(0, 3),
                              ),
                            ],
                    ),
                    child: Icon(
                      icon,
                      size: iconSize,
                      color: iconColor,
                    ),
                  ),
                  if (label != null &&
                      label!.trim().isNotEmpty &&
                      !isCompact) ...<Widget>[
                    SizedBox(height: isBanner ? 6 : 10),
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isBanner ? 9 : 12,
                        vertical: isBanner ? 3 : 4,
                      ),
                      decoration: BoxDecoration(
                        color: labelBg,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(color: badgeBorder),
                      ),
                      child: Text(
                        label!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: isBanner ? 11 : 12,
                          fontWeight: FontWeight.w600,
                          color: textColor,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
