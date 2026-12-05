import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/map_tile_constants.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Pesan overlay ringan yang ditampilkan di atas peta ketika perangkat offline.
const String kMapOfflineOverlayMessage =
    'Mode Offline — Peta membutuhkan koneksi internet untuk memuat ubin peta';

/// Widget peta interaktif **Radar Zonasi** berbasis `flutter_map` (OpenStreetMap
/// resmi, Esri World Street Map, & Citra Satelit Esri World Imagery) bebas API
/// Key dengan `latlong2`.
///
/// Fitur utama:
/// - `TileLayer` multi-layer ([MapLayerType.osm], [MapLayerType.street],
///   [MapLayerType.satellite]), dibungkus parameter [enableNetworkTiles] agar
///   aman saat pengujian widget tanpa koneksi internet nyata.
/// - `CircleLayer` radius **800 m** (hijau — *Sangat Aman*) dan **1.500 m**
///   (oranye — *Waspada*) dengan `useRadiusInMeter: true` berpusat di
///   ([userLat], [userLng]).
/// - `MarkerLayer` titik lokasi aktif pengguna serta pin sekolah adaptif
///   sesuai status zonasi lengkap dengan label ringkas jenjang (`SD`/`SMP`/`SMA`/`SMK`).
/// - Kontrol mengambang: legenda mini di pojok kiri atas, tombol **Layers**
///   (pengalih Peta Jalan / Peta Bersih / Satelit), **Zoom In (+)**,
///   **Zoom Out (-)**, dan **Fokus Lokasi Saya (Recenter)** di pojok kanan bawah.
/// - Overlay informatif otomatis saat `ConnectivityProvider.isOnline == false`.
class ZonasiMapWidget extends StatefulWidget {
  const ZonasiMapWidget({
    super.key,
    required this.userLat,
    required this.userLng,
    required this.schools,
    this.onSchoolSelected,
    this.mapController,
    this.initialCenterLat,
    this.initialCenterLng,
    this.initialZoom = 13.5,
    this.recenterZoom = 14.0,
    this.minZoom = 6.5,
    this.maxZoom = 18.0,
    this.initialLayer,
    this.onLayerChanged,
    this.enableNetworkTiles = true,
    this.showZonasiCircles = true,
    this.showUserMarker = true,
    this.showLegend = true,
    this.showControls = true,
    this.showLayerSwitcher = true,
    this.showAttribution = true,
    this.interactive = true,
    this.highlightedSchoolId,
    this.onRecenter,
    this.onMapReady,
    this.onTapMap,
  });

  /// Template URL ubin peta bawaan (OpenStreetMap resmi, tanpa subdomain).
  static const String tileUrlTemplate = MapTileConstants.osmUrlTemplate;

  /// User-Agent package name aplikasi sesuai `applicationId` Android.
  static const String userAgentPackageName =
      MapTileConstants.userAgentPackageName;

  /// Radius lingkaran zonasi **Sangat Aman** dalam meter (`800 m`).
  static const double safeZoneRadiusMeters =
      PpdbConstants.batasJarakSangatAmanMeter;

  /// Radius lingkaran zonasi **Waspada** dalam meter (`1.500 m`).
  static const double warningZoneRadiusMeters =
      PpdbConstants.batasJarakWaspadaMeter;

  /// Lintang titik lokasi aktif pengguna.
  final double userLat;

  /// Bujur titik lokasi aktif pengguna.
  final double userLng;

  /// Daftar sekolah yang akan ditampilkan sebagai marker pin pada peta.
  final List<SchoolModel> schools;

  /// Callback ketika marker pin sekolah diketuk.
  final ValueChanged<SchoolModel>? onSchoolSelected;

  /// Controller opsional agar layar pemanggil dapat menggeser kamera peta.
  final MapController? mapController;

  /// Lintang pusat kamera awal. Jika `null`, otomatis memakai [userLat].
  final double? initialCenterLat;

  /// Bujur pusat kamera awal. Jika `null`, otomatis memakai [userLng].
  final double? initialCenterLng;

  /// Level zoom awal peta.
  final double initialZoom;

  /// Level zoom saat tombol **Fokus Lokasi Saya (Recenter)** ditekan.
  final double recenterZoom;

