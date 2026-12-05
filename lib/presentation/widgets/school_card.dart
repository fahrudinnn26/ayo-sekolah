import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Kartu informasi sekolah Material Design 3 modern dengan banner foto gedung
/// (`fotoUtama`), lencana mengambang (Jenjang, Akreditasi, Kabupaten/Kota),
/// tombol bookmark di pojok kanan atas foto, status zonasi (`ZonasiBadge`),
/// ringkasan kuota/passing grade, serta tombol toggle "Bandingkan".
class SchoolCard extends StatelessWidget {
  const SchoolCard({
    super.key,
    required this.school,
    required this.jarakMeter,
    required this.onTap,
  });

  final SchoolModel school;
  final double jarakMeter;
  final VoidCallback onTap;

  static const double photoBannerHeight = 140.0;

  Color _jenjangBackgroundColor(String jenjang) {
    switch (jenjang.toUpperCase()) {
      case 'SD':
        return const Color(0xFF0284C7);
      case 'SMP':
        return AppTheme.primaryBlue;
      case 'SMA':
        return AppTheme.secondaryGreen;
      case 'SMK':
        return const Color(0xFF6D28D9);
      default:
        return AppTheme.primaryBlue;
    }
  }

  void _handleToggleCompare(BuildContext context) {
    final SchoolProvider provider = context.read<SchoolProvider>();
    final bool changed = provider.toggleCompareSchool(school);
    if (changed) return;

    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Maksimal 2 sekolah dapat dibandingkan sekaligus. '
          'Hapus salah satu pilihan terlebih dahulu.',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isCompared = context.select<SchoolProvider, bool>(
      (SchoolProvider provider) => provider.isSchoolCompared(school.idSchool),
    );
    final bool isCompareFull = context.select<SchoolProvider, bool>(
      (SchoolProvider provider) => provider.isCompareFull,
    );
    final bool isBookmarked = watchIsSchoolBookmarked(context, school.idSchool);
    final bool isPhotoVerified = school.isPhotoVerified ||
        SchoolModel.isCloudinaryPhotoUrl(school.fotoUtama);

    final Color jenjangColor = _jenjangBackgroundColor(school.jenjang);
    final String regionBadge = LampungRegions.shortLabel(school.kabupaten);
    final String locationLine = school.kecamatan.trim().isNotEmpty
        ? 'Kec. ${school.kecamatan} • ${school.status}'
        : school.alamatPosko;

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isCompared ? AppTheme.primaryBlue : AppTheme.dividerColor,
          width: isCompared ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // 1. Banner Foto Gedung Sekolah + Lencana Mengambang + Bookmark
            SizedBox(
              height: photoBannerHeight,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  SchoolPhotoView(
                    imageUrl: school.fotoUtama,
                    width: double.infinity,
                    height: photoBannerHeight,
                    fit: BoxFit.cover,
                    showFallbackLabel: false,
                  ),
                  // Gradient halus atas & bawah agar badge selalu terbaca jelas
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Colors.black.withValues(alpha: 0.42),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.56),
                        ],
                        stops: const <double>[0.0, 0.45, 1.0],
                      ),
                    ),
                  ),
                  // Pojok kiri atas: Badge Jenjang & Akreditasi
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 60,
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        _FloatingPill(
                          label: school.jenjang,
                          backgroundColor: jenjangColor,
                          foregroundColor: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                        _FloatingPill(
                          label: 'Akreditasi ${school.akreditasi}',
                          icon: Icons.verified_rounded,
                          backgroundColor:
                              Colors.white.withValues(alpha: 0.94),
                          foregroundColor: AppTheme.primaryDark,
                        ),
                      ],
                    ),
                  ),
                  // Pojok kanan atas: Tombol Bookmark (touch target >= 48dp)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: IconButton(
                      key: Key('school_card_bookmark_${school.idSchool}'),
                      onPressed: () =>
                          handleToggleSchoolBookmark(context, school),
                      tooltip: isBookmarked
                          ? 'Hapus dari bookmark'
                          : 'Simpan ke Sekolah Impian',
                      icon: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                          boxShadow: const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x260F172A),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          isBookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_border_rounded,
                          size: 20,
                          color: isBookmarked
                              ? AppTheme.primaryBlue
                              : AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  // Pojok kiri bawah: Badge Kabupaten/Kota (+ penanda foto verified)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 10,
                    child: Row(
                      children: <Widget>[
                        Flexible(
                          child: _FloatingPill(
                            label: regionBadge,
                            icon: Icons.location_on_rounded,
                            backgroundColor:
                                const Color(0xFF0F172A).withValues(alpha: 0.72),
                            foregroundColor: Colors.white,
                          ),
                        ),
                        if (isPhotoVerified) ...<Widget>[
                          const Spacer(),
                          _FloatingPill(
                            label: 'Terverifikasi',
                            icon: Icons.cloud_done_rounded,
                            backgroundColor:
                                AppTheme.statusAman.withValues(alpha: 0.9),
                            foregroundColor: Colors.white,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Ringkasan Profil Sekolah yang Bersih & Lega
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    school.namaSekolah,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.place_outlined,
                        size: 15,
                        color: AppTheme.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          locationLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Badge indikator jarak & status zonasi
                  ZonasiBadge(jarakMeter: jarakMeter),
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 10),

                  // Baris bawah: Total Kuota & Tombol Toggle Bandingkan
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.groups_2_outlined,
                                  size: 16,
                                  color: AppTheme.primaryBlue,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Total Kuota: ${school.totalKuota} kursi',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              school.passingGrade > 0
                                  ? 'Passing Grade: ${school.passingGrade.toStringAsFixed(1)}'
                                  : 'Seleksi utama via Zonasi & Afirmasi',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      _CompareToggleButton(
                        isCompared: isCompared,
                        isLimitReached: isCompareFull && !isCompared,
                        onPressed: () => _handleToggleCompare(context),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloatingPill extends StatelessWidget {
  const _FloatingPill({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
    this.fontWeight = FontWeight.w600,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 12, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: fontWeight,
                color: foregroundColor,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompareToggleButton extends StatelessWidget {
  const _CompareToggleButton({
    required this.isCompared,
    required this.isLimitReached,
    required this.onPressed,
  });

  final bool isCompared;
  final bool isLimitReached;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    if (isCompared) {
      return FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: AppTheme.secondaryGreen,
          foregroundColor: Colors.white,
          minimumSize: const Size(
            AppTheme.minTouchTargetSize,
            AppTheme.minTouchTargetSize,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        ),
        icon: const Icon(Icons.check_rounded, size: 18),
        label: const Text('Dipilih'),
      );
    }

    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor:
            isLimitReached ? AppTheme.textSecondary : AppTheme.primaryBlue,
        side: BorderSide(
          color: isLimitReached ? AppTheme.borderColor : AppTheme.primaryBlue,
          width: 1.25,
        ),
        minimumSize: const Size(
          AppTheme.minTouchTargetSize,
          AppTheme.minTouchTargetSize,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      ),
      icon: const Icon(Icons.compare_arrows_rounded, size: 18),
      label: const Text('Bandingkan'),
    );
  }
}
