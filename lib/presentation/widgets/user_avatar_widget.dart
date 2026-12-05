import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

/// Widget reusable avatar profil pengguna dengan dukungan foto jaringan
/// (`CachedNetworkImage`), fallback inisial nama berlatar gradien Deep Emerald,
/// opsi lencana kamera pojok kanan bawah (`showEditBadge`), dan aksi `onTap`.
class UserAvatarWidget extends StatelessWidget {
  const UserAvatarWidget({
    super.key,
    required this.nama,
    this.photoUrl = '',
    this.radius = 32,
    this.showEditBadge = false,
    this.isLoading = false,
    this.onTap,
    this.gradientColors,
    this.borderColor,
    this.borderWidth = 0,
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

  /// Aksi saat avatar diketuk (misal membuka modal ganti foto profil).
  final VoidCallback? onTap;

  /// Warna gradien khusus untuk fallback inisial (default: Deep Emerald).
  final List<Color>? gradientColors;

  /// Warna bingkai tipis di sekeliling avatar (opsional).
  final Color? borderColor;

  /// Ketebalan bingkai luar avatar.
  final double borderWidth;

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
            fontSize: (radius * 0.72).clamp(13.0, 34.0),
            fontWeight: FontWeight.w800,
            color: Colors.white,
            letterSpacing: 0.4,
            height: 1.0,
          ),
        ),
      );
    }

    final Widget avatarCore = Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: borderWidth > 0 && borderColor != null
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
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x24065F46),
                  blurRadius: 14,
                  offset: Offset(0, 5),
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

    final Widget stacked = SizedBox(
      width: diameter,
      height: diameter,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          avatarCore,
          if (showEditBadge && !isLoading)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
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
              ),
            ),
        ],
      ),
    );

    final String effectiveLabel = semanticsLabel ??
        (onTap != null
            ? 'Foto profil $nama. Ketuk untuk ganti foto'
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
      child: Tooltip(
        message: showEditBadge ? 'Ganti foto profil' : 'Foto profil',
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: isLoading ? null : onTap,
            customBorder: const CircleBorder(),
            child: stacked,
          ),
        ),
      ),
    );
  }
}
