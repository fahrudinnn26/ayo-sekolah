import 'dart:async';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/seed/lampung_schools_data.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/external_launcher_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/home_screen.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/school_card.dart';
import 'package:ayo_sekolah/presentation/widgets/school_map_preview_sheet.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_map_widget.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeConnectivityService extends ConnectivityService {
  _FakeConnectivityService({required this.onlineValue});

  bool onlineValue;
  final StreamController<List<ConnectivityResult>> _controller =
      StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _controller.stream;

  @override
  Future<bool> hasInternetConnection() async => onlineValue;

  void setOnline(bool value) {
    onlineValue = value;
    _controller.add(
      value
          ? <ConnectivityResult>[ConnectivityResult.wifi]
          : <ConnectivityResult>[ConnectivityResult.none],
    );
  }

  Future<void> dispose() => _controller.close();
}

class _DisabledGpsLocationService extends LocationService {
  const _DisabledGpsLocationService();

  @override
  Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return const LocationResult(
      status: LocationStatus.serviceDisabled,
      pesan: 'GPS nonaktif pada pengujian Batch 6A.',
    );
  }
}

class _SpyDirectionsLauncherService extends ExternalLauncherService {
  _SpyDirectionsLauncherService();

  int directionsCallCount = 0;
  double? lastLat;
  double? lastLng;
  String? lastLabel;
  String? lastKabupaten;
  Uri? lastDirectionsUri;

  @override
  Future<ExternalLaunchResult> openGoogleMapsDirections({
    required double latitude,
    required double longitude,
    String? label,
    String? kabupaten,
  }) async {
    directionsCallCount++;
    lastLat = latitude;
    lastLng = longitude;
    lastLabel = label;
    lastKabupaten = kabupaten;
    lastDirectionsUri = buildGoogleMapsDirectionsUri(
      latitude: latitude,
      longitude: longitude,
      label: label,
      kabupaten: kabupaten,
    );
    return ExternalLaunchResult(
      success: true,
      message: 'Simulasi rute Google Maps berhasil.',
      uri: lastDirectionsUri,
    );
  }
}

SchoolModel _buildTestSchool({
  required String id,
  required String nama,
  required String jenjang,
  required double lat,
  required double lng,
  String kabupaten = 'Kota Bandar Lampung',
  String akreditasi = 'A',
}) {
  return SchoolModel(
    idSchool: id,
    namaSekolah: nama,
    jenjang: jenjang,
    status: 'Negeri',
    akreditasi: akreditasi,
    kabupaten: kabupaten,
    kecamatan: 'Kedaton',
    npsn: '10800001',
    latitude: lat,
    longitude: lng,
    kontakWa: '',
    kuota: const <String, int>{
      'Zonasi': 120,
      'Prestasi': 60,
      'Afirmasi': 40,
      'Mutasi': 20,
    },
    passingGrade: 86.5,
    fasilitas: const <String>['Lab IPA', 'Perpustakaan'],
    urlPortalPpdb: 'https://lampung.siap-ppdb.com',
    alamatPosko: 'Jl. Teuku Umar No. 10, Kedaton, Bandar Lampung',
    fotoUtama: '',
  );
}

