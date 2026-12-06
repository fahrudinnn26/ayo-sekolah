import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/utils/user_level_helper.dart';
import 'package:material_ui/material_ui.dart';

/// Pill lencana level pengguna yang elegan, halus, dan adaptif Light/Dark Mode.
///
/// Menampilkan ikon tematik & label level (mis. `Lv. 2 • Pencari Cermat` atau
/// `Operator Terverifikasi` untuk Admin) dengan latar gradasi lembut yang tidak
/// ramai.
class UserLevelBadge extends StatelessWidget {
  const UserLevelBadge({
    super.key,
    required this.levelInfo,
    this.compact = false,
    this.showTitle = true,
  });

  final UserLevelInfo levelInfo;

  /// Mode ringkas untuk kartu ulasan atau baris badge padat.
  final bool compact;

  /// Menampilkan nama lencana di samping nomor level (`Lv. X • Judul`).
  final bool showTitle;

  String _resolveLabel() {
    if (levelInfo.isAdminBadge) {
      return showTitle ? levelInfo.title : 'Terverifikasi';
    }
    if (levelInfo.isGuestBadge) {
      return showTitle ? levelInfo.title : 'Tamu';
    }
    return showTitle ? levelInfo.fullLabel : 'Lv. ${levelInfo.level}';
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final Color primary = levelInfo.primaryColor;
    final Color secondary = levelInfo.secondaryColor;

    final Color foreground = isDark
        ? (Color.lerp(secondary, Colors.white, 0.30) ?? secondary)
        : (Color.lerp(primary, const Color(0xFF0F172A), 0.22) ?? primary);

    final List<Color> backgroundGradient = isDark
        ? <Color>[
            primary.withValues(alpha: 0.24),
            secondary.withValues(alpha: 0.16),
          ]
        : <Color>[
            primary.withValues(alpha: 0.11),
            secondary.withValues(alpha: 0.16),
          ];

    final Color borderColor = isDark
        ? secondary.withValues(alpha: 0.40)
        : primary.withValues(alpha: 0.30);

    final double horizontalPad = compact ? 7.5 : 10.0;
    final double verticalPad = compact ? 3.0 : 4.5;
    final double iconSize = compact ? 12.0 : 14.0;
    final double fontSize = compact ? 10.5 : 11.5;

    return Semantics(
      label: 'Lencana ${_resolveLabel()}',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPad,
          vertical: verticalPad,
        ),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: backgroundGradient,
          ),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor, width: 0.9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              levelInfo.icon,
              size: iconSize,
              color: foreground,
            ),
            SizedBox(width: compact ? 3.5 : 5.0),
            Flexible(
              child: Text(
                _resolveLabel(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: fontSize,
                  fontWeight: FontWeight.w700,
                  color: foreground,
                  height: 1.15,
                  letterSpacing: 0.05,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
