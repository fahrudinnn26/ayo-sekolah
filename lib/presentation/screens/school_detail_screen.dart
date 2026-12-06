import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/constants/map_tile_constants.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/registration_draft_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/external_launcher_service.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/review_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/photo_gallery_viewer.dart';
import 'package:ayo_sekolah/presentation/screens/tracking_sandbox_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:ayo_sekolah/presentation/widgets/school_reviews_tab.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_map_widget.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Layar 2 — Detail Profil Sekolah.
///
/// Menampilkan *hero header* foto gedung sekolah (ketuk ke [PhotoGalleryViewer]),
/// identitas & `ZonasiBadge`, **Strip 3 Metrik Cepat** (`Jarak`, `Passing Grade`,
/// `Total Kuota`), **4 Tab Ringkas** (*Ringkasan*, *Kuota*, *Fasilitas*,
/// *Ulasan*), serta **Sticky Bottom Action Bar** (`Simulasi Daftar`, `Chat WA`
/// aman, dan `Portal PPDB`).
class SchoolDetailScreen extends StatefulWidget {
  const SchoolDetailScreen({
    super.key,
    required this.school,
    this.onStartSandboxSimulation,
    this.launcherService = const ExternalLauncherService(),
    this.enableNetworkTiles = true,
    this.heroTag,
  });

  /// Tag Hero foto gedung yang diteruskan dari `SchoolCard` (opsional).
  final String? heroTag;

  final SchoolModel school;

  /// Callback opsional untuk berpindah ke tab PPDB Sandbox setelah menutup
  /// halaman detail.
  final ValueChanged<SchoolModel>? onStartSandboxSimulation;

  final ExternalLauncherService launcherService;

  /// Mengaktifkan pemuatan ubin peta jaringan pada mini-map dan peta penuh.
  ///
  /// Setel ke `false` pada `flutter test` agar tidak memicu request HTTP nyata.
  final bool enableNetworkTiles;

  @override
  State<SchoolDetailScreen> createState() => _SchoolDetailScreenState();
}

