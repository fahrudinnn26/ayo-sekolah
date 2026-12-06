import 'dart:ui' show ImageFilter;

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:ayo_sekolah/presentation/widgets/school_reviews_tab.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Kartu informasi sekolah bergaya editorial (Airbnb / Traveloka):
/// - **Foto besar 16:10** bersih dengan sudut membulat `18px`, maksimal **1 pil
///   kaca transparan** (*frosted pill*) status jarak di pojok kiri atas dan
///   tombol **Bookmark** bulat transparan di pojok kanan atas.
/// - **Isi kartu lega (padding 15px)** dalam 3 baris tipografi tenang bebas
///   tumpukan pil berwarna:
///   1. Nama sekolah tegas + rating mini bersih (`★ 4.8 (N)`) bila ada ulasan.
///   2. Satu baris metadata dipisah titik tengah (`SMA • Akreditasi A • Kota ...`).
///   3. Jarak & total daya tampung (angka *tabular*), tombol **Bandingkan**
///      ringkas, dan panah halus di kanan.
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

  static const double cardRadius = 18.0;
  static const double photoAspectRatio = 16 / 10;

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
    final String formattedDistance =
        HaversineCalculator.formatJarak(jarakMeter);
    final String metadataLine =
        '${school.jenjang} • Akreditasi ${school.akreditasi} • ${school.kabupaten}';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(cardRadius),
        border: Border.all(
          color: isCompared
              ? colorScheme.primary
              : AppTheme.adaptiveBorder(context),
          width: isCompared ? 1.5 : 1,
        ),
        boxShadow: isDark ? const <BoxShadow>[] : AppTheme.softCardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // 1. Foto Besar 16:10 Bersih (maks. 1 frosted pill + 1 bookmark)
              AspectRatio(
                aspectRatio: photoAspectRatio,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    SchoolPhotoView(
                      imageUrl: school.fotoUtama,
                      heroTag: heroTag,
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      showFallbackLabel: !hasPhoto,
                    ),
                    // Vignette sangat halus hanya di tepi atas agar pil kaca seimbang
                    if (hasPhoto)
                      IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[
                                Colors.black.withValues(alpha: 0.18),
                                Colors.transparent,
                              ],
                              stops: const <double>[0.0, 0.36],
                            ),
                          ),
                        ),
                      ),
                    // Pojok kiri atas: 1 frosted pill status jarak
                    Positioned(
                      top: 12,
                      left: 12,
                      right: 60,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: ZonasiBadge(
                          jarakMeter: jarakMeter,
                          showDistance: false,
                          compact: true,
                          frosted: true,
                        ),
                      ),
                    ),
                    // Pojok kanan atas: Bookmark bulat kaca transparan (>= 48dp tap)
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
                        icon: ClipOval(
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0A0E17)
                                        .withValues(alpha: 0.68)
                                    : Colors.white.withValues(alpha: 0.86),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDark
                                      ? Colors.white.withValues(alpha: 0.14)
                                      : Colors.white.withValues(alpha: 0.78),
                                  width: 0.9,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                isBookmarked
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                size: 19,
                                color: isBookmarked
                                    ? colorScheme.primary
                                    : colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Isi Kartu Minimalis & Lega (3 baris editorial)
              Padding(
                padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Baris 1: Nama Sekolah tegas + rating mini bersih di kanan
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            school.namaSekolah,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                              color: colorScheme.onSurface,
                              height: 1.24,
                            ),
                          ),
                        ),
                        if (ratingSummary.count > 0) ...<Widget>[
                          const SizedBox(width: 10),
                          Padding(
                            padding: const EdgeInsets.only(top: 1),
                            child: _EditorialRatingSummary(
                              key: Key(
                                'school_card_rating_${school.idSchool}',
                              ),
                              average: ratingSummary.average,
                              count: ratingSummary.count,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),

                    // Baris 2: 1 baris metadata bersih dipisah titik tengah
                    Text(
                      metadataLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: AppTheme.adaptiveBorder(context)
                          .withValues(alpha: isDark ? 0.85 : 0.75),
                    ),
                    const SizedBox(height: 10),

                    // Baris 3: Jarak & daya tampung tabular + Bandingkan + panah halus
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 14.5,
                                  color: colorScheme.primary,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  formattedDistance,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: colorScheme.onSurface,
                                    letterSpacing: -0.15,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  child: Text(
                                    '•',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colorScheme.outline,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${school.totalKuota} kursi',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: colorScheme.onSurfaceVariant,
                                    letterSpacing: -0.1,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _CompareToggleButton(
                          isCompared: isCompared,
                          isLimitReached: isCompareFull && !isCompared,
                          onPressed: () => _handleToggleCompare(context),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.75),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorialRatingSummary extends StatelessWidget {
  const _EditorialRatingSummary({
    super.key,
    required this.average,
    required this.count,
  });

  final double average;
  final int count;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color starColor = reviewStarColor(context);

    return Semantics(
      label:
          'Rating ${average.toStringAsFixed(1)} dari 5 berdasarkan $count ulasan',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.star_rounded, size: 15, color: starColor),
          const SizedBox(width: 2.5),
          Text(
            average.toStringAsFixed(1),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
              letterSpacing: -0.1,
              height: 1.2,
              fontFeatures: AppTheme.tabularFigures,
            ),
          ),
          const SizedBox(width: 2.5),
          Text(
            '($count)',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: colorScheme.onSurfaceVariant,
              height: 1.2,
              fontFeatures: AppTheme.tabularFigures,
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
    final bool isDark = AppTheme.isDark(context);

    if (isCompared) {
      return FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: isDark
              ? AppTheme.darkPrimaryEmerald
              : AppTheme.primaryEmeraldAccent,
          foregroundColor: isDark ? AppTheme.darkOnPrimary : Colors.white,
          elevation: 0,
          visualDensity: VisualDensity.compact,
          tapTargetSize: MaterialTapTargetSize.padded,
          minimumSize: const Size(0, 34),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
          textStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
          ),
        ),
        icon: const Icon(Icons.check_rounded, size: 14),
        label: const Text('Dipilih'),
      );
    }

    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: isLimitReached
            ? colorScheme.onSurfaceVariant
            : colorScheme.onSurface,
        side: BorderSide(
          color: AppTheme.adaptiveBorder(context),
          width: 1,
        ),
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.padded,
        minimumSize: const Size(0, 34),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
        textStyle: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
        ),
      ),
      child: const Text('Bandingkan'),
    );
  }
}