  /// Batas zoom minimal.
  final double minZoom;

  /// Batas zoom maksimal.
  final double maxZoom;

  /// Layer ubin peta awal (jika `null`, menggunakan [MapTileConstants.defaultLayer]).
  final MapLayerType? initialLayer;

  /// Callback opsional ketika pengguna mengganti mode tampilan peta.
  final ValueChanged<MapLayerType>? onLayerChanged;

  /// Mengaktifkan pemuatan ubin peta jaringan (`TileLayer`).
  ///
  /// Setel ke `false` pada `flutter test` agar tidak memicu request HTTP nyata.
  final bool enableNetworkTiles;

  /// Menampilkan lingkaran radius zonasi `800 m` dan `1.500 m`.
  final bool showZonasiCircles;

  /// Menampilkan marker titik lokasi aktif pengguna.
  final bool showUserMarker;

  /// Menampilkan legenda mini (`<=800m`, `<=1.5km`, `>1.5km`) di pojok kiri atas.
  final bool showLegend;

  /// Menampilkan tombol kontrol Layers, Zoom In (+), Zoom Out (-), dan Recenter.
  final bool showControls;

  /// Menampilkan tombol pengalih mode peta (OSM / Bersih / Satelit) di atas zoom.
  final bool showLayerSwitcher;

  /// Menampilkan atribusi penyedia ubin peta aktif di pojok kiri bawah.
  final bool showAttribution;

  /// Mengaktifkan gesture pan/pinch-zoom pada peta.
  final bool interactive;

  /// ID sekolah yang ditonjolkan (misalnya pada mini-map / detail sekolah).
  final String? highlightedSchoolId;

  /// Callback kustom saat tombol **Fokus Lokasi Saya** ditekan.
  final VoidCallback? onRecenter;

  /// Callback saat peta selesai di-render dan siap menerima perintah kamera.
  final VoidCallback? onMapReady;

  /// Callback opsional saat area kosong peta diketuk.
  final VoidCallback? onTapMap;

  /// Mengembalikan warna pin sekolah yang kontras sesuai [StatusZonasi].
  static Color markerColorForStatus(StatusZonasi status) {
    switch (status) {
      case StatusZonasi.sangatAman:
        return AppTheme.statusAman;
      case StatusZonasi.waspada:
        return const Color(0xFFEA580C);
      case StatusZonasi.berisiko:
        return AppTheme.statusBerisiko;
    }
  }

  /// Membaca status konektivitas secara aman tanpa melempar error jika widget
  /// diuji terpisah tanpa `ConnectivityProvider`.
  static bool watchIsOnline(BuildContext context) {
    try {
      return context.select<ConnectivityProvider, bool>(
        (ConnectivityProvider provider) => provider.isOnline,
      );
    } on ProviderNotFoundException {
      return true;
    }
  }

  /// Membaca layer peta default dari [SettingsProvider] secara aman tanpa
  /// melempar error jika widget diuji terpisah tanpa `SettingsProvider`.
  static MapLayerType watchDefaultMapLayer(BuildContext context) {
    try {
      return context.select<SettingsProvider, MapLayerType>(
        (SettingsProvider provider) => provider.defaultMapLayer,
      );
    } on ProviderNotFoundException {
      return MapTileConstants.defaultLayer;
    }
  }

  @override
  State<ZonasiMapWidget> createState() => _ZonasiMapWidgetState();
}

class _ZonasiMapWidgetState extends State<ZonasiMapWidget> {
  MapController? _internalController;
  bool _isMapReady = false;
  MapLayerType? _userOverrideLayer;
  MapLayerType? _lastSettingsDefaultLayer;

  @override
  void initState() {
    super.initState();
    _userOverrideLayer = widget.initialLayer;
  }