class _SchoolDetailScreenState extends State<SchoolDetailScreen> {
  int _selectedTabIndex = 0;
  MapLayerType? _selectedMapLayer;
  bool _isLaunchingWa = false;
  bool _isLaunchingPortal = false;
  bool _isLaunchingDirections = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        final ReviewProvider reviewProvider = context.read<ReviewProvider>();
        if (!reviewProvider.hasLoadedOnce && !reviewProvider.isLoading) {
          unawaited(reviewProvider.loadReviews());
        }
      } on ProviderNotFoundException {
        // Aman bila SchoolDetailScreen diuji terpisah tanpa ReviewProvider.
      }
    });
  }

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
      _showSnackBar(result.message, isError: true);
    }
  }

  Future<void> _handleOpenWebsite() async {
    final ExternalLaunchResult result = await widget.launcherService
        .openSchoolWebsiteOrPortal(widget.school);
    if (!mounted) return;
    if (!result.success) {
      _showSnackBar(result.message, isError: true);
    }
  }

  void _openFullScreenMap(
    SchoolProvider schoolProvider,
    double distanceMeters,
  ) {
    ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext routeContext) => SchoolLocationFullMapScreen(
          school: widget.school,
          userLat: schoolProvider.currentLocation.latitude,
          userLng: schoolProvider.currentLocation.longitude,
          distanceMeters: distanceMeters,
          initialLayer: _selectedMapLayer,
          launcherService: widget.launcherService,
          enableNetworkTiles: widget.enableNetworkTiles,
        ),
      ),
    );
  }

  Future<void> _handleOpenWhatsApp() async {
    if (_isLaunchingWa) return;

    final String templateMessage =
        widget.launcherService.buildSchoolCommitteeMessage(widget.school);
    final bool hasVerifiedWa =
        widget.launcherService.hasVerifiedWhatsAppNumber(widget.school);
    final bool hasOfficialLink =
        widget.school.websiteResmi.trim().isNotEmpty ||
            widget.school.urlPortalPpdb.trim().isNotEmpty;

    final String? action = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        final ThemeData theme = Theme.of(dialogContext);

        return AlertDialog(
          titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
          title: Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.statusInfoBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  size: 20,
                  color: AppTheme.statusInfo,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  hasVerifiedWa
                      ? 'Kirim Pesan WhatsApp'
                      : 'Hubungi Pihak Sekolah',
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                tooltip: 'Tutup dialog',
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  hasVerifiedWa
                      ? 'WhatsApp akan dibuka dengan pesan siap kirim. '
                          'Anda bisa memilih kontak tujuan sendiri.'
                      : 'Nomor WhatsApp resmi ${widget.school.namaSekolah} '
                          'belum tersedia. Anda bisa salin pesan, buka WhatsApp '
                          'manual, atau kunjungi situs resmi.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.adaptiveSubtleSurface(dialogContext),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Contoh Pesan:',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppTheme.adaptivePrimaryText(dialogContext),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        templateMessage,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            if (hasOfficialLink)
              TextButton.icon(
                key: const Key('wa_pilot_portal_button'),
                onPressed: () => Navigator.of(dialogContext).pop('open_portal'),
                icon: const Icon(Icons.public_rounded, size: 18),
                label: Text(
                  widget.school.websiteResmi.trim().isNotEmpty
                      ? 'Situs Resmi'
                      : 'Portal Resmi',
                ),
              ),
            OutlinedButton.icon(
              key: const Key('wa_pilot_copy_button'),
              onPressed: () => Navigator.of(dialogContext).pop('copy'),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Salin Pesan'),
            ),
            FilledButton.icon(
              key: const Key('wa_pilot_open_button'),
              onPressed: () => Navigator.of(dialogContext).pop('open_wa'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.secondaryGreen,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.chat_rounded, size: 18),
              label: const Text('Buka WhatsApp'),
            ),
          ],
        );
      },
    );

    if (!mounted || action == null) return;

    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: templateMessage));
      if (!mounted) return;
      _showSnackBar('Pesan WhatsApp berhasil disalin.');
      return;
    }

    if (action == 'open_portal') {
      await _handleOpenWebsite();
      return;
    }

    if (action == 'open_wa') {
      setState(() => _isLaunchingWa = true);

      final ExternalLaunchResult result = await widget.launcherService
          .openSchoolCommitteePilotWhatsApp(
        widget.school,
        customMessage: templateMessage,
      );

      if (!mounted) return;
      setState(() => _isLaunchingWa = false);

      if (!result.success) {
        _showSnackBar(result.message, isError: true);
      }
    }
  }

  Future<void> _handleOpenPortal() async {
    if (_isLaunchingPortal) return;
    setState(() => _isLaunchingPortal = true);

    final ExternalLaunchResult result =
        await widget.launcherService.openSchoolPortal(widget.school);

    if (!mounted) return;
    setState(() => _isLaunchingPortal = false);

    if (!result.success) {
      _showSnackBar(result.message, isError: true);
    }
  }

  Future<void> _handleStartSandboxSimulation() async {
    if (widget.onStartSandboxSimulation != null) {
      Navigator.of(context).pop();
      widget.onStartSandboxSimulation!(widget.school);
      return;
    }

    final RegistrationDraftModel? savedDraft = await showSandboxDraftFormSheet(
      context,
      preselectedSchool: widget.school,
    );
    if (!mounted || savedDraft == null) return;

    _showSnackBar(
      'Draf simulasi ${savedDraft.namaSekolah} tersimpan.',
    );
  }

  void _handleToggleCompare(SchoolProvider provider) {
    final bool wasCompared = provider.isSchoolCompared(widget.school.idSchool);
    final bool changed = provider.toggleCompareSchool(widget.school);

    if (!changed) {
      _showSnackBar(
        'Maksimal 2 sekolah bisa dibandingkan.',
        isError: true,
      );
      return;
    }

    _showSnackBar(
      wasCompared
          ? '${widget.school.namaSekolah} dihapus dari perbandingan.'
          : '${widget.school.namaSekolah} ditambahkan untuk dibandingkan '
              '(${provider.comparedCount}/${SchoolProvider.maxCompareSchools}).',
    );
  }

  void _openGalleryViewer(
    List<FacilityDocModel> photos, {
    int initialIndex = 0,
  }) {
    if (photos.isEmpty) return;
    final bool isVerified = widget.school.isPhotoVerified ||
        SchoolModel.isCloudinaryPhotoUrl(widget.school.fotoUtama);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => PhotoGalleryViewer(
          photos: photos,
          initialIndex: initialIndex,
          schoolName: widget.school.namaSekolah,
          isSchoolPhotoVerified: isVerified,
        ),
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.statusBerisiko : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Color _jenjangColor(String jenjang) {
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

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final SchoolProvider schoolProvider = context.watch<SchoolProvider>();
    final MapLayerType defaultMapLayer =
        ZonasiMapWidget.watchDefaultMapLayer(context);
    final SchoolModel school = widget.school;
    final double distanceMeters = schoolProvider.getDistanceMeters(school);
    final String formattedDistance =
        HaversineCalculator.formatJarak(distanceMeters);
    final bool isCompared = schoolProvider.isSchoolCompared(school.idSchool);
    final bool isBookmarked = watchIsSchoolBookmarked(context, school.idSchool);
    final ({int count, double average}) ratingSummary =
        watchSchoolRatingSummary(context, school.idSchool);
    final bool isPhotoVerified = school.isPhotoVerified ||
        SchoolModel.isCloudinaryPhotoUrl(school.fotoUtama);
    final List<FacilityDocModel> galleryPhotos =
        PhotoGalleryViewer.buildSchoolGallery(school);

    return Scaffold(
      key: const Key('school_detail_screen'),
      backgroundColor: theme.scaffoldBackgroundColor,
      bottomNavigationBar: _StickyDetailActionBar(
        isLaunchingWa: _isLaunchingWa,
        isLaunchingPortal: _isLaunchingPortal,
        onSimulate: _handleStartSandboxSimulation,
        onOpenWhatsApp: _handleOpenWhatsApp,
        onOpenPortal: _handleOpenPortal,
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: <Widget>[
          // 1. Hero Header Foto Gedung + Parallax & Zoom Halus saat ditarik
          SliverAppBar(
            expandedHeight: 260,
            pinned: true,
            stretch: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            surfaceTintColor: Colors.transparent,
            backgroundColor: theme.cardColor,
            leadingWidth: 56,
            leading: Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Center(
                child: _HeroCircleIconButton(
                  tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                  icon: Icons.arrow_back_rounded,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
              ),
            ),
            actions: <Widget>[
              _HeroCircleIconButton(
                key: const Key('school_detail_bookmark_button'),
                tooltip: isBookmarked
                    ? 'Hapus dari daftar simpan'
                    : 'Simpan sekolah',
                icon: isBookmarked
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
                iconColor: isBookmarked
                    ? colorScheme.primary
                    : colorScheme.onSurface,
                onPressed: () => handleToggleSchoolBookmark(context, school),
              ),
              _HeroCircleIconButton(
                key: const Key('school_detail_compare_button'),
                tooltip: isCompared
                    ? 'Hapus dari perbandingan'
                    : 'Tambahkan untuk dibandingkan',
                icon: isCompared
                    ? Icons.compare_arrows_rounded
                    : Icons.add_chart_rounded,
                iconColor: isCompared
                    ? colorScheme.primary
                    : colorScheme.onSurface,
                onPressed: () => _handleToggleCompare(schoolProvider),
              ),
              const SizedBox(width: 6),
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              stretchModes: const <StretchMode>[
                StretchMode.zoomBackground,
              ],
              background: _SchoolHeroPhotoHeader(
                school: school,
                heroTag: widget.heroTag,
                isPhotoVerified: isPhotoVerified,
                photoCount: galleryPhotos.length,
                onTap: galleryPhotos.isNotEmpty
                    ? () => _openGalleryViewer(galleryPhotos, initialIndex: 0)
                    : null,
              ),
            ),
          ),

          // 2. Identitas Sekolah, Strip 3 Metrik Cepat, & 4 Segmented Tab
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  // Lencana Jenjang / Status / Akreditasi / Kabupaten (soft-tinted)
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      _InfoPill(
                        label: school.jenjang,
                        backgroundColor: _jenjangColor(school.jenjang)
                            .withValues(alpha: AppTheme.isDark(context) ? 0.2 : 0.12),
                        foregroundColor: AppTheme.isDark(context)
                            ? (Color.lerp(
                                  _jenjangColor(school.jenjang),
                                  Colors.white,
                                  0.35,
                                ) ??
                                _jenjangColor(school.jenjang))
                            : _jenjangColor(school.jenjang),
                        fontWeight: FontWeight.w700,
                      ),
                      _InfoPill(
                        label: school.status,
                        backgroundColor: AppTheme.adaptiveElevated(context),
                        foregroundColor: colorScheme.onSurfaceVariant,
                      ),
                      _InfoPill(
                        label: 'Akreditasi ${school.akreditasi}',
                        icon: Icons.verified_rounded,
                        backgroundColor: AppTheme.adaptiveInfoBg(context)
                            .withValues(alpha: AppTheme.isDark(context) ? 0.9 : 0.7),
                        foregroundColor: AppTheme.adaptiveInfo(context),
                      ),
                      _InfoPill(
                        label: LampungRegions.shortLabel(school.kabupaten),
                        icon: Icons.location_city_rounded,
                        backgroundColor: AppTheme.adaptiveElevated(context),
                        foregroundColor: colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Judul Sekolah
                  Text(
                    school.namaSekolah,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      height: 1.22,
                    ),
                  ),
                  const SizedBox(height: 10),

                  // ZonasiBadge + acuan lokasi singkat + ringkasan bintang jika ada ulasan
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      ZonasiBadge(jarakMeter: distanceMeters),
                      if (school.kecamatan.trim().isNotEmpty)
                        Text(
                          'Kec. ${school.kecamatan}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      if (ratingSummary.count > 0)
                        _DetailHeaderRatingPill(
                          key: const Key('school_detail_header_rating_badge'),
                          average: ratingSummary.average,
                          count: ratingSummary.count,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            if (_selectedTabIndex != 3) {
                              setState(() => _selectedTabIndex = 3);
                            }
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Strip 3 Metrik Cepat (Jarak | Passing Grade | Total Kuota)
                  _QuickMetricsStrip(
                    key: const Key('school_detail_metrics_strip'),
                    distanceText: formattedDistance,
                    passingGradeText: school.passingGrade > 0
                        ? school.passingGrade.toStringAsFixed(1)
                        : '—',
                    totalKuotaText: '${school.totalKuota}',
                  ),
                  const SizedBox(height: 16),

                  // 4 Segmented Tab Ringkas (Ringkasan | Kuota | Fasilitas | Ulasan)
                  _DetailSegmentedTabBar(
                    selectedIndex: _selectedTabIndex,
                    reviewCount: ratingSummary.count,
                    onChanged: (int index) {
                      if (_selectedTabIndex == index) return;
                      setState(() => _selectedTabIndex = index);
                    },
                  ),
                  const SizedBox(height: 14),

                  // Konten Tab Aktif
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    switchInCurve: Curves.easeOut,
                    switchOutCurve: Curves.easeIn,
                    child: switch (_selectedTabIndex) {
                      0 => _OverviewAndMapTab(
                          key: const Key('detail_tab_content_ringkasan'),
                          school: school,
                          userLat: schoolProvider.currentLocation.latitude,
                          userLng: schoolProvider.currentLocation.longitude,
                          locationLabel: schoolProvider.locationLabel,
                          distanceMeters: distanceMeters,
                          formattedDistance: formattedDistance,
                          activeMapLayer: _selectedMapLayer ?? defaultMapLayer,
                          onMapLayerChanged: (MapLayerType layer) {
                            setState(() => _selectedMapLayer = layer);
                          },
                          enableNetworkTiles: widget.enableNetworkTiles,
                          isLaunchingDirections: _isLaunchingDirections,
                          onOpenWebsite: _handleOpenWebsite,
                          onExpandMap: () => _openFullScreenMap(
                            schoolProvider,
                            distanceMeters,
                          ),
                          onOpenDirections: _handleOpenDirections,
                        ),
                      1 => _QuotaAllocationTab(
                          key: const Key('detail_tab_content_kuota'),
                          school: school,
                        ),
                      2 => _DocumentationAndFacilitiesTab(
                          key: const Key(
                            'detail_tab_content_dokumentasi',
                          ),
                          school: school,
                          onTapFacility: (FacilityDocModel doc) {
                            final int index =
                                PhotoGalleryViewer.resolveInitialIndex(
                              galleryPhotos,
                              doc,
                            );
                            _openGalleryViewer(
                              galleryPhotos,
                              initialIndex: index,
                            );
                          },
                        ),
                      _ => SchoolReviewsTab(
                          key: const Key('detail_tab_content_ulasan'),
                          school: school,
                        ),
                    },
                  ),
                  const SizedBox(height: 16),

                  const Text(
                    '15 Kab/Kota Lampung • Data diperbarui Operator Sekolah',
                    key: Key('detail_pilot_data_caption'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textHint,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroCircleIconButton extends StatelessWidget {
  const _HeroCircleIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.iconColor,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final Color resolvedColor =
        iconColor ?? Theme.of(context).colorScheme.onSurface;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size(
          AppTheme.minTouchTargetSize,
          AppTheme.minTouchTargetSize,
        ),
      ),
      icon: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0A0E17).withValues(alpha: 0.72)
                  : Colors.white.withValues(alpha: 0.88),
              shape: BoxShape.circle,
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : AppTheme.dividerColor.withValues(alpha: 0.85),
                width: 0.9,
              ),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 19, color: resolvedColor),
          ),
        ),
      ),
    );
  }
}

