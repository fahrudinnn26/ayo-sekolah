import 'package:material_ui/material_ui.dart';

/// Pilihan layer ubin peta 100% gratis tanpa API Key untuk `flutter_map`.
///
/// - [osm]: Server resmi OpenStreetMap (`{z}/{x}/{y}`, tanpa `subdomains`).
/// - [street]: Esri World Street Map (`{z}/{y}/{x}`).
/// - [satellite]: Citra satelit Esri World Imagery (`{z}/{y}/{x}`).
enum MapLayerType {
  osm(
    storageKey: 'osm',
    label: 'Peta Jalan',
    menuLabel: 'Peta Jalan (OSM)',
    description: 'OpenStreetMap resmi dengan detail jalan lokal',
    urlTemplate: MapTileConstants.osmUrlTemplate,
    attribution: '© OpenStreetMap contributors',
    icon: Icons.map_outlined,
  ),
  street(
    storageKey: 'street',
    label: 'Peta Bersih',
    menuLabel: 'Peta Bersih',
    description: 'Esri World Street Map bergaya rapi & jelas',
    urlTemplate: MapTileConstants.streetUrlTemplate,
    attribution: '© Esri, HERE, Garmin',
    icon: Icons.layers_outlined,
  ),
  satellite(
    storageKey: 'satellite',
    label: 'Satelit',
    menuLabel: 'Satelit',
    description: 'Citra satelit Esri World Imagery',
    urlTemplate: MapTileConstants.satelliteUrlTemplate,
    attribution: '© Esri, Maxar, Earthstar',
    icon: Icons.satellite_alt_rounded,
  );

  const MapLayerType({
    required this.storageKey,
    required this.label,
    required this.menuLabel,
    required this.description,
    required this.urlTemplate,
    required this.attribution,
    required this.icon,
  });

  /// Kunci serialisasi untuk `SharedPreferences`.
  final String storageKey;

  /// Nama ringkas tampilan peta dalam Bahasa Indonesia.
  final String label;

  /// Label lengkap untuk menu pengalih layer & pengaturan.
  final String menuLabel;

  /// Deskripsi singkat jenis tampilan peta.
  final String description;

  /// Template URL ubin peta bebas API Key (tanpa subdomain).
  final String urlTemplate;

  /// Label atribusi resmi penyedia ubin peta.
  final String attribution;

  /// Ikon representatif untuk tombol/daftar pilihan layer.
  final IconData icon;

  /// Mengonversi string tersimpan ke [MapLayerType].
  /// Mengembalikan [MapLayerType.osm] jika `null` atau tidak dikenali.
  static MapLayerType fromStorageKey(String? raw) {
    if (raw == null || raw.trim().isEmpty) return MapLayerType.osm;
    final String normalized = raw.trim().toLowerCase();
    for (final MapLayerType layer in MapLayerType.values) {
      if (layer.storageKey == normalized || layer.name == normalized) {
        return layer;
      }
    }
    return MapLayerType.osm;
  }
}

/// Konstanta penyedia ubin peta bebas API Key untuk aplikasi Ayo Sekolah.
class MapTileConstants {
  MapTileConstants._();

  /// User-Agent package name aplikasi sesuai `applicationId` Android.
  static const String userAgentPackageName = 'com.ayosekolah.ayo_sekolah';

  /// Layer peta bawaan aplikasi.
  static const MapLayerType defaultLayer = MapLayerType.osm;

  /// URL resmi OpenStreetMap (JANGAN gunakan `subdomains`).
  static const String osmUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// URL resmi Esri World Street Map (urutan `{z}/{y}/{x}` khas ArcGIS).
  static const String streetUrlTemplate =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}';

  /// URL resmi Esri World Imagery / Satelit (urutan `{z}/{y}/{x}` khas ArcGIS).
  static const String satelliteUrlTemplate =
      'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
}
