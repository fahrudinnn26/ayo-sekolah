import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/seed/lampung_schools_data.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/external_launcher_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/main.dart';
import 'package:ayo_sekolah/presentation/screens/photo_gallery_viewer.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FixedGpsLocationService extends LocationService {
  const _FixedGpsLocationService(this.koordinat);

  final KoordinatLokasi koordinat;

  @override
  Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return LocationResult(
      status: LocationStatus.success,
      koordinat: koordinat,
      pesan: 'Lokasi GPS berhasil dideteksi.',
    );
  }
}

class _DisabledGpsLocationService extends LocationService {
  const _DisabledGpsLocationService();

  @override
  Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return const LocationResult(
      status: LocationStatus.serviceDisabled,
      pesan: 'GPS nonaktif pada pengujian.',
    );
  }
}

class _SpyLauncherService extends ExternalLauncherService {
  _SpyLauncherService();

  Uri? lastWhatsAppUri;
  String? lastPortalUrl;

  @override
  Future<ExternalLaunchResult> openWhatsAppShare({
    required String namaSekolah,
    String? jenjang,
    String? jalurPilihan,
    String? customMessage,
  }) async {
    lastWhatsAppUri = buildWhatsAppShareUri(
      namaSekolah: namaSekolah,
      jenjang: jenjang,
      jalurPilihan: jalurPilihan,
      customMessage: customMessage,
    );
    return ExternalLaunchResult(
      success: true,
      message: 'OK WA Share',
      uri: lastWhatsAppUri,
    );
  }

  @override
  Future<ExternalLaunchResult> openPortalPpdb(String urlPortal) async {
    lastPortalUrl = urlPortal;
    return ExternalLaunchResult(
      success: true,
      message: 'OK Portal',
      uri: buildPortalUri(urlPortal),
    );
  }
}

