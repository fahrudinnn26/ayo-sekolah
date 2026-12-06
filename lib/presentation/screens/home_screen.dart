import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/external_launcher_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_logo_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/app_page_route.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/school_card.dart';
import 'package:ayo_sekolah/presentation/widgets/school_card_skeleton.dart';
import 'package:ayo_sekolah/presentation/widgets/school_map_preview_sheet.dart';
import 'package:ayo_sekolah/presentation/widgets/school_peek_overlay.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_map_widget.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Mode tampilan halaman Beranda: daftar kartu sekolah atau peta radar zonasi.
enum HomeViewMode { list, map }

/// Layar 1 — Beranda & Radar Sekolah se-Provinsi Lampung.
///
/// Menggunakan *compact location bar* dengan indikator status GPS & Cloud yang
/// ringkas, baris pencarian terintegrasi toggle **Daftar | Peta**, serta strip
/// filter Wilayah (15 Kab/Kota) & Jenjang agar daftar sekolah tampil tinggi
/// dan lega tanpa kepadatan teks berlebih.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onNavigateToCompare,
    this.onStartSandboxSimulation,
    this.initialViewMode = HomeViewMode.list,
    this.enableNetworkTiles = true,
    this.launcherService = const ExternalLauncherService(),
    this.searchFilterTutorialKey,
    this.viewModeToggleTutorialKey,
    this.firstSchoolCardTutorialKey,
  });

  /// Callback untuk langsung berpindah ke tab Komparasi.
  final VoidCallback? onNavigateToCompare;

  /// Callback saat pengguna menekan "Simulasi Daftar" di halaman detail.
  final ValueChanged<SchoolModel>? onStartSandboxSimulation;

  /// Mode tampilan awal (default [HomeViewMode.list]).
  final HomeViewMode initialViewMode;

  /// Mengaktifkan pemuatan ubin peta jaringan pada [ZonasiMapWidget].
  ///
  /// Setel ke `false` pada `flutter test` agar bebas request HTTP nyata.
  final bool enableNetworkTiles;

  /// Layanan peluncur tautan eksternal untuk rute Google Maps dari preview peta.
  final ExternalLauncherService launcherService;

  /// `GlobalKey` opsional untuk menyorot pencarian & filter wilayah pada tur.
  final GlobalKey? searchFilterTutorialKey;

  /// `GlobalKey` opsional untuk menyorot toggle **Daftar | Peta** pada tur.
  final GlobalKey? viewModeToggleTutorialKey;

  /// `GlobalKey` opsional untuk menyorot kartu sekolah pertama pada tur
  /// (langkah tekan tahan *Peek & Pop Blur*).
  final GlobalKey? firstSchoolCardTutorialKey;

  @override
  State<HomeScreen> createState() => HomeScreenState();
}