  @override
  void didUpdateWidget(covariant ZonasiMapWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialLayer != oldWidget.initialLayer) {
      _userOverrideLayer = widget.initialLayer;
    }
  }

  void _selectLayer(MapLayerType layer) {
    if (_userOverrideLayer == layer) return;
    HapticFeedback.selectionClick();
    setState(() => _userOverrideLayer = layer);
    widget.onLayerChanged?.call(layer);
  }

  MapController get _controller {
    if (widget.mapController != null) {
      return widget.mapController!;
    }
    return _internalController ??= MapController();
  }

  @override
  void dispose() {
    _internalController?.dispose();
    super.dispose();
  }

  void _handleZoomBy(double delta) {
    if (!_isMapReady) return;
    final MapCamera camera = _controller.camera;
    final double targetZoom =
        (camera.zoom + delta).clamp(widget.minZoom, widget.maxZoom);
    _controller.move(camera.center, targetZoom);
  }

  void _handleRecenter() {
    if (widget.onRecenter != null) {
      widget.onRecenter!();
      return;
    }
    if (!_isMapReady) return;
    _controller.move(
      LatLng(widget.userLat, widget.userLng),
      widget.recenterZoom.clamp(widget.minZoom, widget.maxZoom),
    );
  }

  List<CircleMarker> _buildZonasiCircles() {
    if (!widget.showZonasiCircles) return const <CircleMarker>[];
    final LatLng userPoint = LatLng(widget.userLat, widget.userLng);

    // Urutan: lingkaran luar (1.500 m) lebih dulu agar lingkaran dalam (800 m)
    // tampil tegas di atasnya.
    return <CircleMarker>[
      CircleMarker(
        point: userPoint,
        radius: ZonasiMapWidget.warningZoneRadiusMeters,
        useRadiusInMeter: true,
        color: Colors.orange.withValues(alpha: 0.10),
        borderColor: Colors.orange.withValues(alpha: 0.65),
        borderStrokeWidth: 1.5,
      ),
      CircleMarker(
        point: userPoint,
        radius: ZonasiMapWidget.safeZoneRadiusMeters,
        useRadiusInMeter: true,
        color: Colors.green.withValues(alpha: 0.14),
        borderColor: Colors.green.withValues(alpha: 0.72),
        borderStrokeWidth: 1.6,
      ),
    ];
  }

  List<Marker> _buildMarkers() {
    final List<Marker> markers = <Marker>[];

    if (widget.showUserMarker) {
      markers.add(
        Marker(
          point: LatLng(widget.userLat, widget.userLng),
          width: 40,
          height: 40,
          alignment: Alignment.center,
          child: const _UserLocationMarker(
            key: Key('map_user_location_marker'),
          ),
        ),
      );
    }

    for (final SchoolModel school in widget.schools) {
      final double distanceMeters = HaversineCalculator.hitungJarakMeter(
        startLat: widget.userLat,
        startLng: widget.userLng,
        endLat: school.latitude,
        endLng: school.longitude,
      );
      final StatusZonasi status =
          HaversineCalculator.tentukanStatusZonasi(distanceMeters);
      final bool isHighlighted = widget.highlightedSchoolId == school.idSchool;

      markers.add(
        Marker(
          point: LatLng(school.latitude, school.longitude),
          width: isHighlighted ? 88 : 78,
          height: isHighlighted ? 56 : 48,
          alignment: Alignment.bottomCenter,
          child: _SchoolPinMarker(
            key: Key('map_school_marker_${school.idSchool}'),
            school: school,
            status: status,
            distanceMeters: distanceMeters,
            isHighlighted: isHighlighted,
            onTap: widget.onSchoolSelected == null
                ? null
                : () => widget.onSchoolSelected!(school),
          ),
        ),
      );
    }

    return markers;
  }

  @override
  Widget build(BuildContext context) {
    final bool isOnline = ZonasiMapWidget.watchIsOnline(context);
    final bool isDark = AppTheme.isDark(context);
    final MapLayerType settingsDefault =
        ZonasiMapWidget.watchDefaultMapLayer(context);
    if (widget.initialLayer == null &&
        _lastSettingsDefaultLayer != settingsDefault) {
      if (_lastSettingsDefaultLayer != null) {
        _userOverrideLayer = null;
      }
      _lastSettingsDefaultLayer = settingsDefault;
    }
    final MapLayerType activeLayer =
        _userOverrideLayer ?? widget.initialLayer ?? settingsDefault;

    final LatLng initialCenter = LatLng(
      widget.initialCenterLat ?? widget.userLat,
      widget.initialCenterLng ?? widget.userLng,
    );

    final List<CircleMarker> circles = _buildZonasiCircles();
    final List<Marker> markers = _buildMarkers();

    return ColoredBox(
      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFE6F0EC),
      child: Stack(
        children: <Widget>[
          if (!widget.enableNetworkTiles || !isOnline)
            Positioned.fill(
              child: CustomPaint(
                painter: _SubtleMapGridPainter(isDark: isDark),
              ),
            ),
          FlutterMap(
            key: const Key('zonasi_flutter_map'),
            mapController: _controller,
            options: MapOptions(
              initialCenter: initialCenter,
              initialZoom: widget.initialZoom.clamp(
                widget.minZoom,
                widget.maxZoom,
              ),
              minZoom: widget.minZoom,
              maxZoom: widget.maxZoom,
              backgroundColor: Colors.transparent,
              interactionOptions: InteractionOptions(
                flags: widget.interactive
                    ? (InteractiveFlag.all & ~InteractiveFlag.rotate)
                    : InteractiveFlag.none,
              ),
              onMapReady: () {
                _isMapReady = true;
                widget.onMapReady?.call();
              },
              onTap: widget.onTapMap == null
                  ? null
                  : (TapPosition tapPosition, LatLng point) {
                      widget.onTapMap!();
                    },
            ),
            children: <Widget>[
              if (widget.enableNetworkTiles && isOnline)
                TileLayer(
                  key: ValueKey<MapLayerType>(activeLayer),
                  urlTemplate: activeLayer.urlTemplate,
                  userAgentPackageName: MapTileConstants.userAgentPackageName,
                  evictErrorTileStrategy:
                      EvictErrorTileStrategy.notVisibleRespectMargin,
                  errorTileCallback: (
                    TileImage tile,
                    Object error,
                    StackTrace? stackTrace,
                  ) {},
                ),
              if (circles.isNotEmpty) CircleLayer(circles: circles),
              MarkerLayer(markers: markers),
            ],
          ),

          // Legenda mini pojok kiri atas
          if (widget.showLegend)
            const Positioned(
              top: 10,
              left: 10,
              child: _ZonasiMiniLegend(
                key: Key('zonasi_map_legend'),
              ),
            ),

          // Atribusi ringkas pojok kiri bawah sesuai layer aktif
          if (widget.showAttribution && widget.showControls)
            Positioned(
              left: 10,
              bottom: 10,
              child: IgnorePointer(
                child: MapAttributionBadge(
                  key: const Key('zonasi_map_attribution'),
                  attribution: activeLayer.attribution,
                ),
              ),
            ),

          // Tombol kontrol Layers, Zoom In (+), Zoom Out (-), & Recenter pojok kanan bawah
          if (widget.showControls)
            Positioned(
              right: 10,
              bottom: 10,
              child: _MapFloatingControls(
                activeLayer: activeLayer,
                showLayerSwitcher: widget.showLayerSwitcher,
                onLayerSelected: _selectLayer,
                onZoomIn: () => _handleZoomBy(1.0),
                onZoomOut: () => _handleZoomBy(-1.0),
                onRecenter: _handleRecenter,
              ),
            ),

          // Overlay informasi ringan saat mode offline
          if (!isOnline)
            Positioned(
              left: 12,
              right: widget.showControls ? 62 : 12,
              top: widget.showLegend ? 50 : 10,
              child: IgnorePointer(
                child: _MapOfflineOverlay(
                  key: const Key('zonasi_map_offline_overlay'),
                  compact: !widget.showControls,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _UserLocationMarker extends StatelessWidget {
  const _UserLocationMarker({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Titik lokasi aktif pengguna',
      child: Center(
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFF2563EB).withValues(alpha: 0.22),
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFF2563EB).withValues(alpha: 0.45),
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFF2563EB),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x3D0F172A),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.my_location_rounded,
              size: 12,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}

class _SchoolPinMarker extends StatelessWidget {
  const _SchoolPinMarker({
    super.key,
    required this.school,
    required this.status,
    required this.distanceMeters,
    required this.isHighlighted,
    this.onTap,
  });

  final SchoolModel school;
  final StatusZonasi status;
  final double distanceMeters;
  final bool isHighlighted;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final Color pinColor = ZonasiMapWidget.markerColorForStatus(status);
    final String jenjangLabel = school.jenjang.trim().toUpperCase().isEmpty
        ? 'SEK'
        : school.jenjang.trim().toUpperCase();
    final String formattedDistance =
        HaversineCalculator.formatJarak(distanceMeters);

    return Semantics(
      button: onTap != null,
      label: '${school.namaSekolah}, jenjang $jenjangLabel, '
          'jarak $formattedDistance, status ${status.label}',
      child: Tooltip(
        message: '${school.namaSekolah} ($formattedDistance)',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isHighlighted ? 8 : 6,
                  vertical: isHighlighted ? 5 : 4,
                ),
                decoration: BoxDecoration(
                  color: pinColor,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Colors.white,
                    width: isHighlighted ? 2.2 : 1.7,
                  ),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x3B0F172A),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.location_on_rounded,
                        size: isHighlighted ? 14 : 12,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        jenjangLabel,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: isHighlighted ? 10.5 : 9.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                          height: 1.0,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              CustomPaint(
                size: Size(isHighlighted ? 12 : 10, isHighlighted ? 8 : 6),
                painter: _PinPointerPainter(color: pinColor),
              ),
              Container(
                width: isHighlighted ? 8 : 6,
                height: isHighlighted ? 4 : 3,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PinPointerPainter extends CustomPainter {
  const _PinPointerPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();

    final Paint borderPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;

    final Paint fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawPath(path, borderPaint);
    canvas.drawPath(path, fillPaint);
  }

  @override
  bool shouldRepaint(_PinPointerPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ZonasiMiniLegend extends StatelessWidget {
  const _ZonasiMiniLegend({super.key});

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isDark = AppTheme.isDark(context);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: (isDark ? AppTheme.darkSurfaceCard : Colors.white)
            .withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colorScheme.outlineVariant),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x1F0F172A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _LegendDot(
            color: AppTheme.adaptiveAman(context),
            label: '<=800m',
          ),
          const SizedBox(width: 8),
          const _LegendDot(
            color: Color(0xFFEA580C),
            label: '<=1.5km',
          ),
          const SizedBox(width: 8),
          _LegendDot(
            color: AppTheme.adaptiveError(context),
            label: '>1.5km',
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: Theme.of(context).colorScheme.onSurface,
            height: 1.1,
          ),
        ),
      ],
    );
  }
}

/// Tombol mengambang pengalih mode tampilan peta (**Peta Jalan (OSM)**,
/// **Peta Bersih**, & **Satelit**) yang konsisten di seluruh layar peta.
class MapLayerSwitcherButton extends StatelessWidget {
  const MapLayerSwitcherButton({
    super.key,
    required this.activeLayer,
    required this.onSelected,
    this.size = 42,
    this.optionKeyPrefix = 'map_layer_option',
  });

  final MapLayerType activeLayer;
  final ValueChanged<MapLayerType> onSelected;
  final double size;
  final String optionKeyPrefix;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;
    final Color surfaceColor =
        (isDark ? colorScheme.surface : Colors.white).withValues(alpha: 0.96);

    return Material(
      color: surfaceColor,
      elevation: 2,
      shadowColor: const Color(0x330F172A),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: PopupMenuButton<MapLayerType>(
        tooltip: 'Ganti tampilan peta (${activeLayer.label})',
        initialValue: activeLayer,
        onSelected: onSelected,
        position: PopupMenuPosition.over,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        itemBuilder: (BuildContext menuContext) {
          return MapLayerType.values.map((MapLayerType layer) {
            final bool isSelected = layer == activeLayer;
            return PopupMenuItem<MapLayerType>(
              key: Key('${optionKeyPrefix}_${layer.storageKey}'),
              value: layer,
              child: Row(
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colorScheme.primary.withValues(alpha: 0.14)
                          : colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      layer.icon,
                      size: 18,
                      color: isSelected
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          layer.menuLabel,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: isSelected
                                ? colorScheme.primary
                                : colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          layer.attribution,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isSelected) ...<Widget>[
                    const SizedBox(width: 8),
                    Icon(
                      Icons.check_circle_rounded,
                      size: 18,
                      color: colorScheme.primary,
                    ),
                  ],
                ],
              ),
            );
          }).toList();
        },
        child: Semantics(
          button: true,
          label: 'Ganti tampilan peta, aktif: ${activeLayer.label}',
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              Icons.layers_rounded,
              size: size < 38 ? 18 : 20,
              color: activeLayer == MapLayerType.osm
                  ? colorScheme.onSurface
                  : colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

/// Badge atribusi ringkas penyedia ubin peta yang tampil di sudut peta.
class MapAttributionBadge extends StatelessWidget {
  const MapAttributionBadge({
    super.key,
    required this.attribution,
  });

  final String attribution;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: (isDark ? colorScheme.surface : Colors.white)
            .withValues(alpha: 0.86),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.9),
        ),
      ),
      child: Text(
        attribution,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w500,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _MapFloatingControls extends StatelessWidget {
  const _MapFloatingControls({
    required this.activeLayer,
    required this.showLayerSwitcher,
    required this.onLayerSelected,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onRecenter,
  });

  final MapLayerType activeLayer;
  final bool showLayerSwitcher;
  final ValueChanged<MapLayerType> onLayerSelected;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onRecenter;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isDark = AppTheme.isDark(context);
    final Color surfaceColor =
        (isDark ? AppTheme.darkSurfaceCard : Colors.white)
            .withValues(alpha: 0.96);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (showLayerSwitcher) ...<Widget>[
          MapLayerSwitcherButton(
            key: const Key('zonasi_map_layer_button'),
            activeLayer: activeLayer,
            onSelected: onLayerSelected,
            size: 42,
          ),
          const SizedBox(height: 8),
        ],
        Material(
          color: surfaceColor,
          elevation: 2,
          shadowColor: const Color(0x330F172A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              _MapControlButton(
                key: const Key('zonasi_map_zoom_in'),
                icon: Icons.add_rounded,
                tooltip: 'Perbesar peta',
                onTap: onZoomIn,
              ),
              const SizedBox(
                width: 42,
                child: Divider(height: 1, thickness: 1),
              ),
              _MapControlButton(
                key: const Key('zonasi_map_zoom_out'),
                icon: Icons.remove_rounded,
                tooltip: 'Perkecil peta',
                onTap: onZoomOut,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Material(
          color: surfaceColor,
          elevation: 2,
          shadowColor: const Color(0x330F172A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: colorScheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: _MapControlButton(
            key: const Key('zonasi_map_recenter'),
            icon: Icons.my_location_rounded,
            iconColor: colorScheme.primary,
            tooltip: 'Fokus lokasi saya',
            onTap: onRecenter,
          ),
        ),
      ],
    );
  }
}

class _MapControlButton extends StatelessWidget {
  const _MapControlButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: tooltip,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Icon(
              icon,
              size: 20,
              color: iconColor ?? Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

class _MapOfflineOverlay extends StatelessWidget {
  const _MapOfflineOverlay({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 12,
        vertical: compact ? 7 : 9,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.84),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.16),
        ),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x2B0F172A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.wifi_off_rounded,
            size: compact ? 15 : 17,
            color: const Color(0xFFFDE68A),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              kMapOfflineOverlayMessage,
              maxLines: compact ? 2 : 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: compact ? 10.5 : 11.5,
                fontWeight: FontWeight.w500,
                color: Colors.white,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Grid latar peta lembut yang tampil saat mode offline atau `enableNetworkTiles = false`.
class _SubtleMapGridPainter extends CustomPainter {
  const _SubtleMapGridPainter({this.isDark = false});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint gridPaint = Paint()
      ..color = (isDark ? AppTheme.darkPrimaryEmerald : AppTheme.primaryEmerald)
          .withValues(alpha: isDark ? 0.10 : 0.08)
      ..strokeWidth = 1;

    const double spacing = 36;
    for (double x = 0; x < size.width; x += spacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (double y = 0; y < size.height; y += spacing) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
  }

  @override
  bool shouldRepaint(_SubtleMapGridPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
