import 'dart:math' as math;
import 'dart:ui';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/external_launcher_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/review_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_page_route.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:ayo_sekolah/presentation/widgets/school_reviews_tab.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Aksi cepat yang tersedia pada menu mengambang [SchoolPeekOverlay].
enum SchoolPeekAction {
  detail,
  compare,
  bookmark,
  maps,
  simulate,
}

bool _readIsBookmarkedSafely(BuildContext context, String schoolId) {
  try {
    return context.read<AuthProvider>().isBookmarked(schoolId);
  } on ProviderNotFoundException {
    return false;
  }
}

bool _readIsComparedSafely(BuildContext context, String schoolId) {
  try {
    return context.read<SchoolProvider>().isSchoolCompared(schoolId);
  } on ProviderNotFoundException {
    return false;
  }
}

({int count, double average}) _readRatingSummarySafely(
  BuildContext context,
  String schoolId,
) {
  try {
    final ReviewProvider provider = context.read<ReviewProvider>();
    return (
      count: provider.reviewCountForSchool(schoolId),
      average: provider.averageRatingForSchool(schoolId),
    );
  } on ProviderNotFoundException {
    return (count: 0, average: 0.0);
  }
}

bool _readIsOnlineSafely(BuildContext context) {
  try {
    return context.read<ConnectivityProvider>().isOnline;
  } on ProviderNotFoundException {
    return true;
  }
}

/// Menampilkan overlay pratinjau cepat (*Peek & Pop Blur* ala WhatsApp iPhone)
/// untuk [school] saat pengguna menekan tahan (`onLongPress`) [SchoolCard].
///
/// Latar belakang di-blur halus menggunakan [BackdropFilter] (`sigmaX/Y: 12`)
/// dengan kartu pratinjau elastis (`Curves.easeOutBack`) dan 5 menu aksi cepat:
/// 1. **Lihat Detail Sekolah**
/// 2. **Bandingkan Sekolah**
/// 3. **Simpan / Hapus Favorit**
/// 4. **Rute Google Maps**
/// 5. **Simulasi Daftar**
Future<SchoolPeekAction?> showSchoolPeekOverlay(
  BuildContext context, {
  required SchoolModel school,
  required double jarakMeter,
  VoidCallback? onOpenDetail,
  VoidCallback? onCompareSchool,
  Future<void> Function()? onToggleBookmark,
  Future<void> Function()? onOpenMaps,
  VoidCallback? onSimulateRegistration,
  ExternalLauncherService launcherService = const ExternalLauncherService(),
  bool enableNetworkTiles = true,
  bool? initialIsBookmarked,
  bool? initialIsCompared,
  ({int count, double average})? initialRatingSummary,
  Duration transitionDuration = const Duration(milliseconds: 240),
}) async {
  final bool isBookmarked =
      initialIsBookmarked ?? _readIsBookmarkedSafely(context, school.idSchool);
  final bool isCompared =
      initialIsCompared ?? _readIsComparedSafely(context, school.idSchool);
  final ({int count, double average}) ratingSummary =
      initialRatingSummary ?? _readRatingSummarySafely(context, school.idSchool);

  final SchoolPeekAction? selectedAction =
      await showGeneralDialog<SchoolPeekAction>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Tutup pratinjau sekolah',
    barrierColor: Colors.transparent,
    transitionDuration: transitionDuration,
    pageBuilder: (
      BuildContext dialogContext,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
    ) {
      return SchoolPeekOverlay(
        school: school,
        jarakMeter: jarakMeter,
        isBookmarked: isBookmarked,
        isCompared: isCompared,
        ratingSummary: ratingSummary,
        onDismiss: () => Navigator.of(dialogContext).maybePop(),
        onSelectAction: (SchoolPeekAction action) {
          HapticFeedback.selectionClick();
          Navigator.of(dialogContext).pop(action);
        },
      );
    },
    transitionBuilder: (
      BuildContext dialogContext,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child,
    ) {
      final bool isDark = AppTheme.isDark(dialogContext);
      final Animation<double> backdropAnim = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      final Animation<double> popAnim = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );

      final double t = backdropAnim.value.clamp(0.0, 1.0);
      final double sigma = 12.0 * t;
      final Color scrimColor = (isDark
              ? const Color(0xFF020617)
              : const Color(0xFF090D16))
          .withValues(alpha: (isDark ? 0.62 : 0.48) * t);
      final double scale = 0.88 + (0.12 * popAnim.value);
      final double offsetY = 18.0 * (1.0 - popAnim.value);

      return Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: BackdropFilter(
                key: const Key('school_peek_backdrop_filter'),
                filter: ImageFilter.blur(
                  sigmaX: sigma,
                  sigmaY: sigma,
                ),
                child: ColoredBox(color: scrimColor),
              ),
            ),
          ),
          Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, offsetY),
              child: Transform.scale(
                scale: scale,
                alignment: Alignment.center,
                child: child,
              ),
            ),
          ),
        ],
      );
    },
  );

  if (selectedAction == null || !context.mounted) {
    return selectedAction;
  }

  switch (selectedAction) {
    case SchoolPeekAction.detail:
      if (onOpenDetail != null) {
        onOpenDetail();
      } else {
        Navigator.of(context).push(
          AppPageRoute<void>(
            builder: (BuildContext _) => SchoolDetailScreen(
              school: school,
              launcherService: launcherService,
              enableNetworkTiles: enableNetworkTiles,
            ),
          ),
        );
      }
      break;
    case SchoolPeekAction.compare:
      if (onCompareSchool != null) {
        onCompareSchool();
      } else {
        _defaultHandleCompare(context, school);
      }
      break;
    case SchoolPeekAction.bookmark:
      if (onToggleBookmark != null) {
        await onToggleBookmark();
      } else {
        await handleToggleSchoolBookmark(context, school);
      }
      break;
    case SchoolPeekAction.maps:
      if (onOpenMaps != null) {
        await onOpenMaps();
      } else {
        await _defaultHandleOpenMaps(
          context,
          school: school,
          launcherService: launcherService,
        );
      }
      break;
    case SchoolPeekAction.simulate:
      onSimulateRegistration?.call();
      break;
  }

  return selectedAction;
}