void main() {
  group('ExternalLauncherService — Rute Google Maps', () {
    test('buildGoogleMapsDirectionsUri membentuk URL Google Maps driving valid & menolak koordinat tidak valid', () {
      const ExternalLauncherService service = ExternalLauncherService();

      final Uri? uri = service.buildGoogleMapsDirectionsUri(
        latitude: -5.4216,
        longitude: 105.2654,
      );
      expect(uri, isNotNull);
      expect(
        uri.toString(),
        'https://www.google.com/maps/dir/?api=1&destination=-5.4216,105.2654&travelmode=driving',
      );

      final Uri? labeledUri = service.buildGoogleMapsDirectionsUri(
        latitude: -5.4216,
        longitude: 105.2654,
        label: 'SMAN 1 Bandar Lampung',
        kabupaten: 'Kota Bandar Lampung',
      );
      expect(labeledUri, isNotNull);
      expect(
        labeledUri.toString(),
        'https://www.google.com/maps/dir/?api=1&destination=SMAN%201%20Bandar%20Lampung%2C%20Kota%20Bandar%20Lampung&travelmode=driving',
      );

      final Uri? metroUri = service.buildGoogleMapsDirectionsUri(
        latitude: -5.1085,
        longitude: 105.3303,
        label: 'SMAN 1 Metro',
        kabupaten: 'Kota Metro',
      );
      expect(metroUri, isNotNull);
      expect(
        metroUri?.queryParameters['destination'],
        'SMAN 1 Metro, Kota Metro, Lampung',
      );

      final Uri? pinUri = service.buildGoogleMapsSearchUri(
        latitude: -5.4216,
        longitude: 105.2654,
        exactCoordinatesOnly: true,
      );
      expect(
        pinUri.toString(),
        'https://www.google.com/maps/search/?api=1&query=-5.4216,105.2654',
      );

      expect(
        service.buildGoogleMapsDirectionsUri(latitude: 95, longitude: 105.2),
        isNull,
      );
      expect(
        service.buildGoogleMapsDirectionsUri(latitude: -5.4, longitude: -181),
        isNull,
      );
      expect(
        service.buildGoogleMapsDirectionsUri(
          latitude: double.nan,
          longitude: 105.2,
        ),
        isNull,
      );
    });

    test('openGoogleMapsDirections mengembalikan gagal aman saat koordinat tidak valid', () async {
      const ExternalLauncherService service = ExternalLauncherService();
      final ExternalLaunchResult result =
          await service.openGoogleMapsDirections(
        latitude: 120.0,
        longitude: 105.0,
        label: 'Sekolah Uji',
      );
      expect(result.success, isFalse);
      expect(result.message, contains('Sekolah Uji'));
    });
  });

  group('ZonasiMapWidget — Render, Lingkaran Radius, Kontrol, & Mode Offline', () {
    const double userLat = -5.4000;
    const double userLng = 105.2600;

    final List<SchoolModel> testSchools = <SchoolModel>[
      _buildTestSchool(
        id: 'sch_safe',
        nama: 'SDN Uji Aman',
        jenjang: 'SD',
        lat: -5.4000,
        lng: 105.2630, // ~330 m (Sangat Aman)
      ),
      _buildTestSchool(
        id: 'sch_warn',
        nama: 'SMPN Uji Waspada',
        jenjang: 'SMP',
        lat: -5.4000,
        lng: 105.2700, // ~1.1 km (Waspada)
      ),
      _buildTestSchool(
        id: 'sch_risk',
        nama: 'SMAN Uji Berisiko',
        jenjang: 'SMA',
        lat: -5.4000,
        lng: 105.2800, // ~2.2 km (Berisiko)
      ),
    ];

    testWidgets('merender legenda, lingkaran 800m & 1500m, kontrol zoom/recenter, dan marker tanpa TileLayer saat enableNetworkTiles=false', (WidgetTester tester) async {
      final MapController mapController = MapController();
      addTearDown(mapController.dispose);
      SchoolModel? selectedSchool;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SizedBox.expand(
              child: ZonasiMapWidget(
                mapController: mapController,
                userLat: userLat,
                userLng: userLng,
                initialZoom: 13.0,
                recenterZoom: 14.0,
                schools: testSchools,
                enableNetworkTiles: false,
                onSchoolSelected: (SchoolModel s) => selectedSchool = s,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Pastikan TileLayer tidak dimount saat enableNetworkTiles == false
      expect(find.byType(TileLayer), findsNothing);
      expect(find.byType(FlutterMap), findsOneWidget);
      expect(find.byKey(const Key('zonasi_map_offline_overlay')), findsNothing);

      // Verifikasi CircleLayer memuat radius 800 m dan 1.500 m (useRadiusInMeter)
      final CircleLayer circleLayer =
          tester.widget<CircleLayer>(find.byType(CircleLayer));
      expect(circleLayer.circles.length, 2);
      expect(
        circleLayer.circles.map((CircleMarker c) => c.radius).toSet(),
        equals(<double>{800.0, 1500.0}),
      );
      expect(
        circleLayer.circles.every((CircleMarker c) => c.useRadiusInMeter),
        isTrue,
      );

      // Legenda mini pojok kiri atas
      expect(find.byKey(const Key('zonasi_map_legend')), findsOneWidget);
      expect(find.text('<=800m'), findsOneWidget);
      expect(find.text('<=1.5km'), findsOneWidget);
      expect(find.text('>1.5km'), findsOneWidget);

      // Marker lokasi pengguna & marker sekolah dengan label jenjang
      expect(find.byKey(const Key('map_user_location_marker')), findsOneWidget);
      expect(find.byKey(const Key('map_school_marker_sch_safe')), findsOneWidget);
      expect(find.byKey(const Key('map_school_marker_sch_warn')), findsOneWidget);
      expect(find.byKey(const Key('map_school_marker_sch_risk')), findsOneWidget);
      expect(find.text('SD'), findsOneWidget);
      expect(find.text('SMP'), findsOneWidget);
      expect(find.text('SMA'), findsOneWidget);

      // Interaksi ketuk marker memanggil callback onSchoolSelected
      await tester.tap(find.byKey(const Key('map_school_marker_sch_safe')));
      await tester.pumpAndSettle();
      expect(selectedSchool?.idSchool, 'sch_safe');

      // Tombol Zoom In (+), Zoom Out (-), dan Recenter berfungsi aman
      expect(find.byKey(const Key('zonasi_map_zoom_in')), findsOneWidget);
      expect(find.byKey(const Key('zonasi_map_zoom_out')), findsOneWidget);
      expect(find.byKey(const Key('zonasi_map_recenter')), findsOneWidget);

      final double initialZoom = mapController.camera.zoom;
      await tester.tap(find.byKey(const Key('zonasi_map_zoom_in')));
      await tester.pumpAndSettle();
      expect(mapController.camera.zoom, closeTo(initialZoom + 1.0, 0.01));

      await tester.tap(find.byKey(const Key('zonasi_map_zoom_out')));
      await tester.pumpAndSettle();
      expect(mapController.camera.zoom, closeTo(initialZoom, 0.01));

      mapController.move(const LatLng(-5.1131, 105.3067), 11.0);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('zonasi_map_recenter')));
      await tester.pumpAndSettle();
      expect(mapController.camera.center.latitude, closeTo(userLat, 0.001));
      expect(mapController.camera.center.longitude, closeTo(userLng, 0.001));
      expect(mapController.camera.zoom, closeTo(14.0, 0.01));
    });

    testWidgets('menampilkan overlay offline ringan saat ConnectivityProvider.isOnline == false', (WidgetTester tester) async {
      final _FakeConnectivityService connectivityService =
          _FakeConnectivityService(onlineValue: false);
      final ConnectivityProvider connectivityProvider = ConnectivityProvider(
        connectivityService: connectivityService,
      );
      addTearDown(() async {
        connectivityProvider.dispose();
        await connectivityService.dispose();
      });
      await connectivityProvider.initialize();

      await tester.pumpWidget(
        ChangeNotifierProvider<ConnectivityProvider>.value(
          value: connectivityProvider,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: ZonasiMapWidget(
                userLat: userLat,
                userLng: userLng,
                schools: testSchools,
                enableNetworkTiles: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('zonasi_map_offline_overlay')), findsOneWidget);
      expect(find.text(kMapOfflineOverlayMessage), findsOneWidget);
    });
  });

  group('SchoolMapPreviewSheet — Konten & Proteksi Offline Rute', () {
    testWidgets('menampilkan thumbnail, nama, badge, jarak Haversine, kuota, & aksi Detail / Rute Google Maps (online & offline)', (WidgetTester tester) async {
      final _FakeConnectivityService connectivityService =
          _FakeConnectivityService(onlineValue: true);
      final ConnectivityProvider connectivityProvider = ConnectivityProvider(
        connectivityService: connectivityService,
      );
      addTearDown(() async {
        connectivityProvider.dispose();
        await connectivityService.dispose();
      });
      await connectivityProvider.initialize();

      final _SpyDirectionsLauncherService spyLauncher =
          _SpyDirectionsLauncherService();
      final SchoolModel school = _buildTestSchool(
        id: 'sch_preview_1',
        nama: 'SMAN 1 Metro',
        jenjang: 'SMA',
        lat: -5.1145,
        lng: 105.3082,
        kabupaten: 'Kota Metro',
      );
      bool detailOpened = false;

      await tester.pumpWidget(
        ChangeNotifierProvider<ConnectivityProvider>.value(
          value: connectivityProvider,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: SchoolMapPreviewSheet(
                school: school,
                jarakMeter: 620,
                launcherService: spyLauncher,
                onOpenDetail: () => detailOpened = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SchoolPhotoView), findsOneWidget);
      expect(find.text('SMAN 1 Metro'), findsOneWidget);
      expect(find.text('SMA'), findsOneWidget);
      expect(find.text('Akreditasi A'), findsOneWidget);
      expect(find.text('Kota Metro'), findsOneWidget);
      expect(find.byType(ZonasiBadge), findsOneWidget);
      expect(find.textContaining('620 m'), findsWidgets);
      expect(find.text('Kuota: 240 kursi'), findsOneWidget);
      expect(find.text('Detail Sekolah'), findsOneWidget);
      expect(find.text('Rute Google Maps'), findsOneWidget);

      // Saat online, Rute Google Maps memanggil ExternalLauncherService
      await tester.tap(find.byKey(const Key('map_preview_directions_button')));
      await tester.pumpAndSettle();
      expect(spyLauncher.directionsCallCount, 1);
      expect(spyLauncher.lastLat, -5.1145);
      expect(spyLauncher.lastLng, 105.3082);
      expect(spyLauncher.lastLabel, 'SMAN 1 Metro');
      expect(spyLauncher.lastKabupaten, 'Kota Metro');
      expect(
        spyLauncher.lastDirectionsUri.toString(),
        'https://www.google.com/maps/dir/?api=1&destination=SMAN%201%20Metro%2C%20Kota%20Metro%2C%20Lampung&travelmode=driving',
      );

      // Saat offline, Rute Google Maps ditahan dengan showOfflineWarning
      connectivityService.setOnline(false);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('map_preview_directions_button')));
      await tester.pumpAndSettle();
      expect(spyLauncher.directionsCallCount, 1);
      expect(find.byKey(const Key('offline_warning_snackbar')), findsOneWidget);

      // Tombol Detail Sekolah memicu callback onOpenDetail
      await tester.tap(find.byKey(const Key('map_preview_detail_button')));
      await tester.pumpAndSettle();
      expect(detailOpened, isTrue);
    });
  });

  group('HomeScreen — Toggle Daftar / Peta, Filter Wilayah, & Bottom Sheet', () {
    testWidgets('dapat beralih Daftar <-> Peta, menggeser kamera saat ganti Kabupaten, & membuka preview bottom sheet saat pin diketuk', (WidgetTester tester) async {
      final _FakeConnectivityService connectivityService =
          _FakeConnectivityService(onlineValue: true);
      final ConnectivityProvider connectivityProvider = ConnectivityProvider(
        connectivityService: connectivityService,
      );
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: FirestoreService(forceLocalFallback: true),
        locationService: const _DisabledGpsLocationService(),
      );
      addTearDown(() async {
        schoolProvider.dispose();
        connectivityProvider.dispose();
        await connectivityService.dispose();
      });
      await connectivityProvider.initialize();
      await schoolProvider.loadSchools();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ConnectivityProvider>.value(
              value: connectivityProvider,
            ),
            ChangeNotifierProvider<SchoolProvider>.value(
              value: schoolProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const HomeScreen(enableNetworkTiles: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Awalnya mode Daftar menampilkan SchoolCard & toggle Daftar | Peta
      expect(find.byKey(const Key('home_view_mode_toggle')), findsOneWidget);
      expect(find.byType(SchoolCard), findsWidgets);
      expect(find.byKey(const Key('home_zonasi_map')), findsNothing);

      // Beralih ke mode Peta
      await tester.tap(find.byKey(const Key('home_view_mode_map')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_zonasi_map')), findsOneWidget);
      expect(find.byType(ZonasiMapWidget), findsOneWidget);
      expect(find.byType(TileLayer), findsNothing);
      expect(find.text('24 sekolah'), findsOneWidget);

      // Ganti filter ke Kabupaten Lampung Utara -> kamera otomatis bergeser ke SMAN 1 Kotabumi
      await tester.tap(find.byKey(const Key('home_region_filter_button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('region_filter_search_field')),
        'Lampung Utara',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('region_filter_option_Kabupaten Lampung Utara')),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 sekolah'), findsOneWidget);
      final SchoolModel kotabumi = schoolProvider.filteredSchools.first;
      final Finder markerFinder =
          find.byKey(Key('map_school_marker_${kotabumi.idSchool}'));
      expect(markerFinder, findsOneWidget);

      // Verifikasi kamera peta telah fokus ke sekitar SMAN 1 Kotabumi (zoom ~11–13)
      final ZonasiMapWidget mapWidget = tester.widget<ZonasiMapWidget>(
        find.byKey(const Key('home_zonasi_map')),
      );
      final MapCamera camera = mapWidget.mapController!.camera;
      expect(camera.center.latitude, closeTo(kotabumi.latitude, 0.05));
      expect(camera.center.longitude, closeTo(kotabumi.longitude, 0.05));
      expect(camera.zoom, inInclusiveRange(11.0, 13.5));

      // Ketuk pin sekolah -> muncul modal bottom sheet preview
      await tester.tap(markerFinder);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('school_map_preview_sheet')), findsOneWidget);
      expect(find.text(kotabumi.namaSekolah), findsOneWidget);
      expect(find.text('Detail Sekolah'), findsOneWidget);
      expect(find.text('Rute Google Maps'), findsOneWidget);

      // Tutup bottom sheet lalu kembali ke mode Daftar
      Navigator.of(tester.element(find.byKey(const Key('school_map_preview_sheet'))))
          .pop();
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home_view_mode_list')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('home_zonasi_map')), findsNothing);
      expect(find.byType(SchoolCard), findsOneWidget);
      expect(find.text('SMAN 1 Kotabumi'), findsOneWidget);
    });
  });

  group('SchoolDetailScreen — Mini-Map, Perbesar Peta, & Rute Google Maps', () {
    testWidgets('menampilkan kartu Lokasi & Peta Sekolah, mini-map, proteksi offline, & peta layar penuh', (WidgetTester tester) async {
      final _FakeConnectivityService connectivityService =
          _FakeConnectivityService(onlineValue: true);
      final ConnectivityProvider connectivityProvider = ConnectivityProvider(
        connectivityService: connectivityService,
      );
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: FirestoreService(forceLocalFallback: true),
        locationService: const _DisabledGpsLocationService(),
      );
      addTearDown(() async {
        schoolProvider.dispose();
        connectivityProvider.dispose();
        await connectivityService.dispose();
      });
      await connectivityProvider.initialize();
      await schoolProvider.loadSchools();

      final _SpyDirectionsLauncherService spyLauncher =
          _SpyDirectionsLauncherService();
      final SchoolModel school = lampungSchoolsData.first;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ConnectivityProvider>.value(
              value: connectivityProvider,
            ),
            ChangeNotifierProvider<SchoolProvider>.value(
              value: schoolProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: SchoolDetailScreen(
              school: school,
              launcherService: spyLauncher,
              enableNetworkTiles: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll ke kartu Lokasi & Peta Sekolah
      final Finder directionsButton =
          find.byKey(const Key('school_detail_directions_button'));
      await tester.scrollUntilVisible(
        directionsButton,
        280,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('Ringkasan & Peta'), findsOneWidget);
      expect(
        find.byKey(const Key('school_detail_location_map_card')),
        findsOneWidget,
      );
      expect(find.text('Alamat Posko Verifikasi'), findsOneWidget);
      expect(find.byKey(const Key('school_detail_mini_map')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const Key('school_detail_mini_map'))).height,
        175.0,
      );
      expect(find.byType(TileLayer), findsNothing);
      expect(find.text('Perbesar Peta'), findsOneWidget);
      expect(find.text('Rute Google Maps'), findsOneWidget);

      // Online -> ketuk "Arahkan via Google Maps" memanggil launcher service
      await tester.tap(directionsButton);
      await tester.pumpAndSettle();
      expect(spyLauncher.directionsCallCount, 1);
      expect(spyLauncher.lastLat, school.latitude);
      expect(spyLauncher.lastLng, school.longitude);
      expect(spyLauncher.lastLabel, school.namaSekolah);
      expect(spyLauncher.lastKabupaten, school.kabupaten);

      // Offline -> ditahan oleh showOfflineWarning
      connectivityService.setOnline(false);
      await tester.pumpAndSettle();
      await tester.tap(directionsButton);
      await tester.pumpAndSettle();
      expect(spyLauncher.directionsCallCount, 1);
      expect(find.byKey(const Key('offline_warning_snackbar')), findsOneWidget);

      // Kembalikan online & buka tampilan peta layar penuh
      connectivityService.setOnline(true);
      await tester.pumpAndSettle();
      final Finder expandButton =
          find.byKey(const Key('school_detail_expand_map_button'));
      await tester.ensureVisible(expandButton);
      await tester.tap(expandButton);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('school_full_map_screen')), findsOneWidget);
      expect(find.byKey(const Key('zonasi_map_zoom_in')), findsOneWidget);
      expect(find.byKey(const Key('zonasi_map_zoom_out')), findsOneWidget);
      expect(find.byKey(const Key('zonasi_map_recenter')), findsOneWidget);
      expect(
        find.byKey(const Key('full_map_focus_school_button')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('full_map_directions_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('full_map_directions_button')));
      await tester.pumpAndSettle();
      expect(spyLauncher.directionsCallCount, 2);
    });
  });
}
