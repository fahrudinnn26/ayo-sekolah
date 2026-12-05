import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/external_launcher_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/cloud_status_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/school_card.dart';
import 'package:ayo_sekolah/presentation/widgets/school_map_preview_sheet.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_map_widget.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Mode tampilan halaman Beranda: daftar kartu sekolah atau peta radar zonasi.
enum HomeViewMode { list, map }

/// Layar 1 — Beranda & Radar Sekolah se-Provinsi Lampung.
///
/// Menampilkan status lokasi aktif (GPS dengan deteksi kabupaten terdekat atau
/// titik manual 15 Kabupaten/Kota Lampung & 7 Kecamatan Bandar Lampung),
/// pencarian sekolah, filter **Wilayah (15 Kab/Kota)** hemat kuota Firestore,
/// filter jenjang (`Semua`, `SD`, `SMP`, `SMA`, `SMK`), toggle tampilan
/// **Daftar | Peta** interaktif radar zonasi beserta preview bottom sheet,
/// serta banner ringkas komparasi.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onNavigateToCompare,
    this.onStartSandboxSimulation,
    this.initialViewMode = HomeViewMode.list,
    this.enableNetworkTiles = true,
    this.launcherService = const ExternalLauncherService(),
  });

  /// Callback untuk langsung berpindah ke tab Komparasi.
  final VoidCallback? onNavigateToCompare;

  /// Callback saat pengguna menekan "Simulasi Daftar di Sekolah Ini" di detail.
  final ValueChanged<SchoolModel>? onStartSandboxSimulation;

  /// Mode tampilan awal (default [HomeViewMode.list]).
  final HomeViewMode initialViewMode;

  /// Mengaktifkan pemuatan ubin peta jaringan pada [ZonasiMapWidget].
  ///
  /// Setel ke `false` pada `flutter test` agar bebas request HTTP nyata.
  final bool enableNetworkTiles;

  /// Layanan peluncur tautan eksternal untuk rute Google Maps dari preview peta.
  final ExternalLauncherService launcherService;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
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

  void _setViewMode(HomeViewMode mode, SchoolProvider provider) {
    if (_viewMode == mode) return;
    setState(() {
      _viewMode = mode;
      if (mode == HomeViewMode.list) {
        _isMapReady = false;
        _pendingCameraCenter = null;
        _pendingCameraZoom = null;
      } else {
        _isMapReady = false;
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
    await provider.loadSchools();
  }

  Future<void> _handleRefreshGps(SchoolProvider provider) async {
    final LocationResult result = await provider.detectUserLocation();
    if (!mounted) return;

    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final String snackMessage = result.isSuccess &&
            provider.detectedGpsKabupaten != null
        ? 'GPS aktif • Wilayah terdekat: ${provider.detectedGpsKabupaten}.'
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

  void _openSchoolDetail(SchoolModel school) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => SchoolDetailScreen(
          school: school,
          onStartSandboxSimulation: widget.onStartSandboxSimulation,
          launcherService: widget.launcherService,
          enableNetworkTiles: widget.enableNetworkTiles,
        ),
      ),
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
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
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
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Filter Wilayah Lampung',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Pilih Kabupaten/Kota untuk menampilkan sekolah '
                            'di wilayah tersebut dengan query hemat kuota.',
                            style: theme.textTheme.bodySmall,
                          ),
                          const SizedBox(height: 12),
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
                        padding: const EdgeInsets.symmetric(vertical: 8),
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

                          return ListTile(
                            key: Key('region_filter_option_$option'),
                            selected: isSelected,
                            selectedTileColor: AppTheme.primaryContainer
                                .withValues(alpha: 0.45),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppTheme.primaryBlue
                                    : (isAll
                                        ? AppTheme.secondaryContainer
                                        : AppTheme.surfaceBackground),
                                borderRadius: BorderRadius.circular(10),
                                border: isSelected || isAll
                                    ? null
                                    : Border.all(color: AppTheme.dividerColor),
                              ),
                              child: Icon(
                                isAll
                                    ? Icons.public_rounded
                                    : Icons.location_city_rounded,
                                color: isSelected
                                    ? Colors.white
                                    : (isAll
                                        ? AppTheme.secondaryDark
                                        : AppTheme.primaryBlue),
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
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                if (isNearestGps)
                                  Container(
                                    margin: const EdgeInsets.only(left: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.statusAmanBackground,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Text(
                                      'Terdekat GPS',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.statusAman,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            subtitle: Text(
                              isAll
                                  ? 'Tampilkan seluruh 15 Kabupaten/Kota se-Provinsi Lampung'
                                  : 'Pusat wilayah: ${region?.ibukota ?? '-'}',
                            ),
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppTheme.primaryBlue,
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

  /// Membuka pemilih **Lokasi Acuan Manual** mencakup:
  /// - Deteksi GPS perangkat (+ info kabupaten terdekat otomatis)
  /// - 7 Kecamatan detail di Kota Bandar Lampung
  /// - 15 Kabupaten/Kota di Provinsi Lampung
  Future<void> _showLocationPickerSheet(SchoolProvider provider) async {
    final List<MapEntry<String, KoordinatLokasi>> kecamatanEntries =
        PpdbConstants.koordinatFallbackKecamatan.entries.toList();
    const List<LampungRegion> lampungRegions = LampungRegions.regions;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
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
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Pilih Lokasi Manual',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Pilih titik acuan jarak zonasi dari 15 Kabupaten/Kota '
                        'Provinsi Lampung atau 7 Kecamatan di Kota Bandar Lampung.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    children: <Widget>[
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
                          'Deteksi Lokasi GPS Perangkat',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          provider.isUsingGps &&
                                  provider.detectedGpsKabupaten != null
                              ? 'Aktif • Terdekat: ${provider.detectedGpsKabupaten}'
                              : 'Gunakan titik GPS terkini & deteksi kabupaten terdekat',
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
                        title: 'Kecamatan — Kota Bandar Lampung (7 Titik)',
                      ),
                      ...kecamatanEntries.map(
                        (MapEntry<String, KoordinatLokasi> entry) {
                          final String kecamatan = entry.key;
                          final KoordinatLokasi coord = entry.value;
                          final bool isSelected = !provider.isUsingGps &&
                              provider.selectedManualKecamatan == kecamatan;

                          return ListTile(
                            selected: isSelected,
                            selectedTileColor: AppTheme.primaryContainer
                                .withValues(alpha: 0.45),
                            leading: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppTheme.primaryBlue
                                    : AppTheme.surfaceBackground,
                                borderRadius: BorderRadius.circular(10),
                                border: isSelected
                                    ? null
                                    : Border.all(color: AppTheme.dividerColor),
                              ),
                              child: Icon(
                                Icons.place_outlined,
                                color: isSelected
                                    ? Colors.white
                                    : AppTheme.primaryBlue,
                                size: 20,
                              ),
                            ),
                            title: Text(
                              'Kecamatan $kecamatan',
                              style: TextStyle(
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              'Bandar Lampung • ${coord.latitude.toStringAsFixed(4)}, '
                              '${coord.longitude.toStringAsFixed(4)}',
                            ),
                            trailing: isSelected
                                ? const Icon(
                                    Icons.check_circle_rounded,
                                    color: AppTheme.primaryBlue,
                                  )
                                : null,
                            onTap: () {
                              provider.setFallbackKecamatan(kecamatan);
                              Navigator.of(sheetContext).pop();
                              _showLocationChangedSnackBar(
                                'Titik lokasi diubah ke Kecamatan $kecamatan.',
                              );
                            },
                          );
                        },
                      ),
                      const _SheetSectionHeader(
                        title: '15 Kabupaten / Kota — Provinsi Lampung',
                      ),
                      ...lampungRegions.map((LampungRegion region) {
                        final bool isSelected = !provider.isUsingGps &&
                            provider.selectedManualKecamatan == null &&
                            provider.selectedManualKabupaten == region.nama;

                        return ListTile(
                          key: Key('manual_location_${region.nama}'),
                          selected: isSelected,
                          selectedTileColor:
                              AppTheme.primaryContainer.withValues(alpha: 0.45),
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppTheme.primaryBlue
                                  : AppTheme.surfaceBackground,
                              borderRadius: BorderRadius.circular(10),
                              border: isSelected
                                  ? null
                                  : Border.all(color: AppTheme.dividerColor),
                            ),
                            child: Icon(
                              Icons.location_city_rounded,
                              color: isSelected
                                  ? Colors.white
                                  : AppTheme.primaryBlue,
                              size: 20,
                            ),
                          ),
                          title: Text(
                            region.nama,
                            style: TextStyle(
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          subtitle: Text(
                            'Pusat: ${region.ibukota} • '
                            '${region.latitude.toStringAsFixed(4)}, '
                            '${region.longitude.toStringAsFixed(4)}',
                          ),
                          trailing: isSelected
                              ? const Icon(
                                  Icons.check_circle_rounded,
                                  color: AppTheme.primaryBlue,
                                )
                              : null,
                          onTap: () {
                            provider.setFallbackKabupaten(region.nama);
                            Navigator.of(sheetContext).pop();
                            _showLocationChangedSnackBar(
                              'Titik lokasi diubah ke ${region.nama}.',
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

  Widget _buildJenjangFilterRow(
    SchoolProvider provider, {
    double height = 48,
    bool compact = false,
  }) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: SchoolProvider.daftarFilterJenjang.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int index) {
          final String jenjang = SchoolProvider.daftarFilterJenjang[index];
          final bool isSelected = provider.selectedJenjang == jenjang;

          return ChoiceChip(
            label: Text(jenjang),
            selected: isSelected,
            showCheckmark: false,
            visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
            materialTapTargetSize: compact
                ? MaterialTapTargetSize.shrinkWrap
                : MaterialTapTargetSize.padded,
            backgroundColor: AppTheme.surfaceCard,
            selectedColor: AppTheme.primaryBlue,
            side: BorderSide(
              color: isSelected ? AppTheme.primaryBlue : AppTheme.borderColor,
            ),
            labelStyle: TextStyle(
              fontSize: compact ? 12.5 : 13,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : AppTheme.textPrimary,
            ),
            onSelected: (_) => provider.setJenjangFilter(jenjang),
          );
        },
      ),
    );
  }

  Widget _buildMapModeBody(
    SchoolProvider provider,
    List<SchoolModel> schools,
    bool hasActiveFilters,
  ) {
    final ({LatLng center, double zoom}) initialTarget =
        _resolveMapCameraTarget(provider, schools);

    return Column(
      children: <Widget>[
        Container(
          color: AppTheme.surfaceCard,
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              // Baris 1: Toggle Daftar | Peta + Lokasi aktif ringkas
              Row(
                children: <Widget>[
                  Expanded(
                    child: InkWell(
                      onTap: () => _showLocationPickerSheet(provider),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.surfaceBackground,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppTheme.dividerColor),
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              provider.isUsingGps
                                  ? Icons.gps_fixed_rounded
                                  : Icons.place_rounded,
                              size: 15,
                              color: provider.isUsingGps
                                  ? AppTheme.statusAman
                                  : AppTheme.primaryBlue,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                provider.activeLocationTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 16,
                              color: AppTheme.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Tooltip(
                    message: 'Refresh GPS',
                    child: InkWell(
                      onTap: provider.isLoadingLocation
                          ? null
                          : () => _handleRefreshGps(provider),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: AppTheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        alignment: Alignment.center,
                        child: provider.isLoadingLocation
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.secondaryDark,
                                ),
                              )
                            : const Icon(
                                Icons.my_location_rounded,
                                size: 17,
                                color: AppTheme.secondaryDark,
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _ViewModeToggle(
                    selectedMode: _viewMode,
                    compact: true,
                    onChanged: (HomeViewMode mode) =>
                        _setViewMode(mode, provider),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Baris 2: Pencarian + Filter Wilayah ringkas
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 11,
                    child: SizedBox(
                      height: 38,
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onChanged: provider.setSearchQuery,
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: 'Cari sekolah / NPSN...',
                          hintStyle: const TextStyle(fontSize: 12.5),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 18,
                            color: AppTheme.primaryBlue,
                          ),
                          prefixIconConstraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          suffixIcon: provider.searchQuery.isNotEmpty
                              ? IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    provider.setSearchQuery('');
                                  },
                                  tooltip: 'Hapus pencarian',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(
                                    minWidth: 30,
                                    minHeight: 30,
                                  ),
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    size: 16,
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 9,
                    child: _RegionFilterSelector(
                      selectedKabupaten: provider.selectedKabupaten,
                      isFiltered: provider.isKabupatenFiltered,
                      compact: true,
                      onTap: () => _showKabupatenFilterSheet(provider),
                      onClear: () => provider
                          .selectKabupaten(SchoolProvider.filterSemuaLampung),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Baris 3: Filter chip jenjang ringkas
              _buildJenjangFilterRow(
                provider,
                height: 36,
                compact: true,
              ),
            ],
          ),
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
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryBlue.withValues(alpha: 0.92),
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
                            fontSize: 11,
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
                          color: Colors.white.withValues(alpha: 0.96),
                          elevation: 2,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side:
                                const BorderSide(color: AppTheme.dividerColor),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: Row(
                              children: <Widget>[
                                const Icon(
                                  Icons.search_off_rounded,
                                  size: 18,
                                  color: AppTheme.textSecondary,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    'Tidak ada sekolah pada filter aktif.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                if (hasActiveFilters)
                                  TextButton(
                                    onPressed: () =>
                                        _handleResetFilters(provider),
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(0, 32),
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

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            const Text('Ayo Sekolah'),
            Text(
              'Radar Zonasi • ${provider.activeHeaderRegionLabel}',
              key: const Key('home_header_region_subtitle'),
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
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: _viewMode == HomeViewMode.map
                ? _buildMapModeBody(provider, schools, hasActiveFilters)
                : RefreshIndicator(
                    color: AppTheme.primaryBlue,
                    onRefresh: () => _handleRefreshList(provider),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                      children: <Widget>[
                        // 1. Header Lokasi Aktif (GPS / Lokasi Manual Provinsi & Kecamatan)
                        _ActiveLocationCard(
                          provider: provider,
                          onSelectLocation: () =>
                              _showLocationPickerSheet(provider),
                          onRefreshGps: () => _handleRefreshGps(provider),
                        ),
                        const SizedBox(height: 14),

                        // 2. Search Bar Nama Sekolah / Wilayah / NPSN
                        TextField(
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          onChanged: provider.setSearchQuery,
                          decoration: InputDecoration(
                            hintText:
                                'Cari nama sekolah, kabupaten, atau NPSN...',
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: AppTheme.primaryBlue,
                            ),
                            suffixIcon: provider.searchQuery.isNotEmpty
                                ? IconButton(
                                    onPressed: () {
                                      _searchController.clear();
                                      provider.setSearchQuery('');
                                    },
                                    tooltip: 'Hapus pencarian',
                                    icon: const Icon(Icons.close_rounded),
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // 3. Pemilih Wilayah (15 Kabupaten/Kota Lampung)
                        _RegionFilterSelector(
                          selectedKabupaten: provider.selectedKabupaten,
                          isFiltered: provider.isKabupatenFiltered,
                          onTap: () => _showKabupatenFilterSheet(provider),
                          onClear: () => provider.selectKabupaten(
                            SchoolProvider.filterSemuaLampung,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // 4. Deretan Filter Chip Jenjang
                        _buildJenjangFilterRow(provider),
                        const SizedBox(height: 10),

                        if (provider.isLoadingSchools &&
                            provider.allSchools.isNotEmpty) ...<Widget>[
                          ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: const LinearProgressIndicator(
                              minHeight: 3,
                              color: AppTheme.primaryBlue,
                              backgroundColor: AppTheme.primaryContainer,
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],

                        // 5. Bar Ringkasan Jumlah, Urutan, & Toggle Daftar | Peta
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    '${schools.length} sekolah ditemukan',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(color: AppTheme.textPrimary),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const Icon(
                                        Icons.near_me_outlined,
                                        size: 13,
                                        color: AppTheme.secondaryGreen,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          'Urut: Terdekat',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                fontSize: 11.5,
                                                color: AppTheme.secondaryDark,
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            _ViewModeToggle(
                              selectedMode: _viewMode,
                              compact: true,
                              onChanged: (HomeViewMode mode) =>
                                  _setViewMode(mode, provider),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        // 6. Konten Daftar Sekolah (Loading / Error / Empty / Data)
                        if (provider.isLoadingSchools &&
                            provider.allSchools.isEmpty)
                          const _LoadingSchoolsView()
                        else if (provider.errorMessage != null &&
                            provider.allSchools.isEmpty)
                          _ErrorSchoolsView(
                            message: provider.errorMessage!,
                            onRetry: () => provider.loadSchools(),
                          )
                        else if (schools.isEmpty)
                          _EmptySchoolsView(
                            hasActiveFilters: hasActiveFilters,
                            searchQuery: provider.searchQuery,
                            selectedJenjang: provider.selectedJenjang,
                            selectedKabupaten: provider.selectedKabupaten,
                            onResetFilters: () => _handleResetFilters(provider),
                          )
                        else ...<Widget>[
                          ...schools.map((SchoolModel school) {
                            final double jarakMeter =
                                provider.getDistanceMeters(school);
                            return SchoolCard(
                              key: ValueKey<String>(school.idSchool),
                              school: school,
                              jarakMeter: jarakMeter,
                              onTap: () => _openSchoolDetail(school),
                            );
                          }),
                          const Padding(
                            key: Key('home_pilot_data_caption'),
                            padding: EdgeInsets.only(top: 12, bottom: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 14,
                                  color: AppTheme.textSecondary,
                                ),
                                SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Cakupan 15 Kab/Kota Provinsi Lampung • '
                                    'Data dapat diperbarui real-time oleh Operator Sekolah',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: AppTheme.textSecondary,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),

          // 7. Banner Ringkas Komparasi (muncul jika 1 atau 2 sekolah dipilih)
          if (provider.comparedCount > 0)
            _CompareBottomBanner(
              comparedSchools: provider.comparedSchools,
              onClear: provider.clearComparedSchools,
              onOpenCompare: widget.onNavigateToCompare,
            ),
        ],
      ),
    );
  }
}

class _ViewModeToggle extends StatelessWidget {
  const _ViewModeToggle({
    required this.selectedMode,
    required this.onChanged,
    this.compact = false,
  });

  final HomeViewMode selectedMode;
  final ValueChanged<HomeViewMode> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<HomeViewMode>(
      key: const Key('home_view_mode_toggle'),
      showSelectedIcon: false,
      expandedInsets: compact ? null : EdgeInsets.zero,
      style: ButtonStyle(
        visualDensity:
            compact ? VisualDensity.compact : const VisualDensity(vertical: -1),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: WidgetStatePropertyAll<Size>(
          Size(0, compact ? 36 : 44),
        ),
        padding: WidgetStatePropertyAll<EdgeInsetsGeometry>(
          EdgeInsets.symmetric(
            horizontal: compact ? 8 : 14,
            vertical: compact ? 4 : 10,
          ),
        ),
        shape: WidgetStatePropertyAll<OutlinedBorder>(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        side: const WidgetStatePropertyAll<BorderSide>(
          BorderSide(color: AppTheme.borderColor),
        ),
        backgroundColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) {
            if (states.contains(WidgetState.selected)) {
              return AppTheme.primaryBlue;
            }
            return AppTheme.surfaceCard;
          },
        ),
        foregroundColor: WidgetStateProperty.resolveWith<Color>(
          (Set<WidgetState> states) {
            if (states.contains(WidgetState.selected)) {
              return Colors.white;
            }
            return AppTheme.textPrimary;
          },
        ),
        textStyle: WidgetStatePropertyAll<TextStyle>(
          TextStyle(
            fontSize: compact ? 12 : 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      segments: <ButtonSegment<HomeViewMode>>[
        ButtonSegment<HomeViewMode>(
          value: HomeViewMode.list,
          icon: Icon(Icons.view_list_rounded, size: compact ? 16 : 18),
          label: const Text(
            'Daftar',
            key: Key('home_view_mode_list'),
          ),
        ),
        ButtonSegment<HomeViewMode>(
          value: HomeViewMode.map,
          icon: Icon(Icons.map_rounded, size: compact ? 16 : 18),
          label: const Text(
            'Peta',
            key: Key('home_view_mode_map'),
          ),
        ),
      ],
      selected: <HomeViewMode>{selectedMode},
      onSelectionChanged: (Set<HomeViewMode> selection) {
        if (selection.isNotEmpty) {
          onChanged(selection.first);
        }
      },
    );
  }
}

class _RegionFilterSelector extends StatelessWidget {
  const _RegionFilterSelector({
    required this.selectedKabupaten,
    required this.isFiltered,
    required this.onTap,
    required this.onClear,
    this.compact = false,
  });

  final String selectedKabupaten;
  final bool isFiltered;
  final VoidCallback onTap;
  final VoidCallback onClear;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final String displayLabel = isFiltered
        ? LampungRegions.shortLabel(selectedKabupaten)
        : (compact ? 'Semua Lampung' : 'Semua Lampung (15 Kab/Kota)');

    return Material(
      color: isFiltered ? AppTheme.primaryContainer : AppTheme.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isFiltered ? AppTheme.primaryBlue : AppTheme.borderColor,
          width: isFiltered ? 1.4 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('home_region_filter_button'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: compact ? 38 : AppTheme.minTouchTargetSize,
          ),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 8 : 12,
              vertical: compact ? 4 : 8,
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  isFiltered
                      ? Icons.location_city_rounded
                      : Icons.public_rounded,
                  size: compact ? 16 : 18,
                  color:
                      isFiltered ? AppTheme.primaryDark : AppTheme.primaryBlue,
                ),
                SizedBox(width: compact ? 5 : 8),
                if (!compact) ...<Widget>[
                  Text(
                    'Wilayah:',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: isFiltered
                          ? AppTheme.primaryDark
                          : AppTheme.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: Text(
                    displayLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 12 : 13,
                      fontWeight: FontWeight.w700,
                      color: isFiltered
                          ? AppTheme.primaryDark
                          : AppTheme.textPrimary,
                    ),
                  ),
                ),
                if (isFiltered)
                  IconButton(
                    key: const Key('home_region_filter_clear'),
                    onPressed: onClear,
                    tooltip: 'Tampilkan Semua Lampung',
                    padding: EdgeInsets.zero,
                    constraints: BoxConstraints(
                      minWidth: compact ? 24 : 32,
                      minHeight: compact ? 24 : 32,
                    ),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.close_rounded,
                      size: compact ? 16 : 18,
                      color: AppTheme.primaryDark,
                    ),
                  )
                else
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: compact ? 17 : 20,
                    color: AppTheme.textSecondary,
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

class _ActiveLocationCard extends StatelessWidget {
  const _ActiveLocationCard({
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
    final bool isGps = provider.isUsingGps;
    final Color statusFg =
        isGps ? AppTheme.statusAman : AppTheme.statusWaspada;
    final Color statusBg =
        isGps ? AppTheme.statusAmanBackground : AppTheme.statusWaspadaBackground;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isGps
                        ? AppTheme.secondaryContainer
                        : AppTheme.primaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    isGps
                        ? Icons.gps_fixed_rounded
                        : Icons.location_city_rounded,
                    color: isGps ? AppTheme.secondaryDark : AppTheme.primaryBlue,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              isGps ? 'GPS Aktif' : 'Lokasi Manual',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: statusFg,
                              ),
                            ),
                          ),
                          CloudStatusBadge(
                            key: const Key('home_cloud_status_badge'),
                            isCloudConnected: provider.isCloudConnected,
                            projectId: provider.firebaseProjectId,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        provider.activeLocationTitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Titik acuan: '
                        '${provider.currentLocation.latitude.toStringAsFixed(4)}, '
                        '${provider.currentLocation.longitude.toStringAsFixed(4)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('home_pick_location_button'),
                    onPressed: onSelectLocation,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(
                        AppTheme.minTouchTargetSize,
                        AppTheme.minTouchTargetSize,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    icon: const Icon(Icons.map_outlined, size: 18),
                    label: const Text(
                      'Pilih Lokasi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed:
                        provider.isLoadingLocation ? null : onRefreshGps,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.secondaryGreen,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(
                        AppTheme.minTouchTargetSize,
                        AppTheme.minTouchTargetSize,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    icon: provider.isLoadingLocation
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.my_location_rounded, size: 18),
                    label: Text(
                      provider.isLoadingLocation
                          ? 'Mendeteksi...'
                          : 'Refresh GPS',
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
    final int count = comparedSchools.length;
    final String selectedNames =
        comparedSchools.map((SchoolModel s) => s.namaSekolah).join(' vs ');
    final String subtitle = count == SchoolProvider.maxCompareSchools
        ? '2 sekolah siap dibandingkan di Smart Advisor'
        : 'Pilih 1 sekolah lagi atau langsung buka Komparasi';

    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceCard,
        border: Border(
          top: BorderSide(color: AppTheme.primaryBlue, width: 1.5),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x140F172A),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: AppTheme.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              '$count/${SchoolProvider.maxCompareSchools}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: AppTheme.primaryDark,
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
            tooltip: 'Hapus pilihan komparasi',
            icon: const Icon(
              Icons.close_rounded,
              color: AppTheme.textSecondary,
            ),
          ),
          FilledButton(
            onPressed: onOpenCompare,
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.primaryBlue,
              foregroundColor: Colors.white,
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
          const SizedBox(height: 16),
          Text(
            'Memuat daftar sekolah Provinsi Lampung...',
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
              size: 48,
              color: AppTheme.statusBerisiko,
            ),
            const SizedBox(height: 12),
            Text(
              'Gagal Memuat Data Sekolah',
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
    final String regionSuffix = hasKabFilter ? ' di $selectedKabupaten' : '';

    String detailMessage;
    if (trimmedQuery.isNotEmpty &&
        selectedJenjang != SchoolProvider.filterSemua) {
      detailMessage =
          'Tidak ditemukan sekolah jenjang $selectedJenjang$regionSuffix yang '
          'cocok dengan "$trimmedQuery". Coba kata kunci lain atau ubah filter.';
    } else if (trimmedQuery.isNotEmpty) {
      detailMessage =
          'Tidak ditemukan sekolah$regionSuffix yang cocok dengan '
          '"$trimmedQuery". Pastikan ejaan sudah sesuai atau reset pencarian.';
    } else if (selectedJenjang != SchoolProvider.filterSemua) {
      detailMessage =
          'Belum ada data sekolah untuk jenjang $selectedJenjang$regionSuffix '
          'saat ini.';
    } else if (hasKabFilter) {
      detailMessage =
          'Belum ada data sekolah yang terdaftar di $selectedKabupaten saat ini.';
    } else {
      detailMessage =
          'Belum ada data sekolah yang tersedia. Tarik ke bawah untuk memuat ulang.';
    }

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
                size: 36,
                color: AppTheme.primaryBlue,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Sekolah Tidak Ditemukan',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              detailMessage,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: AppTheme.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            if (hasActiveFilters) ...<Widget>[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onResetFilters,
                icon: const Icon(Icons.restart_alt_rounded),
                label: const Text('Reset Pencarian & Filter'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