/// State publik [HomeScreen] agar [MainNavigationScreen] dapat memastikan
/// tampilan kembali ke mode daftar saat memutar ulang tutorial interaktif.
class HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final MapController _mapController = MapController();

  late HomeViewMode _viewMode = widget.initialViewMode;
  bool _isMapReady = false;
  String? _lastSyncedKabupaten;
  KoordinatLokasi? _lastSyncedLocation;
  LatLng? _pendingCameraCenter;
  double? _pendingCameraZoom;

  @override
  void dispose() {
    _searchController.dispose();
    _mapController.dispose();
    super.dispose();
  }

  ({LatLng center, double zoom}) _resolveMapCameraTarget(
    SchoolProvider provider,
    List<SchoolModel> schools,
  ) {
    if (provider.isKabupatenFiltered) {
      if (schools.length == 1) {
        return (
          center: LatLng(schools.first.latitude, schools.first.longitude),
          zoom: 13.0,
        );
      }
      if (schools.length > 1) {
        double sumLat = 0;
        double sumLng = 0;
        for (final SchoolModel school in schools) {
          sumLat += school.latitude;
          sumLng += school.longitude;
        }
        final double centerLat = sumLat / schools.length;
        final double centerLng = sumLng / schools.length;
        double maxDistMeter = 0;
        for (final SchoolModel school in schools) {
          final double dist = HaversineCalculator.hitungJarakMeter(
            startLat: centerLat,
            startLng: centerLng,
            endLat: school.latitude,
            endLng: school.longitude,
          );
          if (dist > maxDistMeter) maxDistMeter = dist;
        }
        final double zoom = maxDistMeter <= 6000
            ? 12.8
            : (maxDistMeter <= 15000 ? 12.0 : 11.2);
        return (center: LatLng(centerLat, centerLng), zoom: zoom);
      }

      final KoordinatLokasi regionCoord =
          LampungRegions.getKoordinat(provider.selectedKabupaten);
      return (
        center: LatLng(regionCoord.latitude, regionCoord.longitude),
        zoom: 11.8,
      );
    }

    return (
      center: LatLng(
        provider.currentLocation.latitude,
        provider.currentLocation.longitude,
      ),
      zoom: 13.4,
    );
  }

  void _moveMapCamera(LatLng center, double zoom) {
    if (_isMapReady && mounted && _viewMode == HomeViewMode.map) {
      _pendingCameraCenter = null;
      _pendingCameraZoom = null;
      _mapController.move(center, zoom);
    } else {
      _pendingCameraCenter = center;
      _pendingCameraZoom = zoom;
    }
  }

  void _handleMapReady() {
    _isMapReady = true;
    final LatLng? pendingCenter = _pendingCameraCenter;
    final double? pendingZoom = _pendingCameraZoom;
    if (pendingCenter != null && pendingZoom != null) {
      _pendingCameraCenter = null;
      _pendingCameraZoom = null;
      _mapController.move(pendingCenter, pendingZoom);
    }
  }

  void _syncMapCameraIfNeeded(
    SchoolProvider provider,
    List<SchoolModel> schools,
  ) {
    if (_viewMode != HomeViewMode.map) return;

    final bool kabupatenChanged =
        _lastSyncedKabupaten != provider.selectedKabupaten;
    final bool locationChanged =
        _lastSyncedLocation != provider.currentLocation;

    if (kabupatenChanged && !provider.isLoadingSchools) {
      _lastSyncedKabupaten = provider.selectedKabupaten;
      _lastSyncedLocation = provider.currentLocation;
      final ({LatLng center, double zoom}) target =
          _resolveMapCameraTarget(provider, schools);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _viewMode != HomeViewMode.map) return;
        _moveMapCamera(target.center, target.zoom);
      });
      return;
    }

    if (locationChanged) {
      _lastSyncedLocation = provider.currentLocation;
      if (!provider.isKabupatenFiltered) {
        final LatLng userTarget = LatLng(
          provider.currentLocation.latitude,
          provider.currentLocation.longitude,
        );
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _viewMode != HomeViewMode.map) return;
          _moveMapCamera(userTarget, 13.4);
        });
      }
    }
  }

  /// Memastikan halaman Beranda berada pada mode daftar (dipakai saat replay tur).
  void showListViewMode() {
    if (!mounted || _viewMode == HomeViewMode.list) return;
    setState(() {
      _viewMode = HomeViewMode.list;
      _isMapReady = false;
      _pendingCameraCenter = null;
      _pendingCameraZoom = null;
    });
  }

  void _setViewMode(HomeViewMode mode, SchoolProvider provider) {
    if (_viewMode == mode) return;
    HapticFeedback.selectionClick();
    setState(() {
      _viewMode = mode;
      _isMapReady = false;
      _pendingCameraCenter = null;
      _pendingCameraZoom = null;
      if (mode == HomeViewMode.map) {
        _lastSyncedKabupaten = provider.selectedKabupaten;
        _lastSyncedLocation = provider.currentLocation;
      }
    });
  }

  void _handleMapSchoolSelected(SchoolProvider provider, SchoolModel school) {
    showSchoolMapPreviewSheet(
      context,
      school: school,
      jarakMeter: provider.getDistanceMeters(school),
      launcherService: widget.launcherService,
      onOpenDetail: () => _openSchoolDetail(school),
    );
  }

  Future<void> _handleRefreshList(SchoolProvider provider) async {
    HapticFeedback.selectionClick();
    // Jika pengguna memakai titik rumah tersimpan, muat ulang sekolah saja
    // agar titik acuan rumah tidak tertimpa GPS otomatis.
    if (provider.isUsingSavedHome) {
      await provider.loadSchools();
      return;
    }
    // Segarkan data sekolah (Firestore) sekaligus lokasi GPS.
    await Future.wait<void>(<Future<void>>[
      provider.loadSchools(),
      provider.detectUserLocation().then<void>((_) {}),
    ]);
  }

  Future<void> _handleRefreshGps(SchoolProvider provider) async {
    final LocationResult result = await provider.detectUserLocation();
    if (!mounted) return;

    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final String snackMessage = result.isSuccess &&
            provider.detectedGpsKabupaten != null
        ? 'GPS aktif • ${provider.detectedGpsKabupaten}'
        : result.pesan;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(snackMessage),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleResetFilters(SchoolProvider provider) async {
    _searchController.clear();
    await provider.resetFilters();
  }

  static const String _heroContext = 'home';

  void _openSchoolDetail(SchoolModel school, {bool withHero = false}) {
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (BuildContext context) => SchoolDetailScreen(
          school: school,
          heroTag:
              withHero ? schoolHeroTag(school.idSchool, _heroContext) : null,
          onStartSandboxSimulation: widget.onStartSandboxSimulation,
          launcherService: widget.launcherService,
          enableNetworkTiles: widget.enableNetworkTiles,
        ),
      ),
    );
  }

  void _openSchoolPeekOverlay(SchoolProvider provider, SchoolModel school) {
    HapticFeedback.mediumImpact();
    showSchoolPeekOverlay(
      context,
      school: school,
      jarakMeter: provider.getDistanceMeters(school),
      launcherService: widget.launcherService,
      enableNetworkTiles: widget.enableNetworkTiles,
      onOpenDetail: () => _openSchoolDetail(school),
      onCompareSchool: () {
        if (!provider.isSchoolCompared(school.idSchool)) {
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
            return;
          }
        }
        widget.onNavigateToCompare?.call();
      },
      onSimulateRegistration: () {
        widget.onStartSandboxSimulation?.call(school);
      },
    );
  }

  /// Membuka pemilih **Filter Wilayah (Semua Lampung / 15 Kabupaten-Kota)**
  /// untuk query hemat kuota Firestore.
  Future<void> _showKabupatenFilterSheet(SchoolProvider provider) async {
    final List<String> allOptions = provider.availableKabupaten;
    String query = '';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        final ThemeData theme = Theme.of(sheetContext);

        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setSheetState) {
            final String normalized = query.trim().toLowerCase();
            final List<String> filteredOptions = allOptions.where((String name) {
              if (normalized.isEmpty) return true;
              final LampungRegion? region = LampungRegions.findByName(name);
              return name.toLowerCase().contains(normalized) ||
                  (region?.ibukota.toLowerCase().contains(normalized) ?? false);
            }).toList();

            return DraggableScrollableSheet(
              key: const Key('region_filter_sheet'),
              expand: false,
              initialChildSize: 0.72,
              minChildSize: 0.45,
              maxChildSize: 0.92,
              builder: (BuildContext context, ScrollController scrollController) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Pilih Wilayah Lampung',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            key: const Key('region_filter_search_field'),
                            onChanged: (String value) {
                              setSheetState(() => query = value);
                            },
                            decoration: const InputDecoration(
                              hintText: 'Cari kabupaten, kota, atau ibu kota...',
                              prefixIcon: Icon(Icons.search_rounded),
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                    Expanded(
                      child: ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        itemCount: filteredOptions.length,
                        separatorBuilder: (BuildContext context, int index) =>
                            const Divider(indent: 16, endIndent: 16),
                        itemBuilder: (BuildContext context, int index) {
                          final String option = filteredOptions[index];
                          final bool isAll =
                              option == LampungRegions.semuaLampung;
                          final LampungRegion? region =
                              isAll ? null : LampungRegions.findByName(option);
                          final bool isSelected =
                              provider.selectedKabupaten == option;
                          final bool isNearestGps = provider.isUsingGps &&
                              provider.detectedGpsKabupaten == option;

                          final ColorScheme cs = theme.colorScheme;
                          return ListTile(
                            key: Key('region_filter_option_$option'),
                            selected: isSelected,
                            selectedTileColor: cs.primaryContainer
                                .withValues(alpha: 0.42),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? cs.primary
                                    : (isAll
                                        ? AppTheme.adaptiveSecondaryContainer(
                                            context,
                                          )
                                        : AppTheme.adaptiveElevated(context)),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                isAll
                                    ? Icons.public_rounded
                                    : Icons.location_city_rounded,
                                color: isSelected
                                    ? cs.onPrimary
                                    : (isAll
                                        ? AppTheme.adaptiveSecondaryText(
                                            context,
                                          )
                                        : cs.primary),
                                size: 20,
                              ),
                            ),
                            title: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    option,
                                    style: TextStyle(
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: cs.onSurface,
                                    ),
                                  ),
                                ),
                                if (isNearestGps)
                                  Container(
                                    margin: const EdgeInsets.only(left: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.adaptiveAmanBg(context),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Terdekat',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.adaptiveAman(context),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Text(
                              isAll
                                  ? '15 Kabupaten/Kota'
                                  : (region?.ibukota ?? '-'),
                            ),
                            trailing: isSelected
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    color: cs.primary,
                                  )
                                : null,
                            onTap: () {
                              Navigator.of(sheetContext).pop();
                              provider.selectKabupaten(option);
                            },
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  /// Membuka pemilih **Lokasi Acuan Manual** (GPS, 7 Kecamatan Bandar Lampung,
  /// & 15 Kabupaten/Kota Provinsi Lampung).
  Future<void> _showLocationPickerSheet(SchoolProvider provider) async {
    final List<MapEntry<String, KoordinatLokasi>> kecamatanEntries =
        PpdbConstants.koordinatFallbackKecamatan.entries.toList();
    const List<LampungRegion> lampungRegions = LampungRegions.regions;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        final ThemeData theme = Theme.of(sheetContext);

        return DraggableScrollableSheet(
          key: const Key('location_picker_sheet'),
          expand: false,
          initialChildSize: 0.75,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (BuildContext context, ScrollController scrollController) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Pilih Lokasi Manual',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Titik awal hitung jarak sekolah',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    children: <Widget>[
                      if (provider.hasSavedHomeLocation) ...<Widget>[
                        ListTile(
                          key: const Key('location_picker_saved_home_tile'),
                          selected: provider.isUsingSavedHome,
                          selectedTileColor: theme.colorScheme.primaryContainer
                              .withValues(alpha: 0.42),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: provider.isUsingSavedHome
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.home_rounded,
                              color: provider.isUsingSavedHome
                                  ? theme.colorScheme.onPrimary
                                  : theme.colorScheme.onPrimaryContainer,
                              size: 20,
                            ),
                          ),
                          title: const Text(
                            'Rumah Tersimpan',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          subtitle: Text(
                            '${provider.savedHomeLabel} '
                            '(${provider.savedHomeLocation!.latitude.toStringAsFixed(4)}, '
                            '${provider.savedHomeLocation!.longitude.toStringAsFixed(4)})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: provider.isUsingSavedHome
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  color: theme.colorScheme.primary,
                                )
                              : const Icon(Icons.chevron_right_rounded),
                          onTap: () {
                            provider.useSavedHomeLocation();
                            Navigator.of(sheetContext).pop();
                            _showLocationChangedSnackBar(
                              'Lokasi diubah ke Rumah Tersimpan • '
                              '${provider.savedHomeLabel}.',
                            );
                          },
                        ),
                        const Divider(indent: 16, endIndent: 16),
                      ],
                      ListTile(
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.secondaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.my_location_rounded,
                            color: AppTheme.secondaryDark,
                            size: 20,
                          ),
                        ),
                        title: const Text(
                          'Pakai GPS Saya',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          provider.isUsingGps &&
                                  provider.detectedGpsKabupaten != null
                              ? 'Aktif • ${provider.detectedGpsKabupaten}'
                              : 'Ambil lokasi saat ini',
                        ),
                        trailing: provider.isUsingGps
                            ? const Icon(
                                Icons.check_circle_rounded,
                                color: AppTheme.secondaryGreen,
                              )
                            : const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          _handleRefreshGps(provider);
                        },
                      ),
                      const _SheetSectionHeader(
                        title: 'Bandar Lampung (7 Kecamatan)',
                      ),
                      ...kecamatanEntries.map(
                        (MapEntry<String, KoordinatLokasi> entry) {
                          final String kecamatan = entry.key;
                          final KoordinatLokasi coord = entry.value;
                          final bool isSelected = !provider.isUsingGps &&
                              !provider.isUsingSavedHome &&
                              provider.selectedManualKecamatan == kecamatan;

                          final ColorScheme cs = theme.colorScheme;
                          return ListTile(
                            selected: isSelected,
                            selectedTileColor:
                                cs.primaryContainer.withValues(alpha: 0.42),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? cs.primary
                                    : AppTheme.adaptiveElevated(context),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Icon(
                                Icons.place_outlined,
                                color: isSelected ? cs.onPrimary : cs.primary,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              'Kecamatan $kecamatan',
                              style: TextStyle(
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: cs.onSurface,
                              ),
                            ),
                            subtitle: Text(
                              '${coord.latitude.toStringAsFixed(4)}, '
                              '${coord.longitude.toStringAsFixed(4)}',
                            ),
                            trailing: isSelected
                                ? Icon(
                                    Icons.check_circle_rounded,
                                    color: cs.primary,
                                  )
                                : null,
                            onTap: () {
                              provider.setFallbackKecamatan(kecamatan);
                              Navigator.of(sheetContext).pop();
                              _showLocationChangedSnackBar(
                                'Lokasi diubah ke Kec. $kecamatan.',
                              );
                            },
                          );
                        },
                      ),
                      const _SheetSectionHeader(
                        title: '15 Kabupaten / Kota Lampung',
                      ),
                      ...lampungRegions.map((LampungRegion region) {
                        final bool isSelected = !provider.isUsingGps &&
                            !provider.isUsingSavedHome &&
                            provider.selectedManualKecamatan == null &&
                            provider.selectedManualKabupaten == region.nama;

                        final ColorScheme cs = theme.colorScheme;
                        return ListTile(
                          key: Key('manual_location_${region.nama}'),
                          selected: isSelected,
                          selectedTileColor:
                              cs.primaryContainer.withValues(alpha: 0.42),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? cs.primary
                                  : AppTheme.adaptiveElevated(context),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.location_city_rounded,
                              color: isSelected ? cs.onPrimary : cs.primary,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            region.nama,
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: cs.onSurface,
                            ),
                          ),
                          subtitle: Text(region.ibukota),
                          trailing: isSelected
                              ? Icon(
                                  Icons.check_circle_rounded,
                                  color: cs.primary,
                                )
                              : null,
                          onTap: () {
                            provider.setFallbackKabupaten(region.nama);
                            Navigator.of(sheetContext).pop();
                            _showLocationChangedSnackBar(
                              'Lokasi diubah ke ${region.nama}.',
                            );
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showLocationChangedSnackBar(String text) {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: Text(text),
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  /// Panel kontrol terpadu & ringkas (Compact Location Bar + Baris Pencarian &
  /// Toggle Daftar|Peta + Strip Filter Wilayah & Jenjang).
  Widget _buildUnifiedControlPanel(
    SchoolProvider provider, {
    required bool isMapMode,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);
    final Color activeAccent =
        isDark ? AppTheme.darkPrimaryEmerald : AppTheme.primaryEmeraldAccent;
    final List<Widget> filterChips = <Widget>[
      _RegionFilterChip(
        selectedKabupaten: provider.selectedKabupaten,
        isFiltered: provider.isKabupatenFiltered,
        onTap: () => _showKabupatenFilterSheet(provider),
        onClear: () =>
            provider.selectKabupaten(SchoolProvider.filterSemuaLampung),
      ),
      ...SchoolProvider.daftarFilterJenjang.map((String jenjang) {
        final bool isSelected = provider.selectedJenjang == jenjang;
        return ChoiceChip(
          label: Text(jenjang),
          selected: isSelected,
          showCheckmark: false,
          materialTapTargetSize: MaterialTapTargetSize.padded,
          backgroundColor: theme.cardColor,
          selectedColor: activeAccent,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          side: BorderSide(
            color:
                isSelected ? activeAccent : AppTheme.adaptiveBorder(context),
            width: 1,
          ),
          labelStyle: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.1,
            color: isSelected
                ? (isDark ? AppTheme.darkOnPrimary : Colors.white)
                : colorScheme.onSurface,
          ),
          onSelected: (_) => provider.setJenjangFilter(jenjang),
        );
      }),
    ];

    final OutlineInputBorder searchBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: AppTheme.adaptiveBorder(context),
        width: 1,
      ),
    );
    final OutlineInputBorder searchFocusedBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(
        color: activeAccent,
        width: 1.4,
      ),
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 1. Compact Location Bar ramping menyatu
        _CompactLocationBar(
          provider: provider,
          onSelectLocation: () => _showLocationPickerSheet(provider),
          onRefreshGps: () => _handleRefreshGps(provider),
        ),
        SizedBox(height: isMapMode ? 10 : 12),

        // 2 & 3. Search Bar modern + Sliding Segmented Pill Daftar | Peta + Strip Filter lega
        KeyedSubtree(
          key: widget.searchFilterTutorialKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onChanged: provider.setSearchQuery,
                      style: TextStyle(
                        fontSize: 13.5,
                        color: colorScheme.onSurface,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Cari sekolah / NPSN...',
                        filled: true,
                        fillColor: theme.cardColor,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 13,
                        ),
                        border: searchBorder,
                        enabledBorder: searchBorder,
                        focusedBorder: searchFocusedBorder,
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 40,
                          minHeight: AppTheme.minTouchTargetSize,
                        ),
                        suffixIcon: provider.searchQuery.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  _searchController.clear();
                                  provider.setSearchQuery('');
                                },
                                tooltip: 'Hapus pencarian',
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  KeyedSubtree(
                    key: widget.viewModeToggleTutorialKey,
                    child: _ViewModeToggle(
                      selectedMode: _viewMode,
                      onChanged: (HomeViewMode mode) =>
                          _setViewMode(mode, provider),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // 3. Strip Horizontal Filter Wilayah (15 Kab/Kota) + Jenjang
              SizedBox(
                height: AppTheme.minTouchTargetSize,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: filterChips.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      const SizedBox(width: 8),
                  itemBuilder: (BuildContext context, int index) {
                    return Center(child: filterChips[index]);
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMapModeBody(
    SchoolProvider provider,
    List<SchoolModel> schools,
    bool hasActiveFilters,
  ) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final ({LatLng center, double zoom}) initialTarget =
        _resolveMapCameraTarget(provider, schools);

    return Column(
      children: <Widget>[
        Container(
          color: theme.scaffoldBackgroundColor,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
          child: _buildUnifiedControlPanel(provider, isMapMode: true),
        ),
        const Divider(height: 1),
        Expanded(
          child: provider.isLoadingSchools && provider.allSchools.isEmpty
              ? const Center(child: _LoadingSchoolsView())
              : Stack(
                  children: <Widget>[
                    Positioned.fill(
                      child: ZonasiMapWidget(
                        key: const Key('home_zonasi_map'),
                        mapController: _mapController,
                        userLat: provider.currentLocation.latitude,
                        userLng: provider.currentLocation.longitude,
                        schools: schools,
                        initialCenterLat: initialTarget.center.latitude,
                        initialCenterLng: initialTarget.center.longitude,
                        initialZoom: initialTarget.zoom,
                        enableNetworkTiles: widget.enableNetworkTiles,
                        onMapReady: _handleMapReady,
                        onSchoolSelected: (SchoolModel school) =>
                            _handleMapSchoolSelected(provider, school),
                      ),
                    ),
                    if (provider.isLoadingSchools &&
                        provider.allSchools.isNotEmpty)
                      const Positioned(
                        top: 0,
                        left: 0,
                        right: 0,
                        child: LinearProgressIndicator(
                          minHeight: 3,
                          color: AppTheme.primaryBlue,
                          backgroundColor: AppTheme.primaryContainer,
                        ),
                      ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Container(
                        key: const Key('home_map_school_count_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryBlue.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(999),
                          boxShadow: const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x260F172A),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          '${schools.length} sekolah',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    if (schools.isEmpty)
                      Positioned(
                        left: 12,
                        right: 64,
                        bottom: 12,
                        child: Material(
                          color: theme.cardColor.withValues(alpha: 0.96),
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: colorScheme.outlineVariant),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.search_off_rounded,
                                  size: 18,
                                  color: colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Tidak ada sekolah cocok.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                                if (hasActiveFilters)
                                  TextButton(
                                    onPressed: () =>
                                        _handleResetFilters(provider),
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(0, 36),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Text(
                                      'Reset',
                                      style: TextStyle(fontSize: 12),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final SchoolProvider provider = context.watch<SchoolProvider>();
    final List<SchoolModel> schools = provider.filteredSchools;
    final bool hasActiveFilters = provider.searchQuery.trim().isNotEmpty ||
        provider.selectedJenjang != SchoolProvider.filterSemua ||
        provider.isKabupatenFiltered;

    _syncMapCameraIfNeeded(provider, schools);

    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 68,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: const Border(),
        titleSpacing: 16,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'Ayo Sekolah',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                height: 1.15,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 2),
            InkWell(
              onTap: () => _showKabupatenFilterSheet(provider),
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.location_on_rounded,
                      size: 13.5,
                      color: isDark
                          ? AppTheme.darkPrimaryEmerald
                          : AppTheme.primaryEmeraldAccent,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        'Sekolah Terdekat • ${provider.activeHeaderRegionLabel}',
                        key: const Key('home_header_region_subtitle'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          letterSpacing: -0.1,
                          color: colorScheme.onSurfaceVariant,
                          height: 1.2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 15,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Container(
                key: const Key('home_header_app_logo'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppTheme.adaptiveBorder(context),
                    width: 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: const AppLogoWidget(
                  size: 40,
                  borderRadiusFactor: 0.25,
                  showShadow: false,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOut,
              // Hanya tampilkan child baru (fade-in) agar tidak ada widget ganda
              // selama transisi Daftar <-> Peta.
              layoutBuilder: (Widget? current, List<Widget> previous) =>
                  current ?? const SizedBox.shrink(),
              child: KeyedSubtree(
                key: ValueKey<HomeViewMode>(_viewMode),
                child: _viewMode == HomeViewMode.map
                ? _buildMapModeBody(provider, schools, hasActiveFilters)
                : RefreshIndicator(
                    color: AppTheme.primaryBlue,
                    onRefresh: () => _handleRefreshList(provider),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      children: <Widget>[
                        // 1. Panel Kontrol Terpadu (Location Bar + Search/Toggle + Chips)
                        _buildUnifiedControlPanel(provider, isMapMode: false),

                        if (provider.isLoadingSchools &&
                            provider.allSchools.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: LinearProgressIndicator(
                              minHeight: 3,
                              color: colorScheme.primary,
                              backgroundColor: colorScheme.primaryContainer,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),

                        // 2. Baris Ringkas Jumlah Hasil & Urutan
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 180),
                                layoutBuilder: (
                                  Widget? current,
                                  List<Widget> previous,
                                ) =>
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: current ?? const SizedBox.shrink(),
                                    ),
                                child: Text(
                                  '${schools.length} sekolah ditemukan',
                                  key: ValueKey<String>(
                                    '${schools.length}_${provider.selectedKabupaten}_${provider.selectedJenjang}',
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontSize: 13.5,
                                    letterSpacing: -0.2,
                                    color: colorScheme.onSurface,
                                    fontFeatures: AppTheme.tabularFigures,
                                  ),
                                ),
                              ),
                            ),
                            Icon(
                              Icons.near_me_outlined,
                              size: 13,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Terdekat',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // 3. Daftar Kartu Sekolah (transisi halus saat filter berubah)
                        AnimatedSize(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            switchInCurve: Curves.easeOutCubic,
                            layoutBuilder: (
                              Widget? current,
                              List<Widget> previous,
                            ) =>
                                current ?? const SizedBox.shrink(),
                            child: provider.isLoadingSchools &&
                                    provider.allSchools.isEmpty
                                ? const SchoolCardSkeletonList(
                                    key: ValueKey<String>('home_state_loading'),
                                  )
                                : provider.errorMessage != null &&
                                        provider.allSchools.isEmpty
                                    ? _ErrorSchoolsView(
                                        key: const ValueKey<String>(
                                          'home_state_error',
                                        ),
                                        message: provider.errorMessage!,
                                        onRetry: () => provider.loadSchools(),
                                      )
                                    : schools.isEmpty
                                        ? _EmptySchoolsView(
                                            key: const ValueKey<String>(
                                              'home_state_empty',
                                            ),
                                            hasActiveFilters: hasActiveFilters,
                                            searchQuery: provider.searchQuery,
                                            selectedJenjang:
                                                provider.selectedJenjang,
                                            selectedKabupaten:
                                                provider.selectedKabupaten,
                                            onResetFilters: () =>
                                                _handleResetFilters(provider),
                                          )
                                        : Column(
                                            key: ValueKey<String>(
                                              'home_state_list_${provider.selectedKabupaten}_${provider.selectedJenjang}',
                                            ),
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: <Widget>[
                                              ...schools
                                                  .asMap()
                                                  .entries
                                                  .map((
                                                MapEntry<int, SchoolModel>
                                                    entry,
                                              ) {
                                                final int index = entry.key;
                                                final SchoolModel school =
                                                    entry.value;
                                                final double jarakMeter =
                                                    provider.getDistanceMeters(
                                                  school,
                                                );
                                                return StaggeredFadeSlide(
                                                  key: ValueKey<String>(
                                                    'stagger_${school.idSchool}',
                                                  ),
                                                  index: index,
                                                  child: KeyedSubtree(
                                                    key: index == 0
                                                        ? widget
                                                            .firstSchoolCardTutorialKey
                                                        : null,
                                                    child: TactileScaleTap(
                                                      child: SchoolCard(
                                                        key: ValueKey<String>(
                                                          school.idSchool,
                                                        ),
                                                        school: school,
                                                        heroTag: schoolHeroTag(
                                                          school.idSchool,
                                                          _heroContext,
                                                        ),
                                                        jarakMeter: jarakMeter,
                                                        onTap: () =>
                                                            _openSchoolDetail(
                                                          school,
                                                          withHero: true,
                                                        ),
                                                        onLongPress: () =>
                                                            _openSchoolPeekOverlay(
                                                          provider,
                                                          school,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }),
                                              const Padding(
                                                key: Key(
                                                  'home_pilot_data_caption',
                                                ),
                                                padding: EdgeInsets.only(
                                                  top: 6,
                                                  bottom: 4,
                                                ),
                                                child: Text(
                                                  '15 Kab/Kota Lampung • Data diperbarui Operator Sekolah',
                                                  textAlign: TextAlign.center,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    color: AppTheme.textHint,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ),
            ),
          ),

          // 4. Banner Ringkas Komparasi (muncul halus saat 1–2 sekolah dipilih)
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            alignment: Alignment.bottomCenter,
            child: provider.comparedCount > 0
                ? _CompareBottomBanner(
                    comparedSchools: provider.comparedSchools,
                    onClear: provider.clearComparedSchools,
                    onOpenCompare: widget.onNavigateToCompare,
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

/// Compact Location Bar ramping di bagian atas Beranda.
///
/// Menampilkan ikon lokasi, nama lokasi/kabupaten aktif, titik indikator
/// status GPS & Cloud yang ringkas, ketuk untuk ganti wilayah/lokasi, serta
/// tombol ikon **Refresh GPS** dengan target sentuh minimal 48dp.
class _CompactLocationBar extends StatelessWidget {
  const _CompactLocationBar({
    required this.provider,
    required this.onSelectLocation,
    required this.onRefreshGps,
  });

  final SchoolProvider provider;
  final VoidCallback onSelectLocation;
  final VoidCallback onRefreshGps;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isGps = provider.isUsingGps;
    final bool isSavedHome = provider.isUsingSavedHome;
    final bool isCloud = provider.isCloudConnected;
    final Color gpsDotColor = (isGps || isSavedHome)
        ? AppTheme.adaptiveAman(context)
        : AppTheme.adaptiveWaspada(context);
    final Color cloudDotColor = isCloud
        ? AppTheme.adaptiveAman(context)
        : AppTheme.adaptiveTextHint(context);
    final String cloudTooltip = isCloud
        ? 'Data tersambung dan tersimpan otomatis'
        : 'Menggunakan data tersimpan di perangkat';

    final bool isDark = AppTheme.isDark(context);
    final Color iconTint = isDark
        ? AppTheme.darkPrimaryEmerald
        : AppTheme.primaryEmeraldAccent;

    return Container(
      key: const Key('home_compact_location_bar'),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.adaptiveBorder(context),
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Row(
          children: <Widget>[
          Expanded(
            child: Tooltip(
              message: 'Pilih Lokasi Manual',
              child: InkWell(
                key: const Key('home_pick_location_button'),
                onTap: onSelectLocation,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppTheme.minTouchTargetSize,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: iconTint.withValues(
                              alpha: isDark ? 0.14 : 0.10,
                            ),
                            borderRadius: BorderRadius.circular(9.5),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            isSavedHome
                                ? Icons.home_rounded
                                : (isGps
                                    ? Icons.gps_fixed_rounded
                                    : Icons.place_rounded),
                            size: 17,
                            color: iconTint,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      provider.activeLocationTitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: colorScheme.onSurface,
                                        height: 1.2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 16,
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: <Widget>[
                                  _StatusDotLabel(
                                    dotColor: gpsDotColor,
                                    label: isSavedHome
                                        ? 'Rumah'
                                        : (isGps ? 'GPS Aktif' : 'Manual'),
                                    textColor: gpsDotColor,
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    child: Text(
                                      '•',
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: colorScheme.outline,
                                      ),
                                    ),
                                  ),
                                  Flexible(
                                    child: Semantics(
                                      label:
                                          'Status koneksi data: ${isCloud ? 'Online' : 'Mode Lokal'}',
                                      child: Tooltip(
                                        key: const Key(
                                          'home_cloud_status_badge',
                                        ),
                                        message: cloudTooltip,
                                        child: _StatusDotLabel(
                                          dotColor: cloudDotColor,
                                          label: isCloud
                                              ? 'Online'
                                              : 'Mode Lokal',
                                          textColor: isCloud
                                              ? AppTheme.adaptiveAman(context)
                                              : colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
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
              ),
            ),
          ),
          Container(
            width: 1,
            height: 28,
            color: colorScheme.outlineVariant,
          ),
          IconButton(
            key: const Key('home_refresh_gps_button'),
            onPressed: provider.isLoadingLocation ? null : onRefreshGps,
            tooltip: 'Refresh GPS',
            style: IconButton.styleFrom(
              minimumSize: const Size(
                AppTheme.minTouchTargetSize,
                AppTheme.minTouchTargetSize,
              ),
              shape: const RoundedRectangleBorder(),
            ),
            icon: provider.isLoadingLocation
                ? SizedBox(
                    width: 17,
                    height: 17,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colorScheme.secondary,
                    ),
                  )
                : Icon(
                    Icons.my_location_rounded,
                    size: 19,
                    color: AppTheme.adaptiveSecondaryText(context),
                  ),
          ),
        ],
        ),
      ),
    );
  }
}

class _StatusDotLabel extends StatelessWidget {
  const _StatusDotLabel({
    required this.dotColor,
    required this.label,
    required this.textColor,
  });

  final Color dotColor;
  final String label;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: textColor,
              height: 1.15,
            ),
          ),
        ),
      ],
    );
  }
}

/// Sliding Segmented Pill mulus untuk beralih antara mode **Daftar** dan **Peta**
/// menggunakan `AnimatedAlign` + `Curves.easeOutCubic` (`240 ms`, tanpa `Timer`).
class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({
    required this.selectedMode,
    required this.onChanged,
  });

  final HomeViewMode selectedMode;
  final ValueChanged<HomeViewMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);
    final bool isList = selectedMode == HomeViewMode.list;
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Duration duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 240);
    final Color activeText =
        isDark ? AppTheme.darkPrimaryEmerald : AppTheme.primaryEmerald;
    final Color inactiveText = colorScheme.onSurfaceVariant;

    return Container(
      key: const Key('home_view_mode_toggle'),
      width: 136,
      height: AppTheme.minTouchTargetSize,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppTheme.adaptiveElevated(context),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.adaptiveBorder(context),
          width: 1,
        ),
      ),
      child: Stack(
        children: <Widget>[
          // Pil latar aktif yang meluncur mulus
          Positioned.fill(
            child: AnimatedAlign(
              alignment: isList ? Alignment.centerLeft : Alignment.centerRight,
              duration: duration,
              curve: Curves.easeOutCubic,
              child: FractionallySizedBox(
                widthFactor: 0.5,
                heightFactor: 1.0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(11),
                    border: isDark
                        ? Border.all(
                            color: AppTheme.darkBorderColor,
                            width: 0.8,
                          )
                        : null,
                    boxShadow: isDark
                        ? const <BoxShadow>[]
                        : const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x0A0F172A),
                              blurRadius: 6,
                              offset: Offset(0, 1.5),
                            ),
                          ],
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: _SlidingSegmentItem(
                  labelKey: const Key('home_view_mode_list'),
                  icon: isList
                      ? Icons.view_agenda_rounded
                      : Icons.view_agenda_outlined,
                  label: 'Daftar',
                  selected: isList,
                  color: isList ? activeText : inactiveText,
                  duration: duration,
                  onTap: () => onChanged(HomeViewMode.list),
                ),
              ),
              Expanded(
                child: _SlidingSegmentItem(
                  labelKey: const Key('home_view_mode_map'),
                  icon: isList ? Icons.map_outlined : Icons.map_rounded,
                  label: 'Peta',
                  selected: !isList,
                  color: !isList ? activeText : inactiveText,
                  duration: duration,
                  onTap: () => onChanged(HomeViewMode.map),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SlidingSegmentItem extends StatelessWidget {
  const _SlidingSegmentItem({
    required this.labelKey,
    required this.icon,
    required this.label,
    required this.selected,
    required this.color,
    required this.duration,
    required this.onTap,
  });

  final Key labelKey;
  final IconData icon;
  final String label;
  final bool selected;
  final Color color;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: 'Tampilan $label',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(icon, size: 14, color: color),
                  const SizedBox(width: 3.5),
                  AnimatedDefaultTextStyle(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      letterSpacing: -0.1,
                      color: color,
                    ),
                    child: Text(label, key: labelKey),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RegionFilterChip extends StatelessWidget {
  const _RegionFilterChip({
    required this.selectedKabupaten,
    required this.isFiltered,
    required this.onTap,
    required this.onClear,
  });

  final String selectedKabupaten;
  final bool isFiltered;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final String displayLabel = isFiltered
        ? LampungRegions.shortLabel(selectedKabupaten)
        : 'Semua Wilayah';

    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 196),
      child: Material(
        color: isFiltered ? colorScheme.primaryContainer : theme.cardColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
          side: BorderSide(
            color:
                isFiltered ? colorScheme.primary : colorScheme.outlineVariant,
            width: isFiltered ? 1.3 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('home_region_filter_button'),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(11, 7, isFiltered ? 4 : 8, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  isFiltered
                      ? Icons.location_city_rounded
                      : Icons.public_rounded,
                  size: 15,
                  color: isFiltered
                      ? colorScheme.onPrimaryContainer
                      : colorScheme.primary,
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    displayLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: isFiltered
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurface,
                    ),
                  ),
                ),
                const SizedBox(width: 2),
                if (isFiltered)
                  Tooltip(
                    message: 'Tampilkan Semua Lampung',
                    child: GestureDetector(
                      key: const Key('home_region_filter_clear'),
                      onTap: onClear,
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Icon(
                          Icons.close_rounded,
                          size: 15,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  )
                else
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 16,
                    color: colorScheme.onSurfaceVariant,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetSectionHeader extends StatelessWidget {
  const _SheetSectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: AppTheme.primaryDark,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
            ),
      ),
    );
  }
}

class _CompareBottomBanner extends StatelessWidget {
  const _CompareBottomBanner({
    required this.comparedSchools,
    required this.onClear,
    required this.onOpenCompare,
  });

  final List<SchoolModel> comparedSchools;
  final VoidCallback onClear;
  final VoidCallback? onOpenCompare;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final int count = comparedSchools.length;
    final String selectedNames =
        comparedSchools.map((SchoolModel s) => s.namaSekolah).join(' vs ');
    final String subtitle = count == SchoolProvider.maxCompareSchools
        ? 'Siap dibandingkan'
        : 'Tambah 1 sekolah lagi';

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        border: Border(
          top: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
        boxShadow: AppTheme.adaptiveStickyShadow(context),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count/${SchoolProvider.maxCompareSchools}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  selectedNames,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onClear,
            tooltip: 'Hapus pilihan',
            icon: Icon(
              Icons.close_rounded,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          FilledButton(
            onPressed: onOpenCompare,
            style: FilledButton.styleFrom(
              minimumSize: const Size(
                AppTheme.minTouchTargetSize,
                AppTheme.minTouchTargetSize,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            child: const Text('Bandingkan'),
          ),
        ],
      ),
    );
  }
}

class _LoadingSchoolsView extends StatelessWidget {
  const _LoadingSchoolsView();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: <Widget>[
          const CircularProgressIndicator(color: AppTheme.primaryBlue),
          const SizedBox(height: 14),
          Text(
            'Memuat daftar sekolah...',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textSecondary,
                ),
          ),
        ],
      ),
    );
  }
}

class _ErrorSchoolsView extends StatelessWidget {
  const _ErrorSchoolsView({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 16),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: <Widget>[
            const Icon(
              Icons.cloud_off_rounded,
              size: 44,
              color: AppTheme.statusBerisiko,
            ),
            const SizedBox(height: 12),
            Text(
              'Gagal Memuat Sekolah',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Coba Lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptySchoolsView extends StatelessWidget {
  const _EmptySchoolsView({
    super.key,
    required this.hasActiveFilters,
    required this.searchQuery,
    required this.selectedJenjang,
    required this.selectedKabupaten,
    required this.onResetFilters,
  });

  final bool hasActiveFilters;
  final String searchQuery;
  final String selectedJenjang;
  final String selectedKabupaten;
  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String trimmedQuery = searchQuery.trim();
    final bool hasKabFilter =
        selectedKabupaten != SchoolProvider.filterSemuaLampung;
    final String regionSuffix = hasKabFilter
        ? ' di ${LampungRegions.shortLabel(selectedKabupaten)}'
        : '';

    final String detailMessage = trimmedQuery.isNotEmpty
        ? 'Tidak ada hasil untuk "$trimmedQuery"$regionSuffix.'
        : (selectedJenjang != SchoolProvider.filterSemua
            ? 'Belum ada sekolah $selectedJenjang$regionSuffix.'
            : (hasKabFilter
                ? 'Belum ada data sekolah$regionSuffix.'
                : 'Tarik ke bawah untuk memuat ulang.'));

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 16),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: const BoxDecoration(
                color: AppTheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_off_rounded,
                size: 32,
                color: AppTheme.primaryBlue,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Sekolah Tidak Ditemukan',
              style: theme.textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            Text(
              detailMessage,
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            if (hasActiveFilters) ...<Widget>[
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: onResetFilters,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('Reset Filter'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