void _defaultHandleCompare(BuildContext context, SchoolModel school) {
  SchoolProvider? provider;
  try {
    provider = context.read<SchoolProvider>();
  } on ProviderNotFoundException {
    provider = null;
  }
  if (provider == null) return;
  if (provider.isSchoolCompared(school.idSchool)) return;
  final bool added = provider.toggleCompareSchool(school);
  if (!added) {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      const SnackBar(
        content: Text('Maksimal 2 sekolah bisa dibandingkan.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

Future<void> _defaultHandleOpenMaps(
  BuildContext context, {
  required SchoolModel school,
  required ExternalLauncherService launcherService,
}) async {
  if (!_readIsOnlineSafely(context)) {
    await showOfflineWarning(
      context,
      actionName: 'Rute Google Maps',
    );
    return;
  }

  final ExternalLaunchResult result =
      await launcherService.openGoogleMapsDirections(
    latitude: school.latitude,
    longitude: school.longitude,
    label: school.namaSekolah,
    kabupaten: school.kabupaten,
  );
  if (!context.mounted || result.success) return;

  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
  messenger?.hideCurrentSnackBar();
  messenger?.showSnackBar(
    SnackBar(
      content: Text(result.message),
      backgroundColor: AppTheme.adaptiveError(context),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Konten dialog *Peek & Pop Blur* yang menampilkan kartu pratinjau sekolah di
/// tengah layar disertai menu 5 aksi cepat mengambang di bawahnya.
class SchoolPeekOverlay extends StatelessWidget {
  const SchoolPeekOverlay({
    super.key,
    required this.school,
    required this.jarakMeter,
    required this.isBookmarked,
    required this.isCompared,
    required this.ratingSummary,
    required this.onDismiss,
    required this.onSelectAction,
  });

  final SchoolModel school;
  final double jarakMeter;
  final bool isBookmarked;
  final bool isCompared;
  final ({int count, double average}) ratingSummary;
  final VoidCallback onDismiss;
  final ValueChanged<SchoolPeekAction> onSelectAction;

  Color _jenjangColor(String jenjang) {
    switch (jenjang.trim().toUpperCase()) {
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

  @override
  Widget build(BuildContext context) {
    final Size screenSize = MediaQuery.sizeOf(context);
    final double maxContentWidth =
        math.min(392.0, math.max(260.0, screenSize.width - 36.0));
    final double photoHeight = screenSize.height < 680 ? 128.0 : 156.0;

    return Semantics(
      namesRoute: true,
      label: 'Pratinjau cepat ${school.namaSekolah}',
      child: Material(
        key: const Key('school_peek_overlay'),
        type: MaterialType.transparency,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            // Ketuk area blur di luar kartu untuk menutup overlay.
            Positioned.fill(
              child: GestureDetector(
                key: const Key('school_peek_backdrop'),
                behavior: HitTestBehavior.opaque,
                onTap: onDismiss,
                child: const SizedBox.expand(),
              ),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxContentWidth),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _SchoolPeekPreviewCard(
                          school: school,
                          jarakMeter: jarakMeter,
                          photoHeight: photoHeight,
                          jenjangColor: _jenjangColor(school.jenjang),
                          ratingSummary: ratingSummary,
                          onTap: () => onSelectAction(SchoolPeekAction.detail),
                        ),
                        const SizedBox(height: 12),
                        _SchoolPeekActionMenu(
                          isBookmarked: isBookmarked,
                          isCompared: isCompared,
                          onSelectAction: onSelectAction,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SchoolPeekPreviewCard extends StatelessWidget {
  const _SchoolPeekPreviewCard({
    required this.school,
    required this.jarakMeter,
    required this.photoHeight,
    required this.jenjangColor,
    required this.ratingSummary,
    required this.onTap,
  });

  final SchoolModel school;
  final double jarakMeter;
  final double photoHeight;
  final Color jenjangColor;
  final ({int count, double average}) ratingSummary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);
    final bool hasPhoto = school.fotoUtama.trim().isNotEmpty;
    final bool isPhotoVerified = school.isPhotoVerified ||
        SchoolModel.isCloudinaryPhotoUrl(school.fotoUtama);
    final String regionBadge = LampungRegions.shortLabel(school.kabupaten);
    final String formattedDistance = HaversineCalculator.formatJarak(jarakMeter);
    final String addressLine = school.alamatPosko.trim().isNotEmpty
        ? school.alamatPosko.trim()
        : (school.kecamatan.trim().isNotEmpty
            ? 'Kec. ${school.kecamatan}, ${school.kabupaten}'
            : school.kabupaten);

    return Container(
      key: const Key('school_peek_card'),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF111827) : Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0.72),
          width: 1.1,
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x52020617),
            blurRadius: 30,
            spreadRadius: 1,
            offset: Offset(0, 14),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                height: photoHeight,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    SchoolPhotoView(
                      imageUrl: school.fotoUtama,
                      width: double.infinity,
                      height: photoHeight,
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
                                  Colors.black.withValues(alpha: 0.28),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.64),
                                ]
                              : <Color>[
                                  Colors.black.withValues(alpha: 0.06),
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.16),
                                ],
                          stops: const <double>[0.0, 0.45, 1.0],
                        ),
                      ),
                    ),
                    Positioned(
                      top: 10,
                      left: 12,
                      right: 12,
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          _PeekPill(
                            label: school.jenjang,
                            backgroundColor: jenjangColor,
                            foregroundColor: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                          _PeekPill(
                            label: 'Akreditasi ${school.akreditasi}',
                            icon: Icons.verified_rounded,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.94),
                            foregroundColor: AppTheme.primaryDark,
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      left: 12,
                      right: 12,
                      bottom: 10,
                      child: Row(
                        children: <Widget>[
                          Flexible(
                            child: _PeekPill(
                              label: regionBadge,
                              icon: Icons.location_on_rounded,
                              backgroundColor: const Color(0xFF0F172A)
                                  .withValues(alpha: 0.72),
                              foregroundColor: Colors.white,
                            ),
                          ),
                          if (isPhotoVerified) ...<Widget>[
                            const SizedBox(width: 6),
                            _PeekPill(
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
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 13, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      school.namaSekolah,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onSurface,
                        height: 1.24,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.place_outlined,
                          size: 14.5,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            addressLine,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 7,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        ZonasiBadge(
                          jarakMeter: jarakMeter,
                          compact: true,
                        ),
                        _PeekMetaChip(
                          icon: Icons.groups_2_rounded,
                          label: '${school.totalKuota} kursi',
                          iconColor: colorScheme.primary,
                        ),
                        if (ratingSummary.count > 0)
                          _PeekMetaChip(
                            key: const Key('school_peek_rating_chip'),
                            icon: Icons.star_rounded,
                            label:
                                '${ratingSummary.average.toStringAsFixed(1)} (${ratingSummary.count})',
                            iconColor: reviewStarColor(context),
                            backgroundColor: isDark
                                ? AppTheme.darkHighlightAmber
                                    .withValues(alpha: 0.16)
                                : const Color(0xFFFFFBEB),
                            borderColor: isDark
                                ? AppTheme.darkHighlightAmber
                                    .withValues(alpha: 0.36)
                                : const Color(0xFFFDE68A),
                          )
                        else
                          _PeekMetaChip(
                            icon: Icons.straighten_rounded,
                            label: formattedDistance,
                            iconColor: colorScheme.secondary,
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

class _SchoolPeekActionMenu extends StatelessWidget {
  const _SchoolPeekActionMenu({
    required this.isBookmarked,
    required this.isCompared,
    required this.onSelectAction,
  });

  final bool isBookmarked;
  final bool isCompared;
  final ValueChanged<SchoolPeekAction> onSelectAction;

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color surfaceColor = isDark
        ? const Color(0xFF182234).withValues(alpha: 0.94)
        : Colors.white.withValues(alpha: 0.94);
    final Color dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFF0F172A).withValues(alpha: 0.08);

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: Container(
        key: const Key('school_peek_actions_menu'),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : Colors.white.withValues(alpha: 0.8),
            width: 1,
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x40020617),
              blurRadius: 24,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _PeekActionTile(
                key: const Key('school_peek_action_detail'),
                label: 'Lihat Detail Sekolah',
                icon: Icons.open_in_new_rounded,
                iconColor: colorScheme.primary,
                onTap: () => onSelectAction(SchoolPeekAction.detail),
              ),
              Divider(height: 1, thickness: 0.8, color: dividerColor),
              _PeekActionTile(
                key: const Key('school_peek_action_compare'),
                label: isCompared
                    ? 'Bandingkan Sekolah (Dipilih)'
                    : 'Bandingkan Sekolah',
                icon: isCompared
                    ? Icons.check_circle_outline_rounded
                    : Icons.compare_arrows_rounded,
                iconColor: colorScheme.secondary,
                onTap: () => onSelectAction(SchoolPeekAction.compare),
              ),
              Divider(height: 1, thickness: 0.8, color: dividerColor),
              _PeekActionTile(
                key: const Key('school_peek_action_bookmark'),
                label: isBookmarked ? 'Hapus Favorit' : 'Simpan Favorit',
                icon: isBookmarked
                    ? Icons.bookmark_remove_rounded
                    : Icons.bookmark_add_outlined,
                iconColor: isBookmarked
                    ? AppTheme.adaptiveError(context)
                    : const Color(0xFFD97706),
                labelColor:
                    isBookmarked ? AppTheme.adaptiveError(context) : null,
                onTap: () => onSelectAction(SchoolPeekAction.bookmark),
              ),
              Divider(height: 1, thickness: 0.8, color: dividerColor),
              _PeekActionTile(
                key: const Key('school_peek_action_maps'),
                label: 'Rute Google Maps',
                icon: Icons.directions_rounded,
                iconColor: const Color(0xFF0284C7),
                onTap: () => onSelectAction(SchoolPeekAction.maps),
              ),
              Divider(height: 1, thickness: 0.8, color: dividerColor),
              _PeekActionTile(
                key: const Key('school_peek_action_simulate'),
                label: 'Simulasi Daftar',
                icon: Icons.assignment_turned_in_outlined,
                iconColor: const Color(0xFF059669),
                onTap: () => onSelectAction(SchoolPeekAction.simulate),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeekActionTile extends StatelessWidget {
  const _PeekActionTile({
    super.key,
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
    this.labelColor,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final Color? labelColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppTheme.minTouchTargetSize,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: labelColor ?? colorScheme.onSurface,
                    height: 1.2,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(icon, size: 20, color: iconColor),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeekPill extends StatelessWidget {
  const _PeekPill({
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

class _PeekMetaChip extends StatelessWidget {
  const _PeekMetaChip({
    super.key,
    required this.icon,
    required this.label,
    required this.iconColor,
    this.backgroundColor,
    this.borderColor,
  });

  final IconData icon;
  final String label;
  final Color iconColor;
  final Color? backgroundColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor ?? AppTheme.adaptiveSubtleSurface(context),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: borderColor ?? colorScheme.outlineVariant,
          width: 0.9,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 13, color: iconColor),
          const SizedBox(width: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
              height: 1.15,
            ),
          ),
        ],
      ),
    );
  }
}
