import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/external_launcher_service.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_page_route.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Menampilkan *Modal Bottom Sheet* pratinjau ringkas sekolah saat marker pin
/// pada peta radar zonasi diketuk.
Future<void> showSchoolMapPreviewSheet(
  BuildContext context, {
  required SchoolModel school,
  required double jarakMeter,
  VoidCallback? onOpenDetail,
  ExternalLauncherService launcherService = const ExternalLauncherService(),
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).cardColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext sheetContext) {
      return SchoolMapPreviewSheet(
        school: school,
        jarakMeter: jarakMeter,
        launcherService: launcherService,
        onOpenDetail: () {
          Navigator.of(sheetContext).pop();
          if (onOpenDetail != null) {
            onOpenDetail();
          } else {
            Navigator.of(context).push(
              AppPageRoute<void>(
                builder: (BuildContext routeContext) =>
                    SchoolDetailScreen(school: school),
              ),
            );
          }
        },
      );
    },
  );
}

/// Konten *Modal Bottom Sheet* pratinjau sekolah pada mode Peta Radar Zonasi.
///
/// Menampilkan:
/// - *Thumbnail* foto gedung sekolah (`SchoolPhotoView`).
/// - Nama sekolah serta badge jenjang, akreditasi, dan kabupaten/kota.
/// - Jarak Haversine + `ZonasiBadge` dan total kuota kursi.
/// - Dua tombol aksi utama: **"Detail Sekolah"** dan **"Rute Google Maps"**
///   (dilengkapi proteksi cek offline melalui [ConnectivityProvider]).
class SchoolMapPreviewSheet extends StatefulWidget {
  const SchoolMapPreviewSheet({
    super.key,
    required this.school,
    required this.jarakMeter,
    this.onOpenDetail,
    this.launcherService = const ExternalLauncherService(),
  });

  final SchoolModel school;
  final double jarakMeter;
  final VoidCallback? onOpenDetail;
  final ExternalLauncherService launcherService;

  @override
  State<SchoolMapPreviewSheet> createState() => _SchoolMapPreviewSheetState();
}

class _SchoolMapPreviewSheetState extends State<SchoolMapPreviewSheet> {
  bool _isLaunchingDirections = false;

  bool _readIsOnline(BuildContext context) {
    try {
      return context.read<ConnectivityProvider>().isOnline;
    } on ProviderNotFoundException {
      return true;
    }
  }

  Future<void> _handleOpenDirections() async {
    if (_isLaunchingDirections) return;

    if (!_readIsOnline(context)) {
      await showOfflineWarning(
        context,
        actionName: 'Rute Google Maps',
      );
      return;
    }

    setState(() => _isLaunchingDirections = true);
    final ExternalLaunchResult result =
        await widget.launcherService.openGoogleMapsDirections(
      latitude: widget.school.latitude,
      longitude: widget.school.longitude,
      label: widget.school.namaSekolah,
      kabupaten: widget.school.kabupaten,
    );

    if (!mounted) return;
    setState(() => _isLaunchingDirections = false);

    if (!result.success) {
      final ScaffoldMessengerState? messenger =
          ScaffoldMessenger.maybeOf(context);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(result.message),
          backgroundColor: AppTheme.statusBerisiko,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _handleOpenDetail() {
    if (widget.onOpenDetail != null) {
      widget.onOpenDetail!();
      return;
    }
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (BuildContext routeContext) =>
            SchoolDetailScreen(school: widget.school),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final SchoolModel school = widget.school;
    final String formattedDistance =
        HaversineCalculator.formatJarak(widget.jarakMeter);
    final bool isPhotoVerified = school.isPhotoVerified ||
        SchoolModel.isCloudinaryPhotoUrl(school.fotoUtama);

    return SafeArea(
      key: const Key('school_map_preview_sheet'),
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Stack(
                  children: <Widget>[
                    SchoolPhotoView(
                      imageUrl: school.fotoUtama,
                      width: 96,
                      height: 96,
                      borderRadius: BorderRadius.circular(14),
                      fit: BoxFit.cover,
                      showFallbackLabel: false,
                    ),
                    if (isPhotoVerified)
                      Positioned(
                        right: 6,
                        bottom: 6,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: const BoxDecoration(
                            color: AppTheme.statusAman,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.verified_rounded,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 6,
                        runSpacing: 5,
                        children: <Widget>[
                          _PreviewTag(
                            label: school.jenjang,
                            backgroundColor: colorScheme.primaryContainer,
                            foregroundColor: colorScheme.onPrimaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                          _PreviewTag(
                            label: 'Akreditasi ${school.akreditasi}',
                            icon: Icons.verified_rounded,
                            backgroundColor: AppTheme.adaptiveInfoBg(context),
                            foregroundColor: AppTheme.adaptiveInfo(context),
                          ),
                          _PreviewTag(
                            label: LampungRegions.shortLabel(school.kabupaten),
                            icon: Icons.location_city_rounded,
                            backgroundColor:
                                AppTheme.adaptiveSubtleSurface(context),
                            foregroundColor: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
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
                      const SizedBox(height: 4),
                      Text(
                        school.alamatPosko,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.adaptiveSubtleSurface(context),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  ZonasiBadge(
                    jarakMeter: widget.jarakMeter,
                    compact: true,
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.groups_2_outlined,
                        size: 16,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Kuota: ${school.totalKuota} kursi',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurface,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Jarak garis lurus Haversine: $formattedDistance '
              '(${widget.jarakMeter.round()} m)',
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: <Widget>[
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('map_preview_detail_button'),
                    onPressed: _handleOpenDetail,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, AppTheme.minTouchTargetSize),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    icon: const Icon(Icons.info_outline_rounded, size: 17),
                    label: const Text(
                      'Detail Sekolah',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('map_preview_directions_button'),
                    onPressed:
                        _isLaunchingDirections ? null : _handleOpenDirections,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.adaptiveSecondaryText(context),
                      side: BorderSide(
                        color: colorScheme.secondary,
                        width: 1.35,
                      ),
                      minimumSize: const Size(0, AppTheme.minTouchTargetSize),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 12,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    icon: _isLaunchingDirections
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.secondary,
                            ),
                          )
                        : const Icon(Icons.directions_rounded, size: 17),
                    label: const Text(
                      'Rute Google Maps',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PreviewTag extends StatelessWidget {
  const _PreviewTag({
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 12, color: foregroundColor),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: fontWeight,
              color: foregroundColor,
            ),
          ),
        ],
      ),
    );
  }
}
