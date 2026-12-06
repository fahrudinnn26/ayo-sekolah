import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Wadah ikon *squircle soft-tinted* minimalis (sudut membulat ~11–12px,
/// default `40dp`) dengan latar warna transparan lembut (`10–14%` opacity) dan
/// ikon warna tegas senada tanpa gradien mencolok maupun *drop shadow* berat —
/// terinspirasi kebersihan visual halaman Pengaturan iOS / Gojek modern.
class PremiumIconBadge extends StatelessWidget {
  const PremiumIconBadge({
    super.key,
    required this.icon,
    required this.gradientColors,
    this.iconColor = Colors.white,
    this.shadowColor,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  });

  /// Preset Deep Emerald (Pengaturan, Tema Aplikasi, SMP).
  const PremiumIconBadge.emerald({
    super.key,
    required this.icon,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  })  : gradientColors = const <Color>[Color(0xFF059669), Color(0xFF10B981)],
        iconColor = Colors.white,
        shadowColor = const Color(0xFF059669);

  /// Preset Teal (Bersihkan Cache Foto, SMA).
  const PremiumIconBadge.teal({
    super.key,
    required this.icon,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  })  : gradientColors = const <Color>[Color(0xFF0D9488), Color(0xFF2DD4BF)],
        iconColor = Colors.white,
        shadowColor = const Color(0xFF0D9488);

  /// Preset Sky Blue (Ganti Foto Profil, Mode Peta, SD).
  const PremiumIconBadge.sky({
    super.key,
    required this.icon,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  })  : gradientColors = const <Color>[Color(0xFF0284C7), Color(0xFF38BDF8)],
        iconColor = Colors.white,
        shadowColor = const Color(0xFF0284C7);

  /// Preset Royal Blue (Pusat Bantuan / FAQ).
  const PremiumIconBadge.blue({
    super.key,
    required this.icon,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  })  : gradientColors = const <Color>[Color(0xFF2563EB), Color(0xFF60A5FA)],
        iconColor = Colors.white,
        shadowColor = const Color(0xFF2563EB);

  /// Preset Indigo (Ubah Nama Profil, Panduan Awal).
  const PremiumIconBadge.indigo({
    super.key,
    required this.icon,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  })  : gradientColors = const <Color>[Color(0xFF4F46E5), Color(0xFF818CF8)],
        iconColor = Colors.white,
        shadowColor = const Color(0xFF4F46E5);

  /// Preset Violet (Tentang Pengembang, SMK).
  const PremiumIconBadge.violet({
    super.key,
    required this.icon,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  })  : gradientColors = const <Color>[Color(0xFF7C3AED), Color(0xFFA78BFA)],
        iconColor = Colors.white,
        shadowColor = const Color(0xFF7C3AED);

  /// Preset Amber (Panel Admin & Operator, Reset Kata Sandi).
  const PremiumIconBadge.amber({
    super.key,
    required this.icon,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  })  : gradientColors = const <Color>[Color(0xFFD97706), Color(0xFFF59E0B)],
        iconColor = Colors.white,
        shadowColor = const Color(0xFFD97706);

  /// Preset Orange (Disclaimer Simulasi).
  const PremiumIconBadge.orange({
    super.key,
    required this.icon,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  })  : gradientColors = const <Color>[Color(0xFFEA580C), Color(0xFFFB923C)],
        iconColor = Colors.white,
        shadowColor = const Color(0xFFEA580C);

  /// Preset Rose (Keluar Akun, Hapus Foto).
  const PremiumIconBadge.rose({
    super.key,
    required this.icon,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  })  : gradientColors = const <Color>[Color(0xFFDC2626), Color(0xFFF87171)],
        iconColor = Colors.white,
        shadowColor = const Color(0xFFDC2626);

  /// Preset Slate (Mode Tamu / netral).
  const PremiumIconBadge.slate({
    super.key,
    required this.icon,
    this.size = 40,
    this.borderRadius = 11.5,
    this.iconSize = 20,
    this.label,
  })  : gradientColors = const <Color>[Color(0xFF475569), Color(0xFF64748B)],
        iconColor = Colors.white,
        shadowColor = const Color(0xFF475569);

  /// Ikon yang ditampilkan di tengah wadah (diabaikan jika [label] diisi).
  final IconData icon;

  /// Pasangan warna gradien dua nada lembut (minimal 2 warna).
  final List<Color> gradientColors;

  /// Warna ikon atau teks [label] di tengah wadah.
  final Color iconColor;

  /// Warna bayangan lembut di bawah wadah (default: warna pertama gradien).
  final Color? shadowColor;

  /// Ukuran sisi squircle dalam dp (disarankan 38–40dp).
  final double size;

  /// Radius sudut membulat squircle (disarankan 11–12px).
  final double borderRadius;

  /// Ukuran ikon di tengah wadah.
  final double iconSize;

  /// Opsional: teks ringkas pengganti ikon (misal badge jenjang `SMA`/`SMP`).
  final String? label;

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final Color primaryTone =
        gradientColors.isNotEmpty ? gradientColors.first : AppTheme.primaryEmerald;
    final Color darkTone = gradientColors.length >= 2
        ? gradientColors[1]
        : (Color.lerp(primaryTone, Colors.white, 0.32) ?? primaryTone);
    final Color tintBase = isDark ? darkTone : primaryTone;

    // Jika caller memakai default legacy `Colors.white` (dari era gradien),
    // otomatis pakai warna ikon tegas senada agar tampil tenang & soft-tinted.
    final Color effectiveForeground = iconColor == Colors.white
        ? (isDark ? darkTone : primaryTone)
        : iconColor;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tintBase.withValues(alpha: isDark ? 0.14 : 0.11),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      alignment: Alignment.center,
      child: (label != null && label!.trim().isNotEmpty)
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label!.trim(),
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: (size * 0.29).clamp(10.0, 14.0),
                    fontWeight: FontWeight.w800,
                    color: effectiveForeground,
                    letterSpacing: -0.1,
                    height: 1.0,
                  ),
                ),
              ),
            )
          : Icon(
              icon,
              size: iconSize,
              color: effectiveForeground,
            ),
    );
  }
}
