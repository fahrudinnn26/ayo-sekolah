import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';

/// Representasi satu Kabupaten/Kota di Provinsi Lampung beserta koordinat
/// pusat wilayahnya untuk fallback lokasi manual dan deteksi wilayah GPS.
class LampungRegion {
  const LampungRegion({
    required this.nama,
    required this.ibukota,
    required this.latitude,
    required this.longitude,
  });

  /// Nama resmi Kabupaten/Kota (mis. `Kota Bandar Lampung`, `Kabupaten Pringsewu`).
  final String nama;

  /// Nama ibu kota / pusat pemerintahan wilayah.
  final String ibukota;

  /// Lintang pusat wilayah.
  final double latitude;

  /// Bujur pusat wilayah.
  final double longitude;

  /// Konversi ke [KoordinatLokasi] yang kompatibel dengan [HaversineCalculator].
  KoordinatLokasi get koordinat => KoordinatLokasi(
        latitude: latitude,
        longitude: longitude,
      );

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LampungRegion &&
        other.nama == nama &&
        other.ibukota == ibukota &&
        other.latitude == latitude &&
        other.longitude == longitude;
  }

  @override
  int get hashCode => Object.hash(nama, ibukota, latitude, longitude);

  @override
  String toString() =>
      'LampungRegion(nama: $nama, ibukota: $ibukota, lat: $latitude, lng: $longitude)';
}

/// Konstanta resmi **15 Kabupaten/Kota di Provinsi Lampung** beserta koordinat
/// pusat wilayah dan helper deteksi kabupaten terdekat berbasis Haversine.
class LampungRegions {
  LampungRegions._();

  /// Opsi filter untuk menampilkan sekolah dari seluruh Provinsi Lampung.
  static const String semuaLampung = 'Semua Lampung';

  /// Nama provinsi cakupan aplikasi.
  static const String namaProvinsi = 'Provinsi Lampung';

  /// Wilayah default fallback.
  static const String defaultKabupaten = 'Kota Bandar Lampung';

  /// Daftar lengkap 15 Kabupaten/Kota di Provinsi Lampung beserta koordinat
  /// pusat wilayahnya.
  static const List<LampungRegion> regions = <LampungRegion>[
    LampungRegion(
      nama: 'Kota Bandar Lampung',
      ibukota: 'Tanjung Karang',
      latitude: -5.4292,
      longitude: 105.2610,
    ),
    LampungRegion(
      nama: 'Kota Metro',
      ibukota: 'Metro Pusat',
      latitude: -5.1131,
      longitude: 105.3067,
    ),
    LampungRegion(
      nama: 'Kabupaten Lampung Selatan',
      ibukota: 'Kalianda',
      latitude: -5.7366,
      longitude: 105.5955,
    ),
    LampungRegion(
      nama: 'Kabupaten Lampung Tengah',
      ibukota: 'Gunung Sugih',
      latitude: -4.9781,
      longitude: 105.2175,
    ),
    LampungRegion(
      nama: 'Kabupaten Lampung Utara',
      ibukota: 'Kotabumi',
      latitude: -4.8261,
      longitude: 104.8819,
    ),
    LampungRegion(
      nama: 'Kabupaten Lampung Timur',
      ibukota: 'Sukadana',
      latitude: -5.0692,
      longitude: 105.5469,
    ),
    LampungRegion(
      nama: 'Kabupaten Lampung Barat',
      ibukota: 'Liwa',
      latitude: -5.0258,
      longitude: 104.0628,
    ),
    LampungRegion(
      nama: 'Kabupaten Tulang Bawang',
      ibukota: 'Menggala',
      latitude: -4.4778,
      longitude: 105.2392,
    ),
    LampungRegion(
      nama: 'Kabupaten Tulang Bawang Barat',
      ibukota: 'Panaragan Jaya',
      latitude: -4.5764,
      longitude: 105.0558,
    ),
    LampungRegion(
      nama: 'Kabupaten Tanggamus',
      ibukota: 'Kota Agung',
      latitude: -5.4892,
      longitude: 104.6242,
    ),
    LampungRegion(
      nama: 'Kabupaten Way Kanan',
      ibukota: 'Blambangan Umpu',
      latitude: -4.5189,
      longitude: 104.5306,
    ),
    LampungRegion(
      nama: 'Kabupaten Pesawaran',
      ibukota: 'Gedong Tataan',
      latitude: -5.3886,
      longitude: 105.1072,
    ),
    LampungRegion(
      nama: 'Kabupaten Pringsewu',
      ibukota: 'Pringsewu',
      latitude: -5.3586,
      longitude: 104.9744,
    ),
    LampungRegion(
      nama: 'Kabupaten Mesuji',
      ibukota: 'Wiralaga Mulya',
      latitude: -4.0342,
      longitude: 105.3417,
    ),
    LampungRegion(
      nama: 'Kabupaten Pesisir Barat',
      ibukota: 'Krui',
      latitude: -5.1931,
      longitude: 103.9317,
    ),
  ];

