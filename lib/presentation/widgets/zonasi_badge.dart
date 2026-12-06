import 'dart:ui' show ImageFilter;

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:material_ui/material_ui.dart';

/// Badge indikator status zonasi berbasis warna beserta jarak terformat (m/km).
///
/// Mendukung dua tampilan:
/// - **Standar (`frosted: false`)**: pil *soft-tinted* bersih adaptif Light/Dark.
/// - **Kaca transparan (`frosted: true`)**: *frosted glass pill* untuk dipasang
///   tunggal di pojok foto `SchoolCard` bergaya editorial Airbnb/Traveloka.
///
/// Aturan warna semantik sesuai [PpdbConstants]:
/// - `<= 800 m` -> Hijau (**Sangat Dekat**)
/// - `801–1500 m` -> Oranye/Amber (**Cukup Dekat**)
/// - `> 1500 m` -> Merah (**Jarak Jauh**)
class ZonasiBadge extends StatelessWidget {
  const ZonasiBadge({
    super.key,
    required this.jarakMeter,
    this.showDistance = true,
    this.compact = false,
    this.frosted = false,
  });

  /// Jarak garis lurus (Haversine) dalam satuan meter.
  final double jarakMeter;

  /// Menampilkan jarak terformat (m/km) berdampingan dengan label status zonasi.
  final bool showDistance;

  /// Gunakan tampilan padding dan teks lebih ringkas untuk ruang terbatas.
  final bool compact;

  /// Gunakan tampilan pil kaca transparan (*frosted glass*) di atas foto.
  final bool frosted;

  /// Mengembalikan warna teks/ikon adaptif sesuai [status] & brightness tema.
  static Color foregroundColorFor(
    StatusZonasi status, {
    bool isDark = false,
  }) {
    switch (status) {
      case StatusZonasi.sangatAman:
        return isDark ? AppTheme.darkStatusAman : AppTheme.statusAman;
      case StatusZonasi.waspada:
        return isDark ? AppTheme.darkStatusWaspada : AppTheme.statusWaspada;
      case StatusZonasi.berisiko:
        return isDark ? AppTheme.darkError : AppTheme.statusBerisiko;
    }
  }

  /// Mengembalikan warna latar badge adaptif sesuai [status] & brightness tema.
  static Color backgroundColorFor(
    StatusZonasi status, {
    bool isDark = false,
  }) {
    switch (status) {
      case StatusZonasi.sangatAman:
        return isDark
            ? AppTheme.darkStatusAmanBackground
            : AppTheme.statusAmanBackground;
      case StatusZonasi.waspada:
        return isDark
            ? AppTheme.darkStatusWaspadaBackground
            : AppTheme.statusWaspadaBackground;
      case StatusZonasi.berisiko:
        return isDark
            ? AppTheme.darkErrorBackground
            : AppTheme.statusBerisikoBackground;
    }
  }

  /// Mengembalikan ikon indikator sesuai [status].
  static IconData iconFor(StatusZonasi status) {
    switch (status) {
      case StatusZonasi.sangatAman:
        return Icons.check_circle_rounded;
      case StatusZonasi.waspada:
        return Icons.warning_amber_rounded;
      case StatusZonasi.berisiko:
        return Icons.error_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final StatusZonasi status =
        HaversineCalculator.tentukanStatusZonasi(jarakMeter);
    final String jarakText = HaversineCalculator.formatJarak(jarakMeter);
    final Color foreground = foregroundColorFor(status, isDark: isDark);
    final String labelText =
        showDistance ? '$jarakText • ${status.label}' : status.label;

    if (frosted) {
      final Color glassFill = isDark
          ? const Color(0xFF0A0E17).withValues(alpha: 0.72)
          : Colors.white.withValues(alpha: 0.88);
      final Color glassBorder = isDark
          ? Colors.white.withValues(alpha: 0.14)
          : Colors.white.withValues(alpha: 0.75);
      final Color glassText =
          isDark ? AppTheme.darkTextPrimary : AppTheme.textPrimary;
      final Color dotColor = foregroundColorFor(status, isDark: isDark);

      return Semantics(
        label: 'Jarak $jarakText, kategori ${status.label}',
        child: ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10 : 12,
                vertical: compact ? 5 : 6,
              ),
              decoration: BoxDecoration(
                color: glassFill,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: glassBorder, width: 0.9),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      labelText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 11.5 : 12.5,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.1,
                        color: glassText,
                        height: 1.15,
                        fontFeatures: AppTheme.tabularFigures,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final Color background = backgroundColorFor(status, isDark: isDark);
    final IconData icon = iconFor(status);

    return Semantics(
      label: 'Jarak $jarakText, kategori ${status.label}',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 3.5 : 5.5,
        ),
        decoration: BoxDecoration(
          color: background.withValues(alpha: isDark ? 0.9 : 0.72),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: compact ? 12.5 : 15,
              color: foreground,
            ),
            SizedBox(width: compact ? 4 : 5),
            Flexible(
              child: Text(
                labelText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: compact ? 11.5 : 12.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.05,
                  color: foreground,
                  height: 1.2,
                  fontFeatures: AppTheme.tabularFigures,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