void main() {
  group('FacilityDocModel & SchoolModel backward-compatibility', () {
    test('FacilityDocModel serialisasi fromMap/toMap, copyWith, & isCloudinaryVerified', () {
      const FacilityDocModel seedDoc = FacilityDocModel(
        nama: 'Perpustakaan Digital',
        fotoUrl:
            'https://images.unsplash.com/photo-1521587760476-6c12a4b040da?auto=format&fit=crop&w=900&q=80',
        keterangan: 'Ruang baca modern untuk siswa.',
      );

      expect(seedDoc.isCloudinaryVerified, isFalse);
      final Map<String, dynamic> map = seedDoc.toMap();
      expect(map['nama'], 'Perpustakaan Digital');
      expect(map['keterangan'], 'Ruang baca modern untuk siswa.');

      final FacilityDocModel restored = FacilityDocModel.fromMap(map);
      expect(restored, seedDoc);

      final FacilityDocModel cloudDoc = seedDoc.copyWith(
        fotoUrl:
            'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/perpus.jpg',
      );
      expect(cloudDoc.isCloudinaryVerified, isTrue);

      final FacilityDocModel emptyDoc =
          FacilityDocModel.fromMap(<String, dynamic>{});
      expect(emptyDoc.nama, '');
      expect(emptyDoc.fotoUrl, '');
      expect(emptyDoc.keterangan, '');
    });

    test('SchoolModel.fromMap aman untuk dokumen lama tanpa field Batch 5C', () {
      final SchoolModel legacy = SchoolModel.fromMap(
        <String, dynamic>{
          'namaSekolah': 'SMAN Lama Bandar Lampung',
          'jenjang': 'SMA',
          'status': 'Negeri',
          'akreditasi': 'A',
          'latitude': -5.42,
          'longitude': 105.26,
          'kontakWa': '',
          'kuota': <String, int>{'Zonasi': 100},
          'passingGrade': 85.0,
          'fasilitas': <String>['Lab IPA', 'Perpustakaan'],
          'urlPortalPpdb': 'https://lampung.siap-ppdb.com',
          'alamatPosko': 'Jl. Contoh No. 1',
        },
        documentId: 'legacy_sch_1',
      );

      expect(legacy.idSchool, 'legacy_sch_1');
      expect(legacy.kabupaten, 'Kota Bandar Lampung');
      expect(legacy.kecamatan, '');
      expect(legacy.npsn, '');
      expect(legacy.fotoUtama, '');
      expect(legacy.galeriFasilitas, isEmpty);
      expect(legacy.websiteResmi, '');
      expect(legacy.isPhotoVerified, isFalse);
      expect(legacy.fasilitas, <String>['Lab IPA', 'Perpustakaan']);
    });

    test('SchoolModel round-trip toMap/fromMap & deteksi otomatis foto Cloudinary', () {
      final SchoolModel cloudFromMap = SchoolModel.fromMap(
        <String, dynamic>{
          'idSchool': 'sch_cloud_1',
          'namaSekolah': 'SMAN 1 Metro',
          'jenjang': 'SMA',
          'status': 'Negeri',
          'akreditasi': 'A',
          'kabupaten': 'Kota Metro',
          'kecamatan': 'Metro Pusat',
          'npsn': '10807561',
          'latitude': -5.1145,
          'longitude': 105.3082,
          'kontakWa': '',
          'kuota': <String, int>{'Zonasi': 150, 'Prestasi': 90},
          'passingGrade': 88.5,
          'fasilitas': <String>['Lab Komputer'],
          'urlPortalPpdb': 'https://lampung.siap-ppdb.com',
          'websiteResmi': 'https://sman1metro.sch.id',
          'alamatPosko': 'Jl. AH Nasution',
          'fotoUtama':
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/sman1metro.jpg',
          'galeriFasilitas': <Map<String, dynamic>>[
            <String, dynamic>{
              'nama': 'Gerbang Utama',
              'fotoUrl':
                  'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/gerbang.jpg',
              'keterangan': 'Foto resmi operator sekolah.',
            },
          ],
        },
      );

      expect(cloudFromMap.isPhotoVerified, isTrue);
      expect(cloudFromMap.kabupaten, 'Kota Metro');
      expect(cloudFromMap.npsn, '10807561');
      expect(cloudFromMap.galeriFasilitas.length, 1);

      final SchoolModel roundTrip = SchoolModel.fromMap(cloudFromMap.toMap());
      expect(roundTrip, cloudFromMap);
    });
  });

  group('LampungRegions (15 Kabupaten/Kota) & Dataset 24 Sekolah', () {
    test('LampungRegions memuat tepat 15 Kabupaten/Kota & findNearestKabupaten akurat', () {
      expect(LampungRegions.regions.length, 15);
      expect(LampungRegions.daftarKabupaten.toSet().length, 15);
      expect(LampungRegions.daftarFilterWilayah.length, 16);
      expect(
        LampungRegions.daftarFilterWilayah.first,
        LampungRegions.semuaLampung,
      );

      expect(findNearestKabupaten(-5.4216, 105.2654), 'Kota Bandar Lampung');
      expect(findNearestKabupaten(-5.1145, 105.3082), 'Kota Metro');
      expect(findNearestKabupaten(-5.7302, 105.5988), 'Kabupaten Lampung Selatan');
      expect(findNearestKabupaten(-4.8288, 104.8856), 'Kabupaten Lampung Utara');
      expect(findNearestKabupaten(-5.0235, 104.0664), 'Kabupaten Lampung Barat');
      expect(findNearestKabupaten(-4.0318, 105.3395), 'Kabupaten Mesuji');
      expect(findNearestKabupaten(-5.1912, 103.9348), 'Kabupaten Pesisir Barat');
      expect(findNearestKabupaten(-5.3574, 104.9768), 'Kabupaten Pringsewu');

      expect(
        LampungRegions.shortLabel('Kabupaten Lampung Utara'),
        'Kab. Lampung Utara',
      );
      expect(
        LampungRegions.shortLabel('Kota Bandar Lampung'),
        'Kota Bandar Lampung',
      );
    });

    test('Dataset lampungSchoolsData berisi 24 sekolah negeri mencakup 15 Kab/Kota & aman tanpa WA dummy', () {
      expect(lampungSchoolsData.length, 24);

      final Set<String> uniqueIds =
          lampungSchoolsData.map((SchoolModel s) => s.idSchool).toSet();
      expect(uniqueIds.length, 24);

      // Pastikan seluruh 10 ID sekolah pilot Bandar Lampung dipertahankan
      const List<String> requiredBdlIds = <String>[
        'sch_sdn1_sukarame',
        'sch_sdn2_rawalaut',
        'sch_smpn1_bdl',
        'sch_smpn2_bdl',
        'sch_smpn22_bdl',
        'sch_sman1_bdl',
        'sch_sman2_bdl',
        'sch_sman9_bdl',
        'sch_smkn2_bdl',
        'sch_smkn4_bdl',
      ];
      for (final String id in requiredBdlIds) {
        expect(uniqueIds.contains(id), isTrue, reason: 'ID $id harus ada');
      }

      // Seluruh 15 Kabupaten/Kota wajib terwakili
      final Set<String> coveredRegions =
          lampungSchoolsData.map((SchoolModel s) => s.kabupaten).toSet();
      expect(coveredRegions, equals(LampungRegions.daftarKabupaten.toSet()));

      // Seluruh jenjang SD, SMP, SMA, SMK tersedia
      final Set<String> jenjangSet =
          lampungSchoolsData.map((SchoolModel s) => s.jenjang).toSet();
      expect(jenjangSet, containsAll(<String>['SD', 'SMP', 'SMA', 'SMK']));

      // Validasi NPSN unik, kontakWa kosong (aman), bebas foto stok Unsplash,
      // serta konsistensi foto asli Cloudinary (terverifikasi) atau kosong jujur
      final Set<String> npsnSet = <String>{};
      int verifiedCount = 0;
      for (final SchoolModel school in lampungSchoolsData) {
        expect(school.status, 'Negeri');
        expect(school.kontakWa, isEmpty,
            reason: '${school.namaSekolah} tidak boleh memakai nomor WA dummy');
        expect(school.npsn, isNotEmpty);
        expect(npsnSet.add(school.npsn), isTrue,
            reason: 'NPSN ${school.npsn} duplikat');
        expect(school.fotoUtama.toLowerCase(), isNot(contains('images.unsplash.com')),
            reason: '${school.namaSekolah} tidak boleh memakai URL stok Unsplash');
        for (final FacilityDocModel doc in school.galeriFasilitas) {
          expect(
            doc.fotoUrl.toLowerCase(),
            isNot(contains('images.unsplash.com')),
            reason: 'Galeri ${school.namaSekolah} tidak boleh memakai Unsplash',
          );
        }
        if (school.fotoUtama.isNotEmpty) {
          verifiedCount++;
          expect(
            SchoolModel.isCloudinaryPhotoUrl(school.fotoUtama),
            isTrue,
            reason: '${school.namaSekolah} fotoUtama wajib di Cloudinary x4dvinpt',
          );
          expect(school.isPhotoVerified, isTrue);
        } else {
          expect(school.isPhotoVerified, isFalse);
          expect(school.galeriFasilitas, isEmpty);
        }
      }
      expect(verifiedCount, greaterThanOrEqualTo(7));
    });
  });

  group('FirestoreService v2 sync, fetchSchools hemat kuota, & SchoolProvider', () {
    test('syncLampungSchoolsV2 menambah 24 sekolah tanpa menghapus data custom Admin & menjaga foto Cloudinary', () async {
      final FirestoreService service =
          FirestoreService(forceLocalFallback: true);

      // Tambah 1 sekolah custom Admin + 1 sekolah seed yang fotonya sudah verified Cloudinary
      await service.upsertSchool(
        const SchoolModel(
          idSchool: 'sch_admin_custom_1',
          namaSekolah: 'SMAN 2 Metro (Admin)',
          jenjang: 'SMA',
          status: 'Negeri',
          akreditasi: 'A',
          kabupaten: 'Kota Metro',
          kecamatan: 'Metro Timur',
          latitude: -5.1200,
          longitude: 105.3200,
          kontakWa: '',
          kuota: <String, int>{'Zonasi': 120},
          passingGrade: 84.0,
          fasilitas: <String>['Lab IPA'],
          urlPortalPpdb: 'https://lampung.siap-ppdb.com',
          alamatPosko: 'Jl. Ki Hajar Dewantara, Metro',
        ),
      );
      await service.upsertSchool(
        lampungSchoolsData.first.copyWith(
          fotoUtama:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/verified.jpg',
          isPhotoVerified: true,
        ),
      );

      await service.syncLampungSchoolsV2();

      final List<SchoolModel> all =
          await service.fetchSchools(kabupaten: LampungRegions.semuaLampung);
      expect(all.length, 25);
      expect(
        all.any((SchoolModel s) => s.idSchool == 'sch_admin_custom_1'),
        isTrue,
      );

      final SchoolModel? verifiedSchool =
          await service.getSchoolById(lampungSchoolsData.first.idSchool);
      expect(verifiedSchool?.isPhotoVerified, isTrue);
      expect(
        verifiedSchool?.fotoUtama,
        contains('res.cloudinary.com/x4dvinpt'),
      );

      // Filter per kabupaten hanya mengembalikan sekolah pada wilayah tersebut
      final List<SchoolModel> metroSchools =
          await service.fetchSchools(kabupaten: 'Kota Metro');
      expect(metroSchools.length, 2);
      expect(
        metroSchools.every((SchoolModel s) => s.kabupaten == 'Kota Metro'),
        isTrue,
      );

      final List<SchoolModel> bdlSchools =
          await service.fetchSchools(kabupaten: 'Kota Bandar Lampung');
      expect(bdlSchools.length, 10);
    });

    test('SchoolProvider filter kabupaten, cache lintas wilayah, lokasi manual provinsi, & GPS terdekat', () async {
      final SchoolProvider provider = SchoolProvider(
        firestoreService: FirestoreService(forceLocalFallback: true),
        locationService: const _FixedGpsLocationService(
          KoordinatLokasi(latitude: -5.1145, longitude: 105.3082),
        ),
      );
      addTearDown(provider.dispose);

      await provider.initialize();
      expect(provider.selectedKabupaten, LampungRegions.semuaLampung);
      expect(provider.availableKabupaten.length, 16);
      expect(provider.allSchools.length, 24);
      expect(provider.isUsingGps, isTrue);
      expect(provider.detectedGpsKabupaten, 'Kota Metro');
      expect(provider.allSchools.first.idSchool, 'sch_sman1_metro');

      // Filter ke Kabupaten Lampung Utara
      await provider.selectKabupaten('Kabupaten Lampung Utara');
      expect(provider.activeHeaderRegionLabel, 'Kabupaten Lampung Utara');
      expect(provider.filteredSchools.length, 1);
      expect(
        provider.filteredSchools.first.namaSekolah,
        'SMAN 1 Kotabumi',
      );

      // Bookmark/lookup sekolah lintas kabupaten tetap ditemukan lewat cache
      expect(provider.getSchoolById('sch_sman2_bdl'), isNotNull);

      // Reset filter mengembalikan ke Semua Lampung (24 sekolah)
      await provider.resetFilters();
      expect(provider.selectedKabupaten, LampungRegions.semuaLampung);
      expect(provider.allSchools.length, 24);

      // Pilih lokasi manual pusat Kabupaten Lampung Barat (Liwa)
      provider.setFallbackKabupaten('Kabupaten Lampung Barat');
      expect(provider.isUsingGps, isFalse);
      expect(provider.selectedManualKecamatan, isNull);
      expect(provider.allSchools.first.idSchool, 'sch_sman1_liwa');
    });

    test('ExternalLauncherService aman saat kontakWa kosong meski usePilotSafeMode=false', () async {
      final _SpyLauncherService launcher = _SpyLauncherService();
      final SchoolModel noWaSchool = lampungSchoolsData.first;
      expect(launcher.hasVerifiedWhatsAppNumber(noWaSchool), isFalse);

      final ExternalLaunchResult waResult =
          await launcher.contactSchoolCommittee(
        noWaSchool,
        usePilotSafeMode: false,
      );
      expect(waResult.success, isTrue);
      expect(
        launcher.lastWhatsAppUri.toString(),
        startsWith('https://wa.me/?text='),
      );

      await launcher.openSchoolWebsiteOrPortal(noWaSchool);
      expect(launcher.lastPortalUrl, noWaSchool.websiteResmi);
    });
  });

  group('Widget Tests: SchoolPhotoView, Filter Wilayah HomeScreen, Detail & PhotoGalleryViewer', () {
    testWidgets('SchoolPhotoView menampilkan fallback ilustrasi rapi bila URL kosong & mendukung borderRadius', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SchoolPhotoView(
              imageUrl: '',
              width: 240,
              height: 140,
              borderRadius: BorderRadius.circular(16),
              fallbackLabel: 'SMAN 1 Liwa',
            ),
          ),
        ),
      );

      expect(find.byType(ClipRRect), findsOneWidget);
      expect(find.byType(SchoolPhotoFallback), findsOneWidget);
      expect(find.byIcon(Icons.apartment_rounded), findsOneWidget);
      expect(find.text('SMAN 1 Liwa'), findsOneWidget);
    });

    testWidgets('HomeScreen mengubah header dinamis & daftar sekolah saat memilih Kabupaten Lampung Utara', (WidgetTester tester) async {
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: AppUserModel(
          uid: 'user_5c_1',
          nama: 'Tari Siswa',
          email: 'tari@example.com',
          role: AppUserModel.roleSiswa,
          createdAt: DateTime(2026, 1, 1),
        ),
      );
      addTearDown(authService.dispose);

      await tester.pumpWidget(
        AyoSekolahApp(
          skipSplash: true,
          firestoreService: FirestoreService(forceLocalFallback: true),
          locationService: const _DisabledGpsLocationService(),
          authService: authService,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Radar Zonasi • Provinsi Lampung'), findsOneWidget);
      expect(find.text('24 sekolah ditemukan'), findsOneWidget);

      await tester.tap(find.byKey(const Key('home_region_filter_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('region_filter_sheet')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('region_filter_search_field')),
        'Lampung Utara',
      );
      await tester.pumpAndSettle();

      await tester.tap(
        find.byKey(const Key('region_filter_option_Kabupaten Lampung Utara')),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Radar Zonasi • Kabupaten Lampung Utara'),
        findsOneWidget,
      );
      expect(find.text('1 sekolah ditemukan'), findsOneWidget);
      expect(find.text('SMAN 1 Kotabumi'), findsOneWidget);

      // Reset cepat wilayah lewat tombol close pada chip wilayah
      await tester.tap(find.byKey(const Key('home_region_filter_clear')));
      await tester.pumpAndSettle();
      expect(find.text('Radar Zonasi • Provinsi Lampung'), findsOneWidget);
      expect(find.text('24 sekolah ditemukan'), findsOneWidget);
    });

    testWidgets('SchoolDetailScreen menampilkan hero image, badge status foto, carousel galeri, dialog WA aman, & membuka PhotoGalleryViewer', (WidgetTester tester) async {
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: FirestoreService(forceLocalFallback: true),
        locationService: const _DisabledGpsLocationService(),
      );
      await schoolProvider.loadSchools();
      final _SpyLauncherService spyLauncher = _SpyLauncherService();
      final SchoolModel school = lampungSchoolsData.first;

      await tester.pumpWidget(
        ChangeNotifierProvider<SchoolProvider>.value(
          value: schoolProvider,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: SchoolDetailScreen(
              school: school,
              launcherService: spyLauncher,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Badge status foto asli Cloudinary terverifikasi & info NPSN pada tab Ringkasan
      final int expectedCount =
          PhotoGalleryViewer.buildSchoolGallery(school).length;
      expect(expectedCount, greaterThanOrEqualTo(2));
      expect(find.byKey(const Key('school_detail_hero_photo')), findsOneWidget);
      expect(find.text('Foto Cloudinary Terverifikasi'), findsOneWidget);
      expect(find.text('NPSN'), findsOneWidget);
      expect(find.text(school.npsn), findsOneWidget);

      // Ketuk hero image -> buka PhotoGalleryViewer pada halaman 1 / N
      await tester.tap(find.byKey(const Key('school_detail_hero_photo')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoGalleryViewer), findsOneWidget);
      expect(find.byKey(const Key('photo_gallery_viewer')), findsOneWidget);
      expect(find.text('1 / $expectedCount'), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);

      // Geser ke foto berikutnya -> indikator menjadi 2 / N
      await tester.drag(
        find.byKey(const Key('gallery_page_view')),
        const Offset(-500, 0),
      );
      await tester.pumpAndSettle();
      expect(find.text('2 / $expectedCount'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('photo_gallery_viewer')),
          matching: find.text(school.galeriFasilitas[1].nama),
        ),
        findsWidgets,
      );

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Beralih ke tab Dokumentasi & Fasilitas lalu ketuk foto galeri ke-2
      final Finder docTab = find.byKey(const Key('detail_tab_dokumentasi'));
      await tester.ensureVisible(docTab);
      await tester.tap(docTab);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('school_detail_gallery_section')),
        findsOneWidget,
      );

      final Finder galleryCard =
          find.byKey(const Key('school_detail_gallery_item_1'));
      await tester.scrollUntilVisible(
        galleryCard,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      await tester.tap(galleryCard);
      await tester.pumpAndSettle();
      expect(find.text('2 / $expectedCount'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Dialog konsultasi WA saat kontakWa kosong menawarkan Situs Resmi, Salin Pesan, & Buka WhatsApp
      final Finder waButton = find.byKey(const Key('school_detail_wa_button'));
      await tester.tap(waButton);
      await tester.pumpAndSettle();
      expect(find.text('Konsultasi Panitia Sekolah'), findsOneWidget);
      expect(find.byKey(const Key('wa_pilot_portal_button')), findsOneWidget);
      expect(find.byKey(const Key('wa_pilot_copy_button')), findsOneWidget);
      expect(find.byKey(const Key('wa_pilot_open_button')), findsOneWidget);
      await tester.tap(find.byKey(const Key('wa_pilot_portal_button')));
      await tester.pumpAndSettle();
      expect(spyLauncher.lastPortalUrl, school.websiteResmi);
    });

    testWidgets('SchoolDetailScreen menampilkan badge "Foto Cloudinary Terverifikasi" bila isPhotoVerified == true', (WidgetTester tester) async {
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: FirestoreService(forceLocalFallback: true),
        locationService: const _DisabledGpsLocationService(),
      );
      await schoolProvider.loadSchools();
      final SchoolModel verifiedSchool = lampungSchoolsData.first.copyWith(
        fotoUtama:
            'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/gedung.jpg',
        isPhotoVerified: true,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<SchoolProvider>.value(
          value: schoolProvider,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: SchoolDetailScreen(school: verifiedSchool),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Foto Cloudinary Terverifikasi'), findsOneWidget);
    });
  });
}
