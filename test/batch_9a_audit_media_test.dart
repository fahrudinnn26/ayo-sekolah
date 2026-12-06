import 'dart:io';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/seed/lampung_schools_data.dart';
import 'package:ayo_sekolah/data/services/external_launcher_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/photo_gallery_viewer.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _DisabledLocationService extends LocationService {
  const _DisabledLocationService();

  @override
  Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return const LocationResult(
      status: LocationStatus.serviceDisabled,
      pesan: 'GPS nonaktif pada pengujian Batch 9A.',
    );
  }
}

void main() {
  group('Batch 9A — Audit Dataset v2.2 & Bebas Foto Stok', () {
    test('File lampung_schools_data.dart bersih 100% dari URL images.unsplash.com', () {
      final File seedFile = File('lib/data/seed/lampung_schools_data.dart');
      expect(seedFile.existsSync(), isTrue);
      final String source = seedFile.readAsStringSync().toLowerCase();
      expect(source, isNot(contains('images.unsplash.com')));
      expect(source, isNot(contains('unsplash.com')));
    });

    test('24 sekolah memiliki koordinat valid wilayah Lampung, NPSN 8 digit, & koreksi hasil audit', () {
      expect(lampungSchoolsData.length, 24);
      for (final SchoolModel school in lampungSchoolsData) {
        expect(
          school.latitude,
          inInclusiveRange(-6.1, -3.7),
          reason: '${school.namaSekolah} latitude di luar Provinsi Lampung',
        );
        expect(
          school.longitude,
          inInclusiveRange(103.5, 106.0),
          reason: '${school.namaSekolah} longitude di luar Provinsi Lampung',
        );
        expect(
          RegExp(r'^[0-9]{8}$').hasMatch(school.npsn),
          isTrue,
          reason: 'NPSN ${school.npsn} (${school.namaSekolah}) harus 8 digit',
        );
      }

      final SchoolModel smpn2 = lampungSchoolsData.firstWhere(
        (SchoolModel s) => s.idSchool == 'sch_smpn2_bdl',
      );
      expect(smpn2.kecamatan, 'Rajabasa');
      expect(smpn2.alamatPosko, contains('Jl. Pramuka No. 108'));
      expect(smpn2.latitude, closeTo(-5.3768, 0.0001));

      final SchoolModel sman1Metro = lampungSchoolsData.firstWhere(
        (SchoolModel s) => s.idSchool == 'sch_sman1_metro',
      );
      expect(sman1Metro.kecamatan, 'Metro Timur');
      expect(sman1Metro.latitude, closeTo(-5.1085, 0.0001));

      final SchoolModel sman2Bdl = lampungSchoolsData.firstWhere(
        (SchoolModel s) => s.idSchool == 'sch_sman2_bdl',
      );
      expect(sman2Bdl.latitude, closeTo(-5.426328, 0.0001));
      expect(sman2Bdl.isPhotoVerified, isTrue);
      expect(sman2Bdl.fotoUtama, contains('res.cloudinary.com/x4dvinpt/'));
    });

    test('Skrip lokal tools/upload_real_school_photos.py tersedia dengan konfigurasi Cloudinary benar', () {
      final File scriptFile = File('tools/upload_real_school_photos.py');
      expect(scriptFile.existsSync(), isTrue);
      final String content = scriptFile.readAsStringSync();
      expect(content, contains('x4dvinpt'));
      expect(content, contains('ayo_sekolah_upload'));
      expect(content, contains('ayo_sekolah/schools'));
    });

    test('ExternalLauncherService mendukung query label+kabupaten, fallback koordinat, & pin maps/search', () {
      const ExternalLauncherService launcher = ExternalLauncherService();

      final Uri? queryDir = launcher.buildGoogleMapsDirectionsUri(
        latitude: -4.491420,
        longitude: 105.231975,
        label: 'SMAN 1 Menggala',
        kabupaten: 'Kabupaten Tulang Bawang',
      );
      expect(queryDir, isNotNull);
      expect(
        queryDir!.queryParameters['destination'],
        'SMAN 1 Menggala, Kabupaten Tulang Bawang, Lampung',
      );

      final Uri? fallbackDir = launcher.buildGoogleMapsDirectionsUri(
        latitude: -4.491420,
        longitude: 105.231975,
        label: '   ',
      );
      expect(
        fallbackDir.toString(),
        'https://www.google.com/maps/dir/?api=1&destination=-4.49142,105.231975&travelmode=driving',
      );

      final Uri? labelPin = launcher.buildGoogleMapsSearchUri(
        latitude: -5.426328,
        longitude: 105.255115,
        label: 'SMAN 2 Bandar Lampung',
        kabupaten: 'Kota Bandar Lampung',
      );
      expect(labelPin!.host, 'www.google.com');
      expect(labelPin.path, '/maps/search/');
      expect(
        labelPin.queryParameters['query'],
        'SMAN 2 Bandar Lampung, Kota Bandar Lampung',
      );

      final Uri? exactPin = launcher.buildGoogleMapsSearchUri(
        latitude: -5.426328,
        longitude: 105.255115,
        label: 'SMAN 2 Bandar Lampung',
        exactCoordinatesOnly: true,
      );
      expect(
        exactPin.toString(),
        'https://www.google.com/maps/search/?api=1&query=-5.426328,105.255115',
      );
    });
  });

  group('Batch 9A — Sinkronisasi Paksa Admin v2.2', () {
    test('syncLampungSchoolsV2ForAdmin menimpa koordinat lama & membersihkan URL Unsplash sambil menjaga sekolah kustom', () async {
      final FirestoreService firestoreService =
          FirestoreService(forceLocalFallback: true);
      final SchoolModel seedWithPhoto = lampungSchoolsData.firstWhere(
        (SchoolModel s) => s.idSchool == 'sch_sman2_bdl',
      );
      final SchoolModel seedSman9 = lampungSchoolsData.firstWhere(
        (SchoolModel s) => s.idSchool == 'sch_sman9_bdl',
      );
      expect(seedSman9.isPhotoVerified, isTrue);
      expect(seedSman9.fotoUtama, contains('res.cloudinary.com/x4dvinpt/'));

      // Simulasikan data v2.0/v2.1 lama (koordinat lama + URL Unsplash)
      await firestoreService.saveSchool(
        seedWithPhoto.copyWith(
          latitude: -5.4114,
          longitude: 105.2528,
          fotoUtama: 'https://images.unsplash.com/photo-1562774053-701939374585',
          isPhotoVerified: false,
          galeriFasilitas: const <FacilityDocModel>[
            FacilityDocModel(
              nama: 'Stok Lama',
              fotoUrl: 'https://images.unsplash.com/photo-1562774053-701939374585',
            ),
          ],
        ),
      );
      await firestoreService.saveSchool(
        seedSman9.copyWith(
          latitude: -5.4008,
          longitude: 105.2494,
          fotoUtama: 'https://images.unsplash.com/photo-1541339907198-e08756dedf3f',
          isPhotoVerified: false,
          galeriFasilitas: const <FacilityDocModel>[
            FacilityDocModel(
              nama: 'Stok Lama',
              fotoUrl: 'https://images.unsplash.com/photo-1541339907198-e08756dedf3f',
            ),
          ],
        ),
      );
      await firestoreService.saveSchool(
        const SchoolModel(
          idSchool: 'sch_custom_operator_9a',
          namaSekolah: 'SMAN 3 Metro (Kustom)',
          jenjang: 'SMA',
          status: 'Negeri',
          akreditasi: 'A',
          kabupaten: 'Kota Metro',
          kecamatan: 'Metro Barat',
          latitude: -5.1200,
          longitude: 105.2900,
          kontakWa: '',
          kuota: <String, int>{'Zonasi': 100},
          passingGrade: 83.0,
          fasilitas: <String>['Perpustakaan'],
          urlPortalPpdb: 'https://lampung.siap-ppdb.com',
          alamatPosko: 'Metro Barat',
        ),
      );

      final SchoolProvider provider = SchoolProvider(
        firestoreService: firestoreService,
        locationService: const _DisabledLocationService(),
      );
      addTearDown(provider.dispose);

      final SchoolSyncResult? result =
          await provider.syncLampungSchoolsV2ForAdmin();
      expect(result, isNotNull);
      expect(result!.syncedSeedCount, 24);
      expect(result.totalSchoolCount, 25);
      expect(result.alreadyUpToDate, isFalse);

      final SchoolModel? updatedSman2 =
          await firestoreService.getSchoolById('sch_sman2_bdl');
      expect(updatedSman2!.latitude, seedWithPhoto.latitude);
      expect(updatedSman2.longitude, seedWithPhoto.longitude);
      expect(updatedSman2.fotoUtama, seedWithPhoto.fotoUtama);
      expect(updatedSman2.isPhotoVerified, isTrue);
      expect(updatedSman2.galeriFasilitas.length, seedWithPhoto.galeriFasilitas.length);

      final SchoolModel? updatedSman9 =
          await firestoreService.getSchoolById('sch_sman9_bdl');
      expect(updatedSman9!.latitude, seedSman9.latitude);
      expect(updatedSman9.longitude, seedSman9.longitude);
      expect(updatedSman9.fotoUtama, seedSman9.fotoUtama);
      expect(updatedSman9.fotoUtama, isNot(contains('unsplash.com')));
      expect(
        updatedSman9.galeriFasilitas.length,
        seedSman9.galeriFasilitas.length,
      );
      expect(updatedSman9.isPhotoVerified, isTrue);

      // Pastikan seluruh 24 sekolah seed kini memiliki foto asli Cloudinary terverifikasi
      final int verifiedSeedCount = lampungSchoolsData
          .where(
            (SchoolModel s) =>
                s.isPhotoVerified &&
                SchoolModel.isCloudinaryPhotoUrl(s.fotoUtama) &&
                s.galeriFasilitas.isNotEmpty,
          )
          .length;
      expect(verifiedSeedCount, 24);

      // Sekolah kustom Admin tetap terjaga
      expect(
        await firestoreService.getSchoolById('sch_custom_operator_9a'),
        isNotNull,
      );

      // Sinkronisasi otomatis lanjutan tidak menganggap fotoUtama='' sebagai legacy
      await firestoreService.syncLampungSchoolsV2();
      expect(firestoreService.lastSyncResult?.alreadyUpToDate, isTrue);
    });
  });

  group('Batch 9A — Placeholder Jujur Adaptif Light/Dark & Empty State Galeri', () {
    testWidgets('SchoolPhotoView menampilkan "Foto asli belum tersedia" & adaptif Light/Dark Mode', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: SchoolPhotoView(
              imageUrl: '',
              width: 300,
              height: 180,
            ),
          ),
        ),
      );
      expect(find.text('Foto asli belum tersedia'), findsOneWidget);
      final Container lightBg = tester.widget<Container>(
        find.descendant(
          of: find.byType(SchoolPhotoFallback),
          matching: find.byWidgetPredicate(
            (Widget w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).gradient != null,
          ),
        ),
      );
      final List<Color> lightColors =
          ((lightBg.decoration! as BoxDecoration).gradient! as LinearGradient)
              .colors;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          themeAnimationDuration: Duration.zero,
          home: const Scaffold(
            body: SchoolPhotoView(
              imageUrl: '',
              width: 300,
              height: 180,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Foto asli belum tersedia'), findsOneWidget);
      final Container darkBg = tester.widget<Container>(
        find.descendant(
          of: find.byType(SchoolPhotoFallback),
          matching: find.byWidgetPredicate(
            (Widget w) => w is Container && w.decoration is BoxDecoration && (w.decoration! as BoxDecoration).gradient != null,
          ),
        ),
      );
      final List<Color> darkColors =
          ((darkBg.decoration! as BoxDecoration).gradient! as LinearGradient)
              .colors;

      expect(darkColors.first, isNot(equals(lightColors.first)));
    });

    testWidgets('SchoolDetailScreen menampilkan placeholder hero jujur & empty state galeri fasilitas saat foto kosong', (WidgetTester tester) async {
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: FirestoreService(forceLocalFallback: true),
        locationService: const _DisabledLocationService(),
      );
      addTearDown(schoolProvider.dispose);
      await schoolProvider.loadSchools();

      final SchoolModel noPhotoSchool = lampungSchoolsData.first.copyWith(
        fotoUtama: '',
        isPhotoVerified: false,
        galeriFasilitas: const <FacilityDocModel>[],
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<SchoolProvider>.value(
          value: schoolProvider,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: SchoolDetailScreen(
              school: noPhotoSchool,
              enableNetworkTiles: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Hero header menampilkan placeholder jujur & tidak membuka viewer kosong
      expect(find.text('Foto asli belum tersedia'), findsOneWidget);
      expect(
        find.byKey(const Key('school_detail_photo_count_badge')),
        findsNothing,
      );
      await tester.tap(find.byKey(const Key('school_detail_hero_photo')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoGalleryViewer), findsNothing);

      // Pindah ke Tab Dokumentasi & Fasilitas
      final Finder docTab = find.byKey(const Key('detail_tab_dokumentasi'));
      await tester.ensureVisible(docTab);
      await tester.tap(docTab);
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('school_detail_gallery_empty_state')),
        findsOneWidget,
      );
      expect(
        find.text(
          'Dokumentasi foto fasilitas belum diunggah oleh Operator Sekolah',
        ),
        findsOneWidget,
      );
      // Daftar chip fasilitas tetap ditampilkan
      expect(find.text('Daftar Fasilitas'), findsOneWidget);
      expect(find.text(noPhotoSchool.fasilitas.first), findsOneWidget);
    });
  });
}