  /// Daftar nama resmi 15 Kabupaten/Kota di Provinsi Lampung.
  static const List<String> daftarKabupaten = <String>[
    'Kota Bandar Lampung',
    'Kota Metro',
    'Kabupaten Lampung Selatan',
    'Kabupaten Lampung Tengah',
    'Kabupaten Lampung Utara',
    'Kabupaten Lampung Timur',
    'Kabupaten Lampung Barat',
    'Kabupaten Tulang Bawang',
    'Kabupaten Tulang Bawang Barat',
    'Kabupaten Tanggamus',
    'Kabupaten Way Kanan',
    'Kabupaten Pesawaran',
    'Kabupaten Pringsewu',
    'Kabupaten Mesuji',
    'Kabupaten Pesisir Barat',
  ];

  /// Daftar opsi filter wilayah (`Semua Lampung` + 15 Kabupaten/Kota).
  static const List<String> daftarFilterWilayah = <String>[
    semuaLampung,
    ...daftarKabupaten,
  ];

  /// Mencari [LampungRegion] berdasarkan [nama] (case-insensitive), atau `null`.
  static LampungRegion? findByName(String nama) {
    final String normalized = nama.trim().toLowerCase();
    for (final LampungRegion region in regions) {
      if (region.nama.toLowerCase() == normalized) {
        return region;
      }
    }
    return null;
  }

  /// Mengembalikan koordinat pusat untuk [kabupaten], dengan fallback ke
  /// [defaultKabupaten] (`Kota Bandar Lampung`) bila tidak ditemukan.
  static KoordinatLokasi getKoordinat(String kabupaten) {
    return (findByName(kabupaten) ?? regions.first).koordinat;
  }

  /// Menentukan nama Kabupaten/Kota di Provinsi Lampung yang pusat wilayahnya
  /// paling dekat dengan koordinat ([lat], [lng]) menggunakan
  /// [HaversineCalculator].
  static String findNearestKabupaten(double lat, double lng) {
    LampungRegion nearest = regions.first;
    double minDistance = double.infinity;

    for (final LampungRegion region in regions) {
      final double distance = HaversineCalculator.hitungJarakMeter(
        startLat: lat,
        startLng: lng,
        endLat: region.latitude,
        endLng: region.longitude,
      );
      if (distance < minDistance) {
        minDistance = distance;
        nearest = region;
      }
    }

    return nearest.nama;
  }

  /// Mengembalikan label ringkas wilayah untuk badge/chip pada kartu sekolah
  /// (mis. `Kabupaten Lampung Utara` -> `Kab. Lampung Utara`).
  static String shortLabel(String kabupaten) {
    final String trimmed = kabupaten.trim();
    if (trimmed.isEmpty) return defaultKabupaten;
    if (trimmed == semuaLampung) return semuaLampung;
    if (trimmed.startsWith('Kabupaten ')) {
      return 'Kab. ${trimmed.substring('Kabupaten '.length)}';
    }
    return trimmed;
  }
}

/// Helper praktis untuk menemukan nama Kabupaten/Kota terdekat di Provinsi
/// Lampung dari titik koordinat ([lat], [lng]) menggunakan [HaversineCalculator].
String findNearestKabupaten(double lat, double lng) =>
    LampungRegions.findNearestKabupaten(lat, lng);
