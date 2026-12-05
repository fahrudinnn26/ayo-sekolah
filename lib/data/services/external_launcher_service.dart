import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:url_launcher/url_launcher.dart';

/// Hasil eksekusi peluncuran tautan eksternal (browser / WhatsApp).
class ExternalLaunchResult {
  const ExternalLaunchResult({
    required this.success,
    required this.message,
    this.uri,
  });

  final bool success;
  final String message;
  final Uri? uri;
}

/// Layanan peluncur tautan eksternal menggunakan `url_launcher` untuk
/// membuka portal resmi PPDB di browser dan menghubungi panitia via WhatsApp.
class ExternalLauncherService {
  const ExternalLauncherService();

  /// Menormalisasi nomor telepon Indonesia menjadi format internasional `628...`
  /// yang valid untuk tautan `https://wa.me/`.
  String normalizeWhatsAppNumber(String rawNumber) {
    final String digitsOnly = rawNumber.replaceAll(RegExp(r'[^0-9]'), '');
    if (digitsOnly.isEmpty) return '';

    if (digitsOnly.startsWith('0')) {
      return '62${digitsOnly.substring(1)}';
    }
    if (digitsOnly.startsWith('8')) {
      return '62$digitsOnly';
    }
    return digitsOnly;
  }

  /// Menyusun template pesan WhatsApp otomatis dalam Bahasa Indonesia
  /// untuk menanyakan jadwal, syarat berkas, dan alur verifikasi PPDB.
  String buildWhatsAppMessage({
    required String namaSekolah,
    String? jenjang,
    String? jalurPilihan,
  }) {
    final String namaBersih = namaSekolah.trim().isEmpty
        ? 'sekolah tujuan'
        : namaSekolah.trim();
    final StringBuffer buffer = StringBuffer()
      ..write('Halo Panitia PPDB $namaBersih');

    if (jenjang != null && jenjang.trim().isNotEmpty) {
      buffer.write(' (${jenjang.trim()})');
    }

    buffer.write(', saya ingin menanyakan informasi jadwal pendaftaran, '
        'persyaratan berkas, dan prosedur verifikasi PPDB');

    if (jalurPilihan != null && jalurPilihan.trim().isNotEmpty) {
      buffer.write(' khususnya untuk jalur ${jalurPilihan.trim()}');
    }

    buffer.write(' tahun ajaran ini. Terima kasih.');
    return buffer.toString();
  }

  /// Membentuk [Uri] valid untuk tautan portal resmi PPDB.
  Uri? buildPortalUri(String rawUrl) {
    final String trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return null;

    final String normalizedUrl =
        trimmed.startsWith('http://') || trimmed.startsWith('https://')
            ? trimmed
            : 'https://$trimmed';

    final Uri? parsed = Uri.tryParse(normalizedUrl);
    if (parsed == null || !parsed.hasScheme || parsed.host.isEmpty) {
      return null;
    }
    return parsed;
  }

  /// Menyusun template pesan WhatsApp untuk objek [SchoolModel].
  String buildSchoolCommitteeMessage(
    SchoolModel school, {
    String? jalurPilihan,
    String? customMessage,
  }) {
    if (customMessage != null && customMessage.trim().isNotEmpty) {
      return customMessage.trim();
    }
    return buildWhatsAppMessage(
      namaSekolah: school.namaSekolah,
      jenjang: school.jenjang,
      jalurPilihan: jalurPilihan,
    );
  }

  /// Membentuk [Uri] aman `https://wa.me/?text=<pesan_terencode>` tanpa nomor
  /// telepon tujuan untuk Mode Pilot UTS, sehingga pengguna/dosen dapat
  /// memilih kontak uji coba sendiri di WhatsApp secara aman.
  Uri buildWhatsAppShareUri({
    required String namaSekolah,
    String? jenjang,
    String? jalurPilihan,
    String? customMessage,
  }) {
    final String message =
        (customMessage != null && customMessage.trim().isNotEmpty)
            ? customMessage.trim()
            : buildWhatsAppMessage(
                namaSekolah: namaSekolah,
                jenjang: jenjang,
                jalurPilihan: jalurPilihan,
              );

    final String encodedText = Uri.encodeComponent(message);
    return Uri.parse('https://wa.me/?text=$encodedText');
  }

  /// Membentuk [Uri] `https://wa.me/...` lengkap dengan template pesan otomatis.
  Uri? buildWhatsAppUri({
    required String kontakWa,
    required String namaSekolah,
    String? jenjang,
    String? jalurPilihan,
    String? customMessage,
  }) {
    final String normalizedNumber = normalizeWhatsAppNumber(kontakWa);
    if (normalizedNumber.length < 10) return null;

    final String message =
        (customMessage != null && customMessage.trim().isNotEmpty)
            ? customMessage.trim()
            : buildWhatsAppMessage(
                namaSekolah: namaSekolah,
                jenjang: jenjang,
                jalurPilihan: jalurPilihan,
              );

    return Uri.https(
      'wa.me',
      '/$normalizedNumber',
      <String, String>{'text': message},
    );
  }

