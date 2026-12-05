import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

/// Widget reusable untuk menampilkan foto gedung atau fasilitas sekolah
/// berbasis [CachedNetworkImage] dengan:
/// - *loading placeholder* berefek `Shimmer` halus,
/// - *fallback* ilustrasi ikon gedung sekolah rapi bila URL kosong, tidak
///   valid, offline, atau gagal dimuat,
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
                    : 'Dokumentasi foto belum tersedia')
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

/// Ilustrasi fallback gedung sekolah yang rapi ketika URL kosong atau offline.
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
    final bool isCompact = height != null && height! < 110;
    final Color circleColor = darkSurface
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.white.withValues(alpha: 0.8);
    final Color iconColor =
        darkSurface ? Colors.white70 : AppTheme.primaryBlue;
    final Color textColor =
        darkSurface ? Colors.white60 : AppTheme.primaryDark;

    return Container(
      width: width,
      height: height,
      padding: EdgeInsets.symmetric(
        horizontal: 14,
        vertical: isCompact ? 8 : 12,
      ),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: darkSurface
              ? const <Color>[Color(0xFF1E293B), Color(0xFF0F172A)]
              : const <Color>[
                  AppTheme.primaryContainer,
                  AppTheme.secondaryContainer,
                ],
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              padding: EdgeInsets.all(isCompact ? 8 : 12),
              decoration: BoxDecoration(
                color: circleColor,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: isCompact ? 22 : 30,
                color: iconColor,
              ),
            ),
            if (label != null && label!.trim().isNotEmpty && !isCompact) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                label!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
