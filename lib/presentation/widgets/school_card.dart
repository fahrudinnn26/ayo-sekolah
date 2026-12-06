import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:ayo_sekolah/presentation/widgets/school_reviews_tab.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Kartu informasi sekolah modern & ringkas dengan foto gedung tajam di atas,
/// lencana mengambang (Jenjang, Akreditasi, Kabupaten/Kota), tombol bookmark,
/// alamat singkat + `ZonasiBadge`, metrik `Kuota` & `Passing Grade`, serta
/// tombol kompak **Bandingkan**.
class SchoolCard extends StatelessWidget {
  const SchoolCard({
    super.key,
    required this.school,
    required this.jarakMeter,
    required this.onTap,
    this.onLongPress,
    this.heroTag,
  });

  /// Tag Hero unik untuk foto gedung (mis. `schoolHeroTag(id, 'home')`).
  final String? heroTag;

  final SchoolModel school;
  final double jarakMeter;
  final VoidCallback onTap;

  /// Callback opsional saat kartu ditekan tahan (mis. *Peek & Pop Blur*).
  final VoidCallback? onLongPress;

  static const double photoBannerHeight = 148.0;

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
        content: Text('Maksimal 2 sekolah bisa dibandingkan.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);
    final bool isCompared = context.select<SchoolProvider, bool>(
      (SchoolProvider provider) => provider.isSchoolCompared(school.idSchool),
    );
    final bool isCompareFull = context.select<SchoolProvider, bool>(
      (SchoolProvider provider) => provider.isCompareFull,
    );
    final bool isBookmarked = watchIsSchoolBookmarked(context, school.idSchool);
    final ({int count, double average}) ratingSummary =
        watchSchoolRatingSummary(context, school.idSchool);
    final bool hasPhoto = school.fotoUtama.trim().isNotEmpty;
    final bool isPhotoVerified = school.isPhotoVerified ||
        SchoolModel.isCloudinaryPhotoUrl(school.fotoUtama);

    final Color jenjangColor = _jenjangBackgroundColor(school.jenjang);
    final String regionBadge = LampungRegions.shortLabel(school.kabupaten);
    final String locationLine = school.kecamatan.trim().isNotEmpty
        ? 'Kec. ${school.kecamatan}'
        : school.alamatPosko;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      elevation: isDark ? 0 : (isCompared ? 1.5 : 0.8),
      shadowColor: AppTheme.cardShadowColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        side: BorderSide(
          color: isCompared ? colorScheme.primary : colorScheme.outlineVariant,
          width: isCompared ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // 1. Foto Gedung + Gradient Halus + Lencana Ringkas + Bookmark
            SizedBox(
              height: photoBannerHeight,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  SchoolPhotoView(
                    imageUrl: school.fotoUtama,
                    heroTag: heroTag,
                    width: double.infinity,
                    height: photoBannerHeight,
                    fit: BoxFit.cover,
                    showFallbackLabel: !hasPhoto,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: hasPhoto
                            ? <Color>[
                                Colors.black.withValues(alpha: 0.22),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.62),
                              ]
                            : <Color>[
                                Colors.black.withValues(alpha: 0.06),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.14),
                              ],
                        stops: const <double>[0.0, 0.48, 1.0],
                      ),
                    ),
                  ),
                  // Kiri atas: Jenjang & Akreditasi
                  Positioned(
                    top: 10,
                    left: 12,
                    right: 58,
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
                          backgroundColor: Colors.white.withValues(alpha: 0.94),
                          foregroundColor: AppTheme.primaryDark,
                        ),
                      ],
                    ),
                  ),
                  // Kanan atas: Bookmark (touch target >= 48dp)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: IconButton(
                      key: Key('school_card_bookmark_${school.idSchool}'),
                      onPressed: () =>
                          handleToggleSchoolBookmark(context, school),
                      tooltip: isBookmarked
                          ? 'Hapus dari daftar simpan'
                          : 'Simpan sekolah',
                      icon: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                          boxShadow: const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x240F172A),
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
                          size: 19,
                          color: isBookmarked
                              ? AppTheme.primaryBlue
                              : AppTheme.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  // Bawah foto: Kabupaten/Kota (+ penanda terverifikasi)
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
                                const Color(0xFF0F172A).withValues(alpha: 0.68),
                            foregroundColor: Colors.white,
                          ),
                        ),
                        if (isPhotoVerified) ...<Widget>[
                          const SizedBox(width: 8),
                          _FloatingPill(
                            label: 'Terverifikasi',
                            icon: Icons.verified_user_rounded,
                            backgroundColor:
                                AppTheme.statusAman.withValues(alpha: 0.92),
                            foregroundColor: Colors.white,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 2. Badan Kartu Ringkas & Visual
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    school.namaSekolah,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: colorScheme.onSurface,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),

                  // 1 baris singkat alamat/kecamatan + ZonasiBadge jarak
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Icon(
                        Icons.place_outlined,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          locationLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 190),
                        child: ZonasiBadge(
                          jarakMeter: jarakMeter,
                          compact: true,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  const SizedBox(height: 10),

                  // Baris metrik ringkas (Kuota, Passing Grade, + pill rating mini jika ada) + tombol Bandingkan
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _CompactMetricItem(
                                    label: 'Kuota',
                                    value: '${school.totalKuota}',
                                    unit: 'kursi',
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 26,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  color: colorScheme.outlineVariant,
                                ),
                                Expanded(
                                  child: _CompactMetricItem(
                                    label: 'Passing Grade',
                                    value: school.passingGrade > 0
                                        ? school.passingGrade.toStringAsFixed(1)
                                        : '—',
                                  ),
                                ),
                              ],
                            ),
                            if (ratingSummary.count > 0) ...<Widget>[
                              const SizedBox(height: 6),
                              _CompactRatingPill(
                                key: Key(
                                  'school_card_rating_${school.idSchool}',
                                ),
                                average: ratingSummary.average,
                                count: ratingSummary.count,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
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

class _CompactRatingPill extends StatelessWidget {
  const _CompactRatingPill({
    super.key,
    required this.average,
    required this.count,
  });

  final double average;
  final int count;

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final Color starColor = reviewStarColor(context);
    final Color bgColor = isDark
        ? AppTheme.darkHighlightAmber.withValues(alpha: 0.14)
        : const Color(0xFFFFFBEB);
    final Color borderColor = isDark
        ? AppTheme.darkHighlightAmber.withValues(alpha: 0.34)
        : const Color(0xFFFDE68A);
    final Color valueColor =
        isDark ? AppTheme.darkHighlightAmber : const Color(0xFF92400E);
    final Color countColor = Theme.of(context).colorScheme.onSurfaceVariant;

    return Semantics(
      label:
          'Rating ${average.toStringAsFixed(1)} dari 5 berdasarkan $count ulasan',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: borderColor, width: 0.9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.star_rounded, size: 12.5, color: starColor),
            const SizedBox(width: 3),
            Text(
              average.toStringAsFixed(1),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: valueColor,
                height: 1.15,
              ),
            ),
            const SizedBox(width: 2.5),
            Text(
              '($count)',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: countColor,
                height: 1.15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactMetricItem extends StatelessWidget {
  const _CompactMetricItem({
    required this.label,
    required this.value,
    this.unit,
  });

  final String label;
  final String value;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: colorScheme.onSurfaceVariant,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                value,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: colorScheme.onSurface,
                  letterSpacing: -0.2,
                  height: 1.15,
                ),
              ),
              if (unit != null) ...<Widget>[
                const SizedBox(width: 3),
                Text(
                  unit!,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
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
                height: 1.15,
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
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    if (isCompared) {
      return FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: colorScheme.secondary,
          foregroundColor: colorScheme.onSecondary,
          minimumSize: const Size(
            AppTheme.minTouchTargetSize,
            AppTheme.minTouchTargetSize,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          textStyle: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        icon: const Icon(Icons.check_rounded, size: 16),
        label: const Text('Dipilih'),
      );
    }

    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor:
            isLimitReached ? colorScheme.onSurfaceVariant : colorScheme.primary,
        side: BorderSide(
          color: isLimitReached ? colorScheme.outline : colorScheme.primary,
          width: 1.2,
        ),
        minimumSize: const Size(
          AppTheme.minTouchTargetSize,
          AppTheme.minTouchTargetSize,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        textStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
      icon: const Icon(Icons.compare_arrows_rounded, size: 16),
      label: const Text('Bandingkan'),
    );
  }
}
