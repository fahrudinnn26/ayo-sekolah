import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/constants/map_tile_constants.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_map_widget.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';

/// Layar pemilih titik koordinat peta interaktif berbasis `flutter_map`
/// (OpenStreetMap resmi, Esri World Street Map, & Satelit Esri) bebas API Key
/// dengan `latlong2` untuk Admin / Operator.
///
/// Menampilkan pin penanda tetap di tengah layar yang nilainya otomatis
/// diperbarui secara real-time saat peta digeser atau diketuk, dilengkapi
/// tombol **"Gunakan Lokasi GPS Saya"** ([LocationService]) dan tombol utama
/// **"Pilih Koordinat Ini"** yang mengembalikan objek [LatLng] terpilih.
///
/// Setel [enableNetworkTiles] ke `false` pada `flutter test` agar tidak memicu
/// permintaan HTTP ubin peta.
class MapLocationPickerScreen extends StatefulWidget {
  const MapLocationPickerScreen({
    super.key,
    this.initialLat = _defaultBandarLampungLat,
    this.initialLng = _defaultBandarLampungLng,
    this.initialZoom = 15.0,
    this.initialLayer,
    this.enableNetworkTiles = true,
    this.title = 'Pilih Koordinat Sekolah',
    this.hintText = 'Geser peta atau ketuk lokasi gerbang sekolah',
    this.locationService = const LocationService(),
  });

  static const double _defaultBandarLampungLat = -5.4292;
  static const double _defaultBandarLampungLng = 105.2610;
  static const double _minZoom = 6.5;
  static const double _maxZoom = 18.5;

  /// Lintang awal pusat peta (default: Kota Bandar Lampung).
  final double initialLat;

  /// Bujur awal pusat peta (default: Kota Bandar Lampung).
  final double initialLng;

  /// Level zoom awal peta.
  final double initialZoom;

  /// Layer ubin peta awal (default [MapTileConstants.defaultLayer]).
  final MapLayerType? initialLayer;

  /// Mengaktifkan pemuatan ubin peta jaringan (`TileLayer` bebas API Key).
  /// Setel ke `false` pada pengujian widget agar aman tanpa akses HTTP.
  final bool enableNetworkTiles;

  /// Judul pada AppBar.
  final String title;

  /// Petunjuk singkat di bagian atas peta saat online.
  final String hintText;

  /// Layanan GPS yang digunakan oleh tombol **"Gunakan Lokasi GPS Saya"**.
  final LocationService locationService;

  @override
  State<MapLocationPickerScreen> createState() =>
      _MapLocationPickerScreenState();
}

class _MapLocationPickerScreenState extends State<MapLocationPickerScreen> {
  late final MapController _mapController;
  late LatLng _selectedPoint;
  MapLayerType? _userOverrideLayer;
  bool _isMapReady = false;
  bool _isDragging = false;
  bool _isLocatingGps = false;