  /// Membuka tautan portal resmi PPDB di aplikasi browser eksternal.
  Future<ExternalLaunchResult> openPortalPpdb(String urlPortal) async {
    final Uri? uri = buildPortalUri(urlPortal);
    if (uri == null) {
      return const ExternalLaunchResult(
        success: false,
        message: 'Tautan portal resmi PPDB tidak valid atau belum tersedia.',
      );
    }

    try {
      final bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) {
        return ExternalLaunchResult(
          success: true,
          message: 'Membuka portal resmi PPDB di browser.',
          uri: uri,
        );
      }
      return ExternalLaunchResult(
        success: false,
        message:
            'Tidak dapat membuka browser eksternal untuk tautan portal PPDB.',
        uri: uri,
      );
    } catch (_) {
      return ExternalLaunchResult(
        success: false,
        message: 'Terjadi kendala saat membuka portal resmi PPDB.',
        uri: uri,
      );
    }
  }

  /// Membuka chat WhatsApp panitia PPDB (`https://wa.me/...`) dengan template
  /// pesan otomatis menanyakan jadwal dan syarat PPDB.
  Future<ExternalLaunchResult> openWhatsAppPanitia({
    required String kontakWa,
    required String namaSekolah,
    String? jenjang,
    String? jalurPilihan,
    String? customMessage,
  }) async {
    final Uri? uri = buildWhatsAppUri(
      kontakWa: kontakWa,
      namaSekolah: namaSekolah,
      jenjang: jenjang,
      jalurPilihan: jalurPilihan,
      customMessage: customMessage,
    );

    if (uri == null) {
      return const ExternalLaunchResult(
        success: false,
        message: 'Nomor WhatsApp panitia sekolah tidak valid.',
      );
    }

    try {
      final bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) {
        return ExternalLaunchResult(
          success: true,
          message: 'Membuka chat WhatsApp panitia $namaSekolah.',
          uri: uri,
        );
      }
      return ExternalLaunchResult(
        success: false,
        message:
            'Tidak dapat membuka aplikasi WhatsApp atau browser untuk menghubungi panitia.',
        uri: uri,
      );
    } catch (_) {
      return ExternalLaunchResult(
        success: false,
        message: 'Terjadi kendala saat membuka WhatsApp panitia sekolah.',
        uri: uri,
      );
    }
  }

  /// Membuka WhatsApp dengan template pesan ter-encode tanpa nomor acak
  /// (`https://wa.me/?text=<pesan_terencode>`) agar pengguna dapat memilih
  /// kontak uji coba sendiri dengan aman pada Mode Pilot UTS.
  Future<ExternalLaunchResult> openWhatsAppShare({
    required String namaSekolah,
    String? jenjang,
    String? jalurPilihan,
    String? customMessage,
  }) async {
    final Uri uri = buildWhatsAppShareUri(
      namaSekolah: namaSekolah,
      jenjang: jenjang,
      jalurPilihan: jalurPilihan,
      customMessage: customMessage,
    );

    try {
      final bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) {
        return ExternalLaunchResult(
          success: true,
          message:
              'Membuka WhatsApp agar Anda dapat memilih kontak uji coba untuk $namaSekolah.',
          uri: uri,
        );
      }
      return ExternalLaunchResult(
        success: false,
        message:
            'Tidak dapat membuka aplikasi WhatsApp atau browser pada perangkat ini.',
        uri: uri,
      );
    } catch (_) {
      return ExternalLaunchResult(
        success: false,
        message: 'Terjadi kendala saat membuka WhatsApp.',
        uri: uri,
      );
    }
  }

  bool _areCoordinatesValid(double latitude, double longitude) {
    return latitude.isFinite &&
        longitude.isFinite &&
        latitude >= -90 &&
        latitude <= 90 &&
        longitude >= -180 &&
        longitude <= 180;
  }

  String _formatMapsPlaceQuery({
    required String label,
    String? kabupaten,
  }) {
    final String trimmedLabel = label.trim();
    final String trimmedKab = kabupaten?.trim() ?? '';
    final String region = trimmedKab.isEmpty
        ? 'Lampung'
        : (trimmedKab.toLowerCase().contains('lampung')
            ? trimmedKab
            : '$trimmedKab, Lampung');
    return '$trimmedLabel, $region';
  }

  /// Membentuk [Uri] valid untuk tautan rute navigasi Google Maps
  /// (`https://www.google.com/maps/dir/?api=1&destination=...&travelmode=driving`).
  ///
  /// Jika [label] (nama sekolah) diisi, `destination` memakai query
  /// `'<label>, <kabupaten>'` (dengan akhiran `'Lampung'` bila belum termuat)
  /// agar Google Maps langsung mengunci pin resmi gerbang sekolah. Apabila
  /// [label] kosong, fallback otomatis ke koordinat `<lat>,<lng>`.
  Uri? buildGoogleMapsDirectionsUri({
    required double latitude,
    required double longitude,
    String? label,
    String? kabupaten,
  }) {
    if (!_areCoordinatesValid(latitude, longitude)) {
      return null;
    }

    final String trimmedLabel = label?.trim() ?? '';
    final String destination = trimmedLabel.isNotEmpty
        ? Uri.encodeComponent(
            _formatMapsPlaceQuery(
              label: trimmedLabel,
              kabupaten: kabupaten,
            ),
          )
        : '$latitude,$longitude';

    return Uri.parse(
      'https://www.google.com/maps/dir/?api=1'
      '&destination=$destination'
      '&travelmode=driving',
    );
  }

  /// Membentuk [Uri] valid untuk membuka pin lokasi tepat pada Google Maps
  /// (`https://www.google.com/maps/search/?api=1&query=...`).
  ///
  /// Secara default menggunakan koordinat presisi `<lat>,<lng>` bila
  /// [exactCoordinatesOnly] bernilai `true` atau [label] kosong; selain itu
  /// menggunakan query nama tempat + wilayah agar menampilkan kartu tempat resmi.
  Uri? buildGoogleMapsSearchUri({
    required double latitude,
    required double longitude,
    String? label,
    String? kabupaten,
    bool exactCoordinatesOnly = false,
  }) {
    if (!_areCoordinatesValid(latitude, longitude)) {
      return null;
    }

    final String trimmedLabel = label?.trim() ?? '';
    final String query = (!exactCoordinatesOnly && trimmedLabel.isNotEmpty)
        ? Uri.encodeComponent(
            _formatMapsPlaceQuery(
              label: trimmedLabel,
              kabupaten: kabupaten,
            ),
          )
        : '$latitude,$longitude';

    return Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=$query',
    );
  }

  Future<bool> _tryLaunchMapsUri(Uri uri) async {
    try {
      final bool externalLaunched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (externalLaunched) return true;
    } catch (_) {
      // Lanjut mencoba LaunchMode.platformDefault.
    }
    try {
      return await launchUrl(
        uri,
        mode: LaunchMode.platformDefault,
      );
    } catch (_) {
      return false;
    }
  }

  /// Membuka navigasi rute Google Maps menuju sekolah/lokasi tujuan
  /// menggunakan `LaunchMode.externalApplication` dengan fallback aman ke
  /// `LaunchMode.platformDefault` serta tautan pin lokasi tepat
  /// (`https://www.google.com/maps/search/?api=1&query=<lat>,<lng>`).
  ///
  /// Jika [label] tersedia, rute memakai query nama tempat + [kabupaten] agar
  /// Google Maps mengunci pin resmi gerbang sekolah, dan fallback ke koordinat
  /// ([latitude], [longitude]) apabila [label] kosong.
  Future<ExternalLaunchResult> openGoogleMapsDirections({
    required double latitude,
    required double longitude,
    String? label,
    String? kabupaten,
  }) async {
    final Uri? uri = buildGoogleMapsDirectionsUri(
      latitude: latitude,
      longitude: longitude,
      label: label,
      kabupaten: kabupaten,
    );
    final String targetLabel = (label != null && label.trim().isNotEmpty)
        ? label.trim()
        : 'lokasi tujuan';

    if (uri == null) {
      return ExternalLaunchResult(
        success: false,
        message: 'Koordinat $targetLabel tidak valid untuk navigasi peta.',
      );
    }

    if (await _tryLaunchMapsUri(uri)) {
      return ExternalLaunchResult(
        success: true,
        message: 'Membuka rute Google Maps menuju $targetLabel.',
        uri: uri,
      );
    }

    final Uri? fallbackPinUri = buildGoogleMapsSearchUri(
      latitude: latitude,
      longitude: longitude,
      exactCoordinatesOnly: true,
    );
    if (fallbackPinUri != null && await _tryLaunchMapsUri(fallbackPinUri)) {
      return ExternalLaunchResult(
        success: true,
        message: 'Membuka pin lokasi Google Maps untuk $targetLabel.',
        uri: fallbackPinUri,
      );
    }

    return ExternalLaunchResult(
      success: false,
      message:
          'Tidak dapat membuka Google Maps atau browser untuk rute menuju $targetLabel.',
      uri: uri,
    );
  }

  /// Membuka pin lokasi tepat pada Google Maps
  /// (`https://www.google.com/maps/search/?api=1&query=...`).
  Future<ExternalLaunchResult> openGoogleMapsLocationPin({
    required double latitude,
    required double longitude,
    String? label,
    String? kabupaten,
    bool exactCoordinatesOnly = true,
  }) async {
    final Uri? uri = buildGoogleMapsSearchUri(
      latitude: latitude,
      longitude: longitude,
      label: label,
      kabupaten: kabupaten,
      exactCoordinatesOnly: exactCoordinatesOnly,
    );
    final String targetLabel = (label != null && label.trim().isNotEmpty)
        ? label.trim()
        : 'lokasi tujuan';

    if (uri == null) {
      return ExternalLaunchResult(
        success: false,
        message: 'Koordinat $targetLabel tidak valid untuk menampilkan pin peta.',
      );
    }

    if (await _tryLaunchMapsUri(uri)) {
      return ExternalLaunchResult(
        success: true,
        message: 'Membuka pin lokasi $targetLabel di Google Maps.',
        uri: uri,
      );
    }

    return ExternalLaunchResult(
      success: false,
      message:
          'Tidak dapat membuka Google Maps atau browser untuk pin lokasi $targetLabel.',
      uri: uri,
    );
  }

  /// Helper praktis untuk membuka rute Google Maps menuju [school].
  Future<ExternalLaunchResult> openSchoolDirections(SchoolModel school) {
    return openGoogleMapsDirections(
      latitude: school.latitude,
      longitude: school.longitude,
      label: school.namaSekolah,
      kabupaten: school.kabupaten,
    );
  }

  /// Helper praktis untuk membuka pin lokasi [school] pada Google Maps.
  Future<ExternalLaunchResult> openSchoolLocationPin(
    SchoolModel school, {
    bool exactCoordinatesOnly = true,
  }) {
    return openGoogleMapsLocationPin(
      latitude: school.latitude,
      longitude: school.longitude,
      label: school.namaSekolah,
      kabupaten: school.kabupaten,
      exactCoordinatesOnly: exactCoordinatesOnly,
    );
  }

  /// Memeriksa apakah [school] memiliki nomor WhatsApp resmi valid (>= 10 digit).
  bool hasVerifiedWhatsAppNumber(SchoolModel school) {
    return normalizeWhatsAppNumber(school.kontakWa).length >= 10;
  }

  /// Helper praktis untuk membuka portal resmi PPDB dari objek [SchoolModel].
  Future<ExternalLaunchResult> openSchoolPortal(SchoolModel school) {
    return openPortalPpdb(school.urlPortalPpdb);
  }

  /// Membuka situs web resmi sekolah (`websiteResmi`) jika tersedia, atau
  /// otomatis fallback ke `urlPortalPpdb`.
  Future<ExternalLaunchResult> openSchoolWebsiteOrPortal(SchoolModel school) {
    final String website = school.websiteResmi.trim();
    if (website.isNotEmpty) {
      return openPortalPpdb(website);
    }
    return openPortalPpdb(school.urlPortalPpdb);
  }

  /// Helper aman untuk membuka WhatsApp dengan template pesan sekolah tanpa
  /// menyasar nomor acak (`https://wa.me/?text=...`), sehingga pengguna dapat
  /// memilih kontak sendiri secara aman.
  Future<ExternalLaunchResult> openSchoolCommitteePilotWhatsApp(
    SchoolModel school, {
    String? jalurPilihan,
    String? customMessage,
  }) {
    return openWhatsAppShare(
      namaSekolah: school.namaSekolah,
      jenjang: school.jenjang,
      jalurPilihan: jalurPilihan,
      customMessage: customMessage,
    );
  }

  /// Helper praktis untuk menghubungi panitia PPDB dari objek [SchoolModel].
  ///
  /// Jika [usePilotSafeMode] bernilai `true` atau `school.kontakWa` kosong /
  /// belum terverifikasi, otomatis diarahkan ke [openSchoolCommitteePilotWhatsApp]
  /// (`https://wa.me/?text=...`) agar tidak pernah mengirim ke nomor acak.
  Future<ExternalLaunchResult> contactSchoolCommittee(
    SchoolModel school, {
    String? jalurPilihan,
    String? customMessage,
    bool usePilotSafeMode = true,
  }) {
    if (usePilotSafeMode || !hasVerifiedWhatsAppNumber(school)) {
      return openSchoolCommitteePilotWhatsApp(
        school,
        jalurPilihan: jalurPilihan,
        customMessage: customMessage,
      );
    }
    return openWhatsAppPanitia(
      kontakWa: school.kontakWa,
      namaSekolah: school.namaSekolah,
      jenjang: school.jenjang,
      jalurPilihan: jalurPilihan,
      customMessage: customMessage,
    );
  }
}