class _SchoolHeroPhotoHeader extends StatelessWidget {
  const _SchoolHeroPhotoHeader({
    required this.school,
    this.heroTag,
    required this.isPhotoVerified,
    required this.photoCount,
    this.onTap,
  });

  final SchoolModel school;
  final String? heroTag;
  final bool isPhotoVerified;
  final int photoCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool hasPhoto = school.fotoUtama.trim().isNotEmpty;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String statusLabel = !hasPhoto
        ? 'Belum Ada Foto'
        : (isPhotoVerified ? 'Foto Asli Sekolah' : 'Foto Sekolah');

    return Material(
      color: isDark ? AppTheme.darkSurfaceCard : AppTheme.primaryContainer,
      child: InkWell(
        key: const Key('school_detail_hero_photo'),
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            SchoolPhotoView(
              imageUrl: school.fotoUtama,
              heroTag: heroTag,
              width: double.infinity,
              height: double.infinity,
              fit: BoxFit.cover,
              fallbackLabel:
                  hasPhoto ? school.namaSekolah : kEmptySchoolPhotoLabel,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: hasPhoto
                      ? <Color>[
                          Colors.black.withValues(alpha: 0.34),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.62),
                        ]
                      : <Color>[
                          Colors.black.withValues(alpha: 0.08),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.16),
                        ],
                  stops: const <double>[0.0, 0.45, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 14,
              right: 14,
              bottom: 12,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        key: const Key('school_detail_photo_status_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: hasPhoto && isPhotoVerified
                              ? AppTheme.statusAman.withValues(alpha: 0.92)
                              : const Color(0xFF0F172A).withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              hasPhoto && isPhotoVerified
                                  ? Icons.verified_rounded
                                  : Icons.photo_camera_outlined,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                statusLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (photoCount > 0) ...<Widget>[
                    const SizedBox(width: 8),
                    Container(
                      key: const Key('school_detail_photo_count_badge'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.94),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            Icons.photo_library_outlined,
                            size: 13,
                            color: AppTheme.primaryDark,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$photoCount foto',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.primaryDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 13, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: fontWeight,
              color: foregroundColor,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Strip 3 metrik cepat sejajar: **Jarak**, **Passing Grade**, & **Total Kuota**.
class _QuickMetricsStrip extends StatelessWidget {
  const _QuickMetricsStrip({
    super.key,
    required this.distanceText,
    required this.passingGradeText,
    required this.totalKuotaText,
  });

  final String distanceText;
  final String passingGradeText;
  final String totalKuotaText;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: colorScheme.outlineVariant),
        boxShadow: AppTheme.adaptiveCardShadow(context),
      ),
      child: IntrinsicHeight(
        child: Row(
          children: <Widget>[
            Expanded(
              child: _MetricColumn(
                value: distanceText,
                label: 'Jarak',
                valueColor: colorScheme.primary,
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1),
            Expanded(
              child: _MetricColumn(
                value: passingGradeText,
                label: 'Passing Grade',
                valueColor: AppTheme.adaptiveInfo(context),
              ),
            ),
            const VerticalDivider(width: 1, thickness: 1),
            Expanded(
              child: _MetricColumn(
                value: totalKuotaText,
                label: 'Total Kuota',
                valueColor: AppTheme.adaptiveSecondaryText(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.value,
    required this.label,
    required this.valueColor,
  });

  final String value;
  final String label;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: valueColor,
                letterSpacing: -0.4,
                height: 1.15,
                fontFeatures: AppTheme.tabularFigures,
              ),
            ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailHeaderRatingPill extends StatelessWidget {
  const _DetailHeaderRatingPill({
    super.key,
    required this.average,
    required this.count,
    required this.onTap,
  });

  final double average;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isDark = AppTheme.isDark(context);
    final Color starColor = reviewStarColor(context);
    final Color bgColor = isDark
        ? AppTheme.darkHighlightAmber.withValues(alpha: 0.16)
        : const Color(0xFFFFFBEB);
    final Color borderColor = isDark
        ? AppTheme.darkHighlightAmber.withValues(alpha: 0.36)
        : const Color(0xFFFDE68A);
    final Color textColor =
        isDark ? AppTheme.darkHighlightAmber : const Color(0xFF92400E);

    return Material(
      color: bgColor,
      shape: StadiumBorder(side: BorderSide(color: borderColor, width: 0.9)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(Icons.star_rounded, size: 13.5, color: starColor),
              const SizedBox(width: 3),
              Text(
                average.toStringAsFixed(1),
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                  height: 1.15,
                ),
              ),
              const SizedBox(width: 3),
              Text(
                '($count ulasan)',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 4 Segmented Tab ringkas untuk konten halaman Detail Profil Sekolah.
class _DetailSegmentedTabBar extends StatelessWidget {
  const _DetailSegmentedTabBar({
    required this.selectedIndex,
    required this.onChanged,
    this.reviewCount = 0,
  });

  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final int reviewCount;

  static const List<({Key key, String label})> _tabs =
      <({Key key, String label})>[
    (key: Key('detail_tab_ringkasan'), label: 'Ringkasan'),
    (key: Key('detail_tab_kuota'), label: 'Kuota'),
    (key: Key('detail_tab_dokumentasi'), label: 'Fasilitas'),
    (key: Key('detail_tab_ulasan'), label: 'Ulasan'),
  ];

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Container(
      key: const Key('school_detail_tab_bar'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppTheme.adaptiveElevated(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Row(
        children: List<Widget>.generate(_tabs.length, (int index) {
          final ({Key key, String label}) tab = _tabs[index];
          final bool isSelected = selectedIndex == index;
          final bool showReviewCount = index == 3 && reviewCount > 0;

          return Expanded(
            child: Semantics(
              selected: isSelected,
              button: true,
              label: showReviewCount
                  ? '${tab.label} ($reviewCount)'
                  : tab.label,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                decoration: BoxDecoration(
                  color: isSelected ? theme.cardColor : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: isSelected && !AppTheme.isDark(context)
                      ? const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x140F172A),
                            blurRadius: 6,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  borderRadius: BorderRadius.circular(10),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: tab.key,
                    onTap: () => onChanged(index),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppTheme.minTouchTargetSize,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        child: Center(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  tab.label,
                                  maxLines: 1,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.18,
                                    fontWeight: isSelected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: isSelected
                                        ? colorScheme.primary
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                if (showReviewCount) ...<Widget>[
                                  const SizedBox(width: 3),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4.5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? colorScheme.primaryContainer
                                          : colorScheme.outlineVariant
                                              .withValues(alpha: 0.7),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      reviewCount > 99 ? '99+' : '$reviewCount',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? colorScheme.onPrimaryContainer
                                            : colorScheme.onSurfaceVariant,
                                        height: 1.1,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Tab 1 — **Ringkasan & Peta**: alamat posko, NPSN/Website resmi, mini-map,
/// serta tombol **Perbesar Peta** & **Rute Google Maps**.
class _OverviewAndMapTab extends StatelessWidget {
  const _OverviewAndMapTab({
    super.key,
    required this.school,
    required this.userLat,
    required this.userLng,
    required this.locationLabel,
    required this.distanceMeters,
    required this.formattedDistance,
    required this.activeMapLayer,
    required this.onMapLayerChanged,
    required this.enableNetworkTiles,
    required this.isLaunchingDirections,
    required this.onOpenWebsite,
    required this.onExpandMap,
    required this.onOpenDirections,
  });

  final SchoolModel school;
  final double userLat;
  final double userLng;
  final String locationLabel;
  final double distanceMeters;
  final String formattedDistance;
  final MapLayerType activeMapLayer;
  final ValueChanged<MapLayerType> onMapLayerChanged;
  final bool enableNetworkTiles;
  final bool isLaunchingDirections;
  final VoidCallback onOpenWebsite;
  final VoidCallback onExpandMap;
  final VoidCallback onOpenDirections;

  String _formatCleanUrl(String raw) {
    return raw
        .trim()
        .replaceFirst(RegExp(r'^https?://'), '')
        .replaceFirst(RegExp(r'/$'), '');
  }

  @override
  Widget build(BuildContext context) {
    final StatusZonasi status =
        HaversineCalculator.tentukanStatusZonasi(distanceMeters);
    final Color statusColor = ZonasiBadge.foregroundColorFor(status);
    final bool hasNpsn = school.npsn.trim().isNotEmpty;
    final bool hasWebsite = school.websiteResmi.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Kartu Ringkas Identitas & Alamat Posko
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              _InfoRowTile(
                icon: Icons.location_on_outlined,
                iconColor: AppTheme.primaryBlue,
                label: 'Alamat Sekolah / Posko',
                value: school.alamatPosko,
                subtitle: 'Dari: $locationLabel',
              ),
              if (hasNpsn) ...<Widget>[
                const Divider(indent: 52, endIndent: 16),
                _InfoRowTile(
                  icon: Icons.badge_outlined,
                  iconColor: AppTheme.secondaryDark,
                  label: 'NPSN',
                  value: school.npsn,
                ),
              ],
              if (hasWebsite) ...<Widget>[
                const Divider(indent: 52, endIndent: 16),
                _InfoRowTile(
                  icon: Icons.language_rounded,
                  iconColor: AppTheme.tertiaryAccent,
                  label: 'Website Resmi',
                  value: _formatCleanUrl(school.websiteResmi),
                  trailing: const Icon(
                    Icons.open_in_new_rounded,
                    size: 16,
                    color: AppTheme.primaryBlue,
                  ),
                  onTap: onOpenWebsite,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Kartu Mini-Map Lokasi + Tombol Perbesar Peta & Rute Google Maps
        Card(
          key: const Key('school_detail_location_map_card'),
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  key: const Key('school_detail_mini_map'),
                  height: 175,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      ZonasiMapWidget(
                        userLat: userLat,
                        userLng: userLng,
                        schools: <SchoolModel>[school],
                        initialCenterLat: school.latitude,
                        initialCenterLng: school.longitude,
                        initialZoom: 15.0,
                        initialLayer: activeMapLayer,
                        enableNetworkTiles: enableNetworkTiles,
                        showZonasiCircles: true,
                        showUserMarker: true,
                        showLegend: false,
                        showControls: false,
                        showLayerSwitcher: false,
                        showAttribution: false,
                        interactive: false,
                        highlightedSchoolId: school.idSchool,
                        onTapMap: onExpandMap,
                        onSchoolSelected: (_) => onExpandMap(),
                      ),
                      Positioned.fill(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: onExpandMap,
                            splashColor:
                                AppTheme.primaryBlue.withValues(alpha: 0.1),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        left: 8,
                        child: IgnorePointer(
                          child: MapAttributionBadge(
                            key: const Key('mini_map_attribution'),
                            attribution: activeMapLayer.attribution,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: MapLayerSwitcherButton(
                          key: const Key('mini_map_layer_button'),
                          activeLayer: activeMapLayer,
                          onSelected: onMapLayerChanged,
                          size: 36,
                          optionKeyPrefix: 'mini_map_layer_option',
                        ),
                      ),
                      Positioned(
                        left: 10,
                        bottom: 10,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.94),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: statusColor.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.near_me_rounded,
                                  size: 12,
                                  color: statusColor,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  formattedDistance,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: statusColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 10,
                        bottom: 10,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0F172A)
                                  .withValues(alpha: 0.65),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${school.latitude.toStringAsFixed(4)}, '
                              '${school.longitude.toStringAsFixed(4)}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        key: const Key('school_detail_expand_map_button'),
                        onPressed: onExpandMap,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(
                            AppTheme.minTouchTargetSize,
                            AppTheme.minTouchTargetSize,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        icon: const Icon(Icons.open_in_full_rounded, size: 16),
                        label: const Text(
                          'Perbesar Peta',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        key: const Key('school_detail_directions_button'),
                        onPressed:
                            isLaunchingDirections ? null : onOpenDirections,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.secondaryGreen,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          minimumSize: const Size(
                            AppTheme.minTouchTargetSize,
                            AppTheme.minTouchTargetSize,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        icon: isLaunchingDirections
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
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
        ),
      ],
    );
  }
}

class _InfoRowTile extends StatelessWidget {
  const _InfoRowTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Widget content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: onTap != null
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 11.5),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...<Widget>[
            const SizedBox(width: 8),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: trailing!,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppTheme.minTouchTargetSize,
        ),
        child: content,
      ),
    );
  }
}

/// Tab 2 — **Kuota Jalur**: Grid 2x2 bersih untuk 4 jalur PPDB.
class _QuotaAllocationTab extends StatelessWidget {
  const _QuotaAllocationTab({
    super.key,
    required this.school,
  });

  final SchoolModel school;

  @override
  Widget build(BuildContext context) {
    const List<String> jalurList = PpdbConstants.daftarJalurPpdb;
    final int totalKuota = school.totalKuota;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _QuotaJalurCard(
                  jalur: jalurList[0],
                  kuota: school.kuota[jalurList[0]] ?? 0,
                  totalKuota: totalKuota,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuotaJalurCard(
                  jalur: jalurList[1],
                  kuota: school.kuota[jalurList[1]] ?? 0,
                  totalKuota: totalKuota,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _QuotaJalurCard(
                  jalur: jalurList[2],
                  kuota: school.kuota[jalurList[2]] ?? 0,
                  totalKuota: totalKuota,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuotaJalurCard(
                  jalur: jalurList[3],
                  kuota: school.kuota[jalurList[3]] ?? 0,
                  totalKuota: totalKuota,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          decoration: BoxDecoration(
            color: AppTheme.adaptiveElevated(context),
            borderRadius: BorderRadius.circular(AppTheme.radiusMd),
            border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.groups_2_outlined,
                size: 18,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Total Daya Tampung',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              Text(
                '$totalKuota kursi',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w800,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuotaJalurCard extends StatelessWidget {
  const _QuotaJalurCard({
    required this.jalur,
    required this.kuota,
    required this.totalKuota,
  });

  final String jalur;
  final int kuota;
  final int totalKuota;

  IconData _iconForJalur(String namaJalur) {
    switch (namaJalur) {
      case PpdbConstants.jalurZonasi:
        return Icons.radar_rounded;
      case PpdbConstants.jalurPrestasi:
        return Icons.emoji_events_outlined;
      case PpdbConstants.jalurAfirmasi:
        return Icons.volunteer_activism_outlined;
      case PpdbConstants.jalurMutasi:
        return Icons.swap_horiz_rounded;
      default:
        return Icons.confirmation_number_outlined;
    }
  }

  Color _accentForJalur(String namaJalur) {
    switch (namaJalur) {
      case PpdbConstants.jalurZonasi:
        return AppTheme.primaryBlue;
      case PpdbConstants.jalurPrestasi:
        return AppTheme.tertiaryAccent;
      case PpdbConstants.jalurAfirmasi:
        return AppTheme.secondaryGreen;
      case PpdbConstants.jalurMutasi:
        return AppTheme.statusWaspada;
      default:
        return AppTheme.primaryBlue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = _accentForJalur(jalur);
    final double ratio =
        totalKuota > 0 ? (kuota / totalKuota).clamp(0.0, 1.0) : 0.0;
    final int percentage = (ratio * 100).round();
    final bool isAvailable = kuota > 0;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(
                    _iconForJalur(jalur),
                    size: 16,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    jalur,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: isAvailable
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: <Widget>[
                              FluidAnimatedNumber(
                                value: kuota.toDouble(),
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      Theme.of(context).colorScheme.onSurface,
                                  letterSpacing: -0.4,
                                  fontFeatures: AppTheme.tabularFigures,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'kursi',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                              ),
                            ],
                          )
                        : Text(
                            'Tidak dibuka',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.adaptiveTextHint(context),
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 6),
                FluidAnimatedNumber(
                  value: percentage.toDouble(),
                  suffix: '%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isAvailable
                        ? accent
                        : AppTheme.adaptiveTextHint(context),
                    fontFeatures: AppTheme.tabularFigures,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FluidProgressBar(
              value: ratio,
              height: 7,
              color: isAvailable
                  ? accent
                  : Theme.of(context).colorScheme.outline,
              backgroundColor: AppTheme.adaptiveElevated(context),
              semanticsLabel: 'Proporsi kuota jalur $jalur',
              semanticsValue: '$percentage%',
            ),
          ],
        ),
      ),
    );
  }
}

/// Tab 3 — **Dokumentasi & Fasilitas**: grid visual galeri foto fasilitas
/// (ketuk ke [PhotoGalleryViewer]) diikuti chip daftar fasilitas.
class _DocumentationAndFacilitiesTab extends StatelessWidget {
  const _DocumentationAndFacilitiesTab({
    super.key,
    required this.school,
    required this.onTapFacility,
  });

  final SchoolModel school;
  final ValueChanged<FacilityDocModel> onTapFacility;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final List<FacilityDocModel> facilities = school.galeriFasilitas;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // Galeri Foto Fasilitas (Grid 2 kolom visual)
        Container(
          key: const Key('school_detail_gallery_section'),
          child: facilities.isEmpty
              ? Card(
                  key: const Key('school_detail_gallery_empty_state'),
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 22,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 48,
                          height: 48,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer
                                .withValues(alpha: 0.55),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.photo_library_outlined,
                            size: 24,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Dokumentasi foto fasilitas belum diunggah oleh Operator Sekolah',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurface,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Daftar fasilitas di bawah tetap dapat dijadikan referensi awal.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: facilities.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.24,
                  ),
                  itemBuilder: (BuildContext context, int index) {
                    final FacilityDocModel doc = facilities[index];
                    return Card(
                      key: Key('school_detail_gallery_item_$index'),
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => onTapFacility(doc),
                        child: Stack(
                          fit: StackFit.expand,
                          children: <Widget>[
                            SchoolPhotoView(
                              imageUrl: doc.fotoUrl,
                              width: double.infinity,
                              height: double.infinity,
                              fit: BoxFit.cover,
                              showFallbackLabel: false,
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: <Color>[
                                    Colors.transparent,
                                    Colors.black.withValues(alpha: 0.72),
                                  ],
                                  stops: const <double>[0.45, 1.0],
                                ),
                              ),
                            ),
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.48),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Icon(
                                  Icons.zoom_out_map_rounded,
                                  size: 13,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            Positioned(
                              left: 10,
                              right: 10,
                              bottom: 8,
                              child: Text(
                                doc.nama,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  height: 1.2,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        const SizedBox(height: 16),

        // Daftar Fasilitas (Chip ringkas)
        Row(
          children: <Widget>[
            Text(
              'Daftar Fasilitas',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${school.fasilitas.length}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: school.fasilitas.isEmpty
                ? Text(
                    'Belum ada daftar fasilitas.',
                    style: theme.textTheme.bodySmall,
                  )
                : Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: school.fasilitas.map((String facility) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.adaptiveSubtleSurface(context),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: theme.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.check_circle_rounded,
                              size: 14,
                              color: theme.colorScheme.secondary,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                facility,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Sticky Bottom Action Bar berisi **Simulasi Daftar**, **Chat WA**, & **Portal PPDB**.
class _StickyDetailActionBar extends StatelessWidget {
  const _StickyDetailActionBar({
    required this.isLaunchingWa,
    required this.isLaunchingPortal,
    required this.onSimulate,
    required this.onOpenWhatsApp,
    required this.onOpenPortal,
  });

  final bool isLaunchingWa;
  final bool isLaunchingPortal;
  final VoidCallback onSimulate;
  final VoidCallback onOpenWhatsApp;
  final VoidCallback onOpenPortal;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Container(
      key: const Key('school_detail_sticky_action_bar'),
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(
          top: BorderSide(color: colorScheme.outlineVariant),
        ),
        boxShadow: AppTheme.adaptiveStickyShadow(context),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            children: <Widget>[
              _SecondaryStickyButton(
                key: const Key('school_detail_wa_button'),
                icon: Icons.chat_rounded,
                label: 'Chat WA',
                color: AppTheme.adaptiveSecondaryText(context),
                backgroundColor: AppTheme.adaptiveSecondaryContainer(context),
                isLoading: isLaunchingWa,
                onTap: onOpenWhatsApp,
              ),
              const SizedBox(width: 8),
              _SecondaryStickyButton(
                key: const Key('school_detail_portal_button'),
                icon: Icons.open_in_new_rounded,
                label: 'Portal PPDB',
                color: AppTheme.adaptivePrimaryText(context),
                backgroundColor: AppTheme.adaptiveElevated(context),
                borderColor: colorScheme.outlineVariant,
                isLoading: isLaunchingPortal,
                onTap: onOpenPortal,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('school_detail_simulate_button'),
                  onPressed: onSimulate,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  icon: const Icon(Icons.assignment_turned_in_rounded, size: 19),
                  label: const Text(
                    'Simulasi Daftar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SecondaryStickyButton extends StatelessWidget {
  const _SecondaryStickyButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.backgroundColor,
    required this.isLoading,
    required this.onTap,
    this.borderColor,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color backgroundColor;
  final Color? borderColor;
  final bool isLoading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusMd),
        side: borderColor != null
            ? BorderSide(color: borderColor!)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: isLoading ? null : onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: 68,
            minHeight: 50,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (isLoading)
                  SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: color,
                    ),
                  )
                else
                  Icon(icon, size: 18, color: color),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: color,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Layar peta layar penuh interaktif berfokus pada satu sekolah terpilih.
class SchoolLocationFullMapScreen extends StatefulWidget {
  const SchoolLocationFullMapScreen({
    super.key,
    required this.school,
    required this.userLat,
    required this.userLng,
    required this.distanceMeters,
    this.initialLayer,
    this.launcherService = const ExternalLauncherService(),
    this.enableNetworkTiles = true,
  });

  final SchoolModel school;
  final double userLat;
  final double userLng;
  final double distanceMeters;
  final MapLayerType? initialLayer;
  final ExternalLauncherService launcherService;
  final bool enableNetworkTiles;

  @override
  State<SchoolLocationFullMapScreen> createState() =>
      _SchoolLocationFullMapScreenState();
}

class _SchoolLocationFullMapScreenState
    extends State<SchoolLocationFullMapScreen> {
  final MapController _mapController = MapController();
  bool _isMapReady = false;
  bool _isLaunchingDirections = false;

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  bool _readIsOnline(BuildContext context) {
    try {
      return context.read<ConnectivityProvider>().isOnline;
    } on ProviderNotFoundException {
      return true;
    }
  }

  void _focusSchool() {
    if (!_isMapReady) return;
    _mapController.move(
      LatLng(widget.school.latitude, widget.school.longitude),
      15.5,
    );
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

  @override
  Widget build(BuildContext context) {
    final SchoolModel school = widget.school;
    final String formattedDistance =
        HaversineCalculator.formatJarak(widget.distanceMeters);

    return Scaffold(
      key: const Key('school_full_map_screen'),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              school.namaSekolah,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              '${LampungRegions.shortLabel(school.kabupaten)} • $formattedDistance',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            key: const Key('full_map_focus_school_button'),
            onPressed: _focusSchool,
            tooltip: 'Fokus ke sekolah',
            icon: const Icon(Icons.school_rounded),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ZonasiMapWidget(
              mapController: _mapController,
              userLat: widget.userLat,
              userLng: widget.userLng,
              schools: <SchoolModel>[school],
              initialCenterLat: school.latitude,
              initialCenterLng: school.longitude,
              initialZoom: 15.5,
              initialLayer: widget.initialLayer,
              enableNetworkTiles: widget.enableNetworkTiles,
              showZonasiCircles: true,
              showUserMarker: true,
              showLegend: true,
              showControls: true,
              highlightedSchoolId: school.idSchool,
              onMapReady: () => _isMapReady = true,
            ),
          ),
          SafeArea(
            top: false,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border: Border(
                  top: BorderSide(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                boxShadow: AppTheme.adaptiveStickyShadow(context),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          school.alamatPosko,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ZonasiBadge(
                        jarakMeter: widget.distanceMeters,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    key: const Key('full_map_directions_button'),
                    onPressed:
                        _isLaunchingDirections ? null : _handleOpenDirections,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.secondaryGreen,
                      foregroundColor: Colors.white,
                      minimumSize:
                          const Size.fromHeight(AppTheme.minTouchTargetSize),
                    ),
                    icon: _isLaunchingDirections
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.directions_rounded, size: 20),
                    label: const Text('Rute Google Maps'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