  @override
  void initState() {
    super.initState();
    _mapController = MapController();
    _userOverrideLayer = widget.initialLayer;
    _selectedPoint = LatLng(
      _sanitizeLat(widget.initialLat),
      _sanitizeLng(widget.initialLng),
    );
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  double _sanitizeLat(double value) {
    if (!value.isFinite || value < -90 || value > 90) {
      return MapLocationPickerScreen._defaultBandarLampungLat;
    }
    return value;
  }

  double _sanitizeLng(double value) {
    if (!value.isFinite || value < -180 || value > 180) {
      return MapLocationPickerScreen._defaultBandarLampungLng;
    }
    return value;
  }

  void _moveCamera(LatLng target, {double? zoom}) {
    setState(() {
      _selectedPoint = target;
      _isDragging = false;
    });
    if (!_isMapReady) return;
    final double targetZoom = (zoom ?? _mapController.camera.zoom).clamp(
      MapLocationPickerScreen._minZoom,
      MapLocationPickerScreen._maxZoom,
    );
    _mapController.move(target, targetZoom);
  }

  void _handleZoomBy(double delta) {
    if (!_isMapReady) return;
    final MapCamera camera = _mapController.camera;
    final double nextZoom = (camera.zoom + delta).clamp(
      MapLocationPickerScreen._minZoom,
      MapLocationPickerScreen._maxZoom,
    );
    _mapController.move(camera.center, nextZoom);
  }

  Future<void> _handleUseMyGps() async {
    if (_isLocatingGps) return;
    setState(() => _isLocatingGps = true);

    final LocationResult result =
        await widget.locationService.getCurrentLocation();
    if (!mounted) return;
    setState(() => _isLocatingGps = false);

    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);

    if (result.isSuccess && result.koordinat != null) {
      final LatLng gpsLatLng = LatLng(
        result.koordinat!.latitude,
        result.koordinat!.longitude,
      );
      _moveCamera(gpsLatLng, zoom: 16.5);
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Pin dipindahkan ke lokasi GPS Anda saat ini.'),
          backgroundColor: AppTheme.statusAman,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    } else {
      messenger?.hideCurrentSnackBar();
      messenger?.showSnackBar(
        SnackBar(
          content: Text(result.pesan),
          backgroundColor: AppTheme.statusWaspada,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _handleConfirmSelection() {
    Navigator.of(context).pop<LatLng>(_selectedPoint);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);
    final bool isOnline = ZonasiMapWidget.watchIsOnline(context);
    final MapLayerType activeLayer =
        _userOverrideLayer ?? ZonasiMapWidget.watchDefaultMapLayer(context);
    final String nearestKabupaten = LampungRegions.findNearestKabupaten(
      _selectedPoint.latitude,
      _selectedPoint.longitude,
    );
    final Color floatingSurface =
        (isDark ? AppTheme.darkSurfaceCard : Colors.white)
            .withValues(alpha: 0.96);

    return Scaffold(
      key: const Key('map_location_picker_screen'),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(widget.title),
            const Text(
              'Geser atau ketuk peta untuk menempatkan pin',
              style: TextStyle(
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
            child: ColoredBox(
              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFE6F0EC),
              child: Stack(
                children: <Widget>[
                  if (!widget.enableNetworkTiles || !isOnline)
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _PickerGridPainter(isDark: isDark),
                      ),
                    ),
                  FlutterMap(
                    key: const Key('map_picker_flutter_map'),
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: _selectedPoint,
                      initialZoom: widget.initialZoom.clamp(
                        MapLocationPickerScreen._minZoom,
                        MapLocationPickerScreen._maxZoom,
                      ),
                      minZoom: MapLocationPickerScreen._minZoom,
                      maxZoom: MapLocationPickerScreen._maxZoom,
                      backgroundColor: Colors.transparent,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                      onMapReady: () {
                        _isMapReady = true;
                      },
                      onPositionChanged: (MapCamera camera, bool hasGesture) {
                        if (!mounted) return;
                        final LatLng center = camera.center;
                        if (center.latitude != _selectedPoint.latitude ||
                            center.longitude != _selectedPoint.longitude ||
                            hasGesture != _isDragging) {
                          setState(() {
                            _selectedPoint = center;
                            _isDragging = hasGesture;
                          });
                        }
                      },
                      onMapEvent: (MapEvent event) {
                        if (!mounted) return;
                        if (event is MapEventMoveEnd && _isDragging) {
                          setState(() => _isDragging = false);
                        }
                      },
                      onTap: (TapPosition tapPosition, LatLng point) {
                        _moveCamera(point);
                      },
                    ),
                    children: <Widget>[
                      if (widget.enableNetworkTiles && isOnline)
                        TileLayer(
                          key: ValueKey<MapLayerType>(activeLayer),
                          urlTemplate: activeLayer.urlTemplate,
                          userAgentPackageName:
                              MapTileConstants.userAgentPackageName,
                          evictErrorTileStrategy:
                              EvictErrorTileStrategy.notVisibleRespectMargin,
                          errorTileCallback: (
                            TileImage tile,
                            Object error,
                            StackTrace? stackTrace,
                          ) {},
                        ),
                    ],
                  ),

                  // Pin penanda tetap tepat di tengah layar
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Center(
                        child: _CenterCrosshairPin(
                          key: const Key('map_picker_center_pin'),
                          isDragging: _isDragging,
                        ),
                      ),
                    ),
                  ),

                  // Hint singkat di bagian atas peta
                  Positioned(
                    top: 12,
                    left: 12,
                    right: 12,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: floatingSurface,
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
                              Icon(
                                isOnline
                                    ? Icons.touch_app_rounded
                                    : Icons.wifi_off_rounded,
                                size: 15,
                                color: isOnline
                                    ? colorScheme.primary
                                    : AppTheme.adaptiveError(context),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  isOnline
                                      ? widget.hintText
                                      : 'Mode Offline — Ubin peta tidak dimuat, koordinat tetap bisa dipilih',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: isOnline
                                        ? colorScheme.onSurface
                                        : AppTheme.adaptiveError(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Atribusi dinamis sesuai layer peta aktif
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: IgnorePointer(
                      child: MapAttributionBadge(
                        key: const Key('map_picker_attribution'),
                        attribution: activeLayer.attribution,
                      ),
                    ),
                  ),

                  // Kontrol Layers + Zoom In / Zoom Out
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        MapLayerSwitcherButton(
                          key: const Key('map_picker_layer_button'),
                          activeLayer: activeLayer,
                          size: 44,
                          optionKeyPrefix: 'map_picker_layer_option',
                          onSelected: (MapLayerType layer) {
                            setState(() => _userOverrideLayer = layer);
                          },
                        ),
                        const SizedBox(height: 8),
                        Material(
                          color: floatingSurface,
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
                              _ZoomIconButton(
                                key: const Key('map_picker_zoom_in'),
                                icon: Icons.add_rounded,
                                tooltip: 'Perbesar peta',
                                onTap: () => _handleZoomBy(1.0),
                              ),
                              const SizedBox(
                                width: 44,
                                child: Divider(height: 1, thickness: 1),
                              ),
                              _ZoomIconButton(
                                key: const Key('map_picker_zoom_out'),
                                icon: Icons.remove_rounded,
                                tooltip: 'Perkecil peta',
                                onTap: () => _handleZoomBy(-1.0),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Panel informasi koordinat real-time & tombol aksi
          Material(
            color: theme.cardColor,
            elevation: 8,
            shadowColor: const Color(0x260F172A),
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(color: colorScheme.outlineVariant),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.pin_drop_rounded,
                          size: 18,
                          color: colorScheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Koordinat Terpilih',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            LampungRegions.shortLabel(nearestKabupaten),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _CoordinateChip(
                            label: 'Latitude',
                            valueKey: const Key('map_picker_lat_value'),
                            value: _selectedPoint.latitude.toStringAsFixed(6),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CoordinateChip(
                            label: 'Longitude',
                            valueKey: const Key('map_picker_lng_value'),
                            value: _selectedPoint.longitude.toStringAsFixed(6),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const Key('map_picker_gps_button'),
                      onPressed: _isLocatingGps ? null : _handleUseMyGps,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: _isLocatingGps
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.primaryBlue,
                              ),
                            )
                          : const Icon(Icons.my_location_rounded, size: 18),
                      label: Text(
                        _isLocatingGps
                            ? 'Mendeteksi Lokasi GPS...'
                            : 'Gunakan Lokasi GPS Saya',
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      key: const Key('map_picker_confirm_button'),
                      onPressed: _handleConfirmSelection,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.secondaryGreen,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(50),
                      ),
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: const Text('Pilih Koordinat Ini'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CenterCrosshairPin extends StatelessWidget {
  const _CenterCrosshairPin({
    super.key,
    required this.isDragging,
  });

  final bool isDragging;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 60,
      height: 84,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          // Titik target presisi di pusat kamera
          Container(
            width: isDragging ? 14 : 10,
            height: isDragging ? 14 : 10,
            decoration: BoxDecoration(
              color: AppTheme.primaryBlue.withValues(alpha: 0.28),
              shape: BoxShape.circle,
              border: Border.all(
                color: AppTheme.primaryDark,
                width: 1.5,
              ),
            ),
          ),
          // Pin lokasi terangkat ringan saat peta digeser
          AnimatedSlide(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            offset: Offset(0, isDragging ? -0.34 : -0.24),
            child: const Icon(
              Icons.location_on_rounded,
              size: 44,
              color: AppTheme.statusBerisiko,
              shadows: <Shadow>[
                Shadow(
                  color: Color(0x550F172A),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CoordinateChip extends StatelessWidget {
  const _CoordinateChip({
    required this.label,
    required this.value,
    this.valueKey,
  });

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.adaptiveSubtleSurface(context),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            key: valueKey,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: colorScheme.onSurface,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomIconButton extends StatelessWidget {
  const _ZoomIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(
            icon,
            size: 20,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _PickerGridPainter extends CustomPainter {
  const _PickerGridPainter({this.isDark = false});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint linePaint = Paint()
      ..color = (isDark ? AppTheme.darkPrimaryEmerald : const Color(0xFFCBD5E1))
          .withValues(alpha: isDark ? 0.12 : 0.55)
      ..strokeWidth = 1;

    const double step = 36;
    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _PickerGridPainter oldDelegate) =>
      oldDelegate.isDark != isDark;
}
