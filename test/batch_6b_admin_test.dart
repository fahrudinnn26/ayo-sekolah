import 'dart:async';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/registration_draft_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/admin_dashboard_screen.dart';
import 'package:ayo_sekolah/presentation/screens/admin_school_form_screen.dart';
import 'package:ayo_sekolah/presentation/screens/map_location_picker_screen.dart';
import 'package:ayo_sekolah/presentation/screens/tracking_sandbox_screen.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeConnectivityService extends ConnectivityService {
  _FakeConnectivityService({this.online = true});

  bool online;
  final StreamController<List<ConnectivityResult>> _controller =
      StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _controller.stream;

  @override
  Future<bool> hasInternetConnection() async => online;

  void setOnline(bool value) {
    online = value;
    _controller.add(
      value
          ? const <ConnectivityResult>[ConnectivityResult.wifi]
          : const <ConnectivityResult>[ConnectivityResult.none],
    );
  }

  Future<void> dispose() => _controller.close();
}

class _FakeLocationService extends LocationService {
  const _FakeLocationService({this.result});

  final LocationResult? result;

  @override
  Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return result ??
        const LocationResult(
          status: LocationStatus.success,
          koordinat: KoordinatLokasi(latitude: -5.114500, longitude: 105.307800),
          pesan: 'GPS sukses pada pengujian.',
        );
  }
}

void main() {
  group('Batch 6B — Unit Test Model, FirestoreService, & Provider Admin', () {
    test(
      'RegistrationDraftModel backward-compatible untuk catatanOperator & validatedBy',
      () {
        final RegistrationDraftModel legacy = RegistrationDraftModel.fromMap(
          <String, dynamic>{
            'idSchool': 'sman1_metro',
            'namaSekolah': 'SMAN 1 Metro',
            'namaSiswa': 'Budi Santoso',
            'nisn': '0091234567',
            'jalurPilihan': 'Zonasi',
            'rataRataRapor': 88.0,
            'jarakMeter': 420.0,
            'statusSeleksi': 1,
            'createdAt': DateTime(2026, 6, 1, 9, 0),
          },
          documentId: 'draft_legacy_6b',
        );

        expect(legacy.catatanOperator, isNull);
        expect(legacy.validatedBy, isNull);
        expect(legacy.hasCatatanOperator, isFalse);
        expect(legacy.toMap().containsKey('catatanOperator'), isFalse);
        expect(legacy.toMap().containsKey('validatedBy'), isFalse);

        final RegistrationDraftModel validated = legacy.copyWith(
          statusSeleksi: 4,
          catatanOperator: 'Berkas lengkap dan sesuai KK.',
          validatedBy: 'Operator Lampung',
        );
        expect(validated.hasCatatanOperator, isTrue);
        expect(validated.toMap()['catatanOperator'], 'Berkas lengkap dan sesuai KK.');
        expect(validated.toMap()['validatedBy'], 'Operator Lampung');

        final RegistrationDraftModel parsed =
            RegistrationDraftModel.fromMap(validated.toMap());
        expect(parsed, validated);

        final RegistrationDraftModel cleared = validated.copyWith(
          clearCatatanOperator: true,
          clearValidatedBy: true,
        );
        expect(cleared.catatanOperator, isNull);
        expect(cleared.validatedBy, isNull);
      },
    );

    test(
      'SchoolProvider saveSchool (auto-ID & update) dan deleteSchool sinkron real-time',
      () async {
        final FirestoreService firestore =
            FirestoreService(forceLocalFallback: true);
        final SchoolProvider provider = SchoolProvider(
          firestoreService: firestore,
          locationService: const _FakeLocationService(),
        );
        await provider.loadSchools();
        final int initialCount = provider.allSchools.length;

        const SchoolModel draftSchool = SchoolModel(
          idSchool: '',
          namaSekolah: 'SMAN 99 Uji Metro',
          jenjang: 'SMA',
          status: 'Negeri',
          akreditasi: 'A',
          kabupaten: 'Kota Metro',
          kecamatan: 'Metro Pusat',
          npsn: '10899999',
          latitude: -5.1131,
          longitude: 105.3067,
          kontakWa: '',
          kuota: <String, int>{
            'Zonasi': 100,
            'Prestasi': 40,
            'Afirmasi': 30,
            'Mutasi': 10,
          },
          passingGrade: 85.0,
          fasilitas: <String>['Lab Komputer'],
          galeriFasilitas: <FacilityDocModel>[
            FacilityDocModel(
              nama: 'Lab Komputer',
              fotoUrl: 'https://res.cloudinary.com/x4dvinpt/image/upload/lab.jpg',
              keterangan: '40 PC baru',
            ),
          ],
          fotoUtama: 'https://res.cloudinary.com/x4dvinpt/image/upload/gedung.jpg',
          isPhotoVerified: true,
          urlPortalPpdb: 'https://lampung.spmb.id',
          alamatPosko: 'Jl. Ki Hajar Dewantara No. 99',
        );

        final SchoolModel? saved = await provider.saveSchool(draftSchool);
        expect(saved, isNotNull);
        expect(saved!.idSchool, startsWith('sch_sman_99_uji_metro_'));
        expect(provider.allSchools.length, initialCount + 1);
        expect(provider.getSchoolById(saved.idSchool)?.namaSekolah, 'SMAN 99 Uji Metro');

        final SchoolModel? updated = await provider.saveSchool(
          saved.copyWith(namaSekolah: 'SMAN 99 Metro Terpadu'),
        );
        expect(updated?.idSchool, saved.idSchool);
        expect(
          provider.getSchoolById(saved.idSchool)?.namaSekolah,
          'SMAN 99 Metro Terpadu',
        );
        expect(provider.allSchools.length, initialCount + 1);

        final bool deleted = await provider.deleteSchool(saved.idSchool);
        expect(deleted, isTrue);
        expect(provider.getSchoolById(saved.idSchool), isNull);
        expect(provider.allSchools.length, initialCount);

        // Hapus salah satu sekolah seed -> tidak muncul kembali saat re-fetch lokal
        final String seedId = provider.allSchools.first.idSchool;
        expect(await provider.deleteSchool(seedId), isTrue);
        await provider.loadAllSchoolsForAdmin();
        expect(provider.getSchoolById(seedId), isNull);
      },
    );

    test(
      'SandboxProvider.validateDraftByAdmin hanya diizinkan untuk akun Admin',
      () async {
        final FirestoreService firestore =
            FirestoreService(forceLocalFallback: true);
        await firestore.createRegistrationDraft(
          RegistrationDraftModel(
            idRegistrasi: 'draft_val_1',
            idSchool: 'sman2_bdl',
            namaSekolah: 'SMAN 2 Bandar Lampung',
            namaSiswa: 'Rani Wijaya',
            nisn: '0098765432',
            jalurPilihan: 'Prestasi',
            rataRataRapor: 92.4,
            jarakMeter: 650,
            statusSeleksi: 2,
            createdAt: DateTime(2026, 6, 2, 10, 0),
            userId: 'uid_siswa_1',
          ),
        );

        final AppUserModel siswa = AppUserModel(
          uid: 'uid_siswa_1',
          nama: 'Rani',
          email: 'rani@example.com',
          role: AppUserModel.roleSiswa,
          createdAt: DateTime(2026, 1, 1),
        );
        final AppUserModel admin = AppUserModel(
          uid: 'uid_admin_1',
          nama: 'Pak Hendra (Operator)',
          email: 'hendra@lampung.go.id',
          role: AppUserModel.roleAdmin,
          createdAt: DateTime(2026, 1, 1),
        );

        final SandboxProvider provider = SandboxProvider(
          firestoreService: firestore,
          initialUser: siswa,
        );
        addTearDown(provider.dispose);
        await provider.loadDrafts();

        // Siswa tidak boleh memvalidasi
        final RegistrationDraftModel? denied =
            await provider.validateDraftByAdmin(
          idRegistrasi: 'draft_val_1',
          statusSeleksi: 4,
          catatanOperator: 'Coba ubah sendiri',
        );
        expect(denied, isNull);
        expect(provider.errorMessage, contains('Admin / Operator'));

        // Admin berhasil memvalidasi
        provider.syncWithAuthUser(admin, scheduleAsync: false);
        await Future<void>.delayed(Duration.zero);

        final RegistrationDraftModel? validated =
            await provider.validateDraftByAdmin(
          idRegistrasi: 'draft_val_1',
          statusSeleksi: 4,
          catatanOperator: 'Piagam prestasi & rapor sudah sesuai.',
        );
        expect(validated, isNotNull);
        expect(validated!.statusSeleksi, 4);
        expect(
          validated.catatanOperator,
          'Piagam prestasi & rapor sudah sesuai.',
        );
        expect(validated.validatedBy, 'Pak Hendra (Operator)');
      },
    );
  });

  group('Batch 6B — Widget Test Form Sekolah, Map Picker, Dashboard, & Sandbox', () {
    testWidgets(
      'AdminSchoolFormScreen menolak simpan jika fotoUtama kosong dan menyimpan dengan isPhotoVerified=true untuk URL Cloudinary',
      (WidgetTester tester) async {
        final FirestoreService firestore =
            FirestoreService(forceLocalFallback: true);
        final _FakeConnectivityService connectivity =
            _FakeConnectivityService(online: true);
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivity,
        );
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestore,
          locationService: const _FakeLocationService(),
        );
        await schoolProvider.loadSchools();
        final int countBefore = schoolProvider.cachedAllSchools.length;

        addTearDown(() async {
          connectivityProvider.dispose();
          await connectivity.dispose();
        });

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
              home: const AdminSchoolFormScreen(
                enableNetworkTiles: false,
                locationService: _FakeLocationService(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Isi field wajib identitas & alamat, biarkan fotoUtama kosong
        await tester.enterText(
          find.byKey(const Key('admin_school_nama_field')),
          'SMAN 5 Pringsewu',
        );
        final Finder formScrollable = find
            .descendant(
              of: find.byKey(const Key('admin_school_form_list_view')),
              matching: find.byType(Scrollable),
            )
            .first;

        final Finder alamatField =
            find.byKey(const Key('admin_school_alamat_field'));
        await tester.scrollUntilVisible(
          alamatField,
          200,
          scrollable: formScrollable,
        );
        await tester.enterText(alamatField, 'Jl. Ahmad Yani No. 12, Pringsewu');

        // Scroll ke tombol Simpan Data Sekolah & tekan tanpa fotoUtama
        final Finder saveButton =
            find.byKey(const Key('admin_school_save_button'));
        await tester.scrollUntilVisible(
          saveButton,
          300,
          scrollable: formScrollable,
        );
        await tester.ensureVisible(saveButton);
        await tester.pumpAndSettle();
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        // Harus ditolak & pesan validasi foto wajib tampil
        expect(
          find.text(AdminSchoolFormScreen.requiredPhotoErrorMessage),
          findsWidgets,
        );
        expect(schoolProvider.cachedAllSchools.length, countBefore);
        expect(
          find.byKey(const Key('admin_school_form_screen')),
          findsOneWidget,
        );

        // Masukkan URL foto utama Cloudinary melalui opsi Input URL fallback
        final Finder toggleManualUrl = find.descendant(
          of: find.byKey(const Key('admin_school_main_photo_picker')),
          matching: find.byKey(const Key('cloudinary_toggle_manual_url_button')),
        );
        await tester.scrollUntilVisible(
          toggleManualUrl,
          -200,
          scrollable: formScrollable,
        );
        await tester.tap(toggleManualUrl);
        await tester.pumpAndSettle();

        final Finder urlField = find.descendant(
          of: find.byKey(const Key('admin_school_main_photo_picker')),
          matching: find.byKey(const Key('cloudinary_manual_url_field')),
        );
        await tester.enterText(
          urlField,
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/sman5.jpg',
        );
        final Finder applyUrlBtn = find.descendant(
          of: find.byKey(const Key('admin_school_main_photo_picker')),
          matching: find.byKey(const Key('cloudinary_apply_manual_url_button')),
        );
        await tester.tap(applyUrlBtn);
        await tester.pumpAndSettle();

        // Lencana Terverifikasi Cloudinary tampil
        expect(find.text('Terverifikasi Cloudinary'), findsOneWidget);

        // Tambah 1 foto fasilitas lewat modal & pastikan sinkron ke list fasilitas
        final Finder addFacBtn =
            find.byKey(const Key('admin_add_facility_photo_button'));
        await tester.scrollUntilVisible(
          addFacBtn,
          200,
          scrollable: formScrollable,
        );
        await tester.tap(addFacBtn);
        await tester.pumpAndSettle();

        final Finder facToggleUrl = find.descendant(
          of: find.byKey(const Key('admin_facility_photo_picker')),
          matching: find.byKey(const Key('cloudinary_toggle_manual_url_button')),
        );
        await tester.tap(facToggleUrl);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byKey(const Key('admin_facility_photo_picker')),
            matching: find.byKey(const Key('cloudinary_manual_url_field')),
          ),
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/perpus.jpg',
        );
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('admin_facility_photo_picker')),
            matching: find.byKey(const Key('cloudinary_apply_manual_url_button')),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('admin_facility_nama_field')),
          'Perpustakaan Digital',
        );
        await tester.enterText(
          find.byKey(const Key('admin_facility_keterangan_field')),
          'Ruang baca modern ber-AC',
        );
        await tester.ensureVisible(
          find.byKey(const Key('admin_facility_confirm_button')),
        );
        await tester.tap(find.byKey(const Key('admin_facility_confirm_button')));
        await tester.pumpAndSettle();

        expect(find.text('Perpustakaan Digital'), findsWidgets);

        // Bersihkan SnackBar notifikasi tambah fasilitas agar tidak menutupi tombol simpan
        ScaffoldMessenger.of(
          tester.element(find.byKey(const Key('admin_school_form_screen'))),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Simpan data sekolah sekarang berhasil
        await tester.scrollUntilVisible(
          saveButton,
          250,
          scrollable: formScrollable,
        );
        await tester.ensureVisible(saveButton);
        await tester.pumpAndSettle();
        await tester.tap(saveButton);
        await tester.pumpAndSettle();

        expect(schoolProvider.cachedAllSchools.length, countBefore + 1);
        final SchoolModel created = schoolProvider.cachedAllSchools.firstWhere(
          (SchoolModel s) => s.namaSekolah == 'SMAN 5 Pringsewu',
        );
        expect(created.isPhotoVerified, isTrue);
        expect(created.galeriFasilitas.length, 1);
        expect(created.fasilitas, contains('Perpustakaan Digital'));
      },
    );

    testWidgets(
      'MapLocationPickerScreen render aman dengan enableNetworkTiles: false, GPS update, & tombol konfirmasi mengembalikan LatLng',
      (WidgetTester tester) async {
        LatLng? returnedLatLng;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Builder(
              builder: (BuildContext context) {
                return Scaffold(
                  body: Center(
                    child: FilledButton(
                      key: const Key('open_picker_trigger'),
                      onPressed: () async {
                        returnedLatLng = await Navigator.of(context).push<LatLng>(
                          MaterialPageRoute<LatLng>(
                            builder: (_) => const MapLocationPickerScreen(
                              initialLat: -5.429200,
                              initialLng: 105.261000,
                              enableNetworkTiles: false,
                              locationService: _FakeLocationService(
                                result: LocationResult(
                                  status: LocationStatus.success,
                                  koordinat: KoordinatLokasi(
                                    latitude: -5.113500,
                                    longitude: 105.306900,
                                  ),
                                  pesan: 'OK',
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      child: const Text('Buka Picker'),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('open_picker_trigger')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('map_location_picker_screen')),
          findsOneWidget,
        );
        expect(find.byType(FlutterMap), findsOneWidget);
        expect(find.byType(TileLayer), findsNothing);
        expect(find.byKey(const Key('map_picker_center_pin')), findsOneWidget);
        expect(find.text('-5.429200'), findsOneWidget);
        expect(find.text('105.261000'), findsOneWidget);
        expect(find.text('Gunakan Lokasi GPS Saya'), findsOneWidget);
        expect(find.text('Pilih Koordinat Ini'), findsOneWidget);

        // Tekan tombol GPS -> koordinat berpindah ke hasil LocationService
        await tester.tap(find.byKey(const Key('map_picker_gps_button')));
        await tester.pumpAndSettle();
        expect(find.text('-5.113500'), findsOneWidget);
        expect(find.text('105.306900'), findsOneWidget);

        // Bersihkan SnackBar sukses GPS agar tidak menutupi tombol konfirmasi
        ScaffoldMessenger.of(
          tester.element(find.byKey(const Key('map_location_picker_screen'))),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Konfirmasi koordinat -> kembali membawa LatLng terpilih
        await tester.tap(find.byKey(const Key('map_picker_confirm_button')));
        await tester.pumpAndSettle();

        expect(returnedLatLng, isNotNull);
        expect(returnedLatLng!.latitude, closeTo(-5.1135, 0.0001));
        expect(returnedLatLng!.longitude, closeTo(105.3069, 0.0001));
      },
    );

    testWidgets(
      'AdminDashboardScreen tampil lengkap 2 tab untuk Admin & berhasil memvalidasi draf PPDB',
      (WidgetTester tester) async {
        final FirestoreService firestore =
            FirestoreService(forceLocalFallback: true);
        await firestore.createRegistrationDraft(
          RegistrationDraftModel(
            idRegistrasi: 'draft_admin_ui_1',
            idSchool: 'sman2_bdl',
            namaSekolah: 'SMAN 2 Bandar Lampung',
            namaSiswa: 'Fajar Pratama',
            nisn: '0087778889',
            jalurPilihan: 'Zonasi',
            rataRataRapor: 89.5,
            jarakMeter: 510,
            statusSeleksi: 1,
            createdAt: DateTime(2026, 6, 3, 14, 0),
            userId: 'uid_siswa_fajar',
          ),
        );

        final _FakeConnectivityService connectivity =
            _FakeConnectivityService(online: true);
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivity,
        );
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'uid_op_1',
            nama: 'Ibu Sari Operator',
            email: 'sari@lampung.go.id',
            role: AppUserModel.roleAdmin,
            createdAt: DateTime(2026, 1, 1),
          ),
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestore,
          locationService: const _FakeLocationService(),
        );
        final SandboxProvider sandboxProvider = SandboxProvider(
          firestoreService: firestore,
          initialUser: authProvider.currentUser,
        );

        addTearDown(() async {
          sandboxProvider.dispose();
          authProvider.dispose();
          authService.dispose();
          connectivityProvider.dispose();
          await connectivity.dispose();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ConnectivityProvider>.value(
                value: connectivityProvider,
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SchoolProvider>.value(
                value: schoolProvider,
              ),
              ChangeNotifierProvider<SandboxProvider>.value(
                value: sandboxProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const AdminDashboardScreen(enableNetworkTiles: false),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tab 1 — Kelola Sekolah
        expect(find.byKey(const Key('admin_dashboard_screen')), findsOneWidget);
        expect(find.text('Kelola Sekolah'), findsOneWidget);
        expect(find.text('Validasi Draf PPDB'), findsOneWidget);
        expect(
          find.byKey(const Key('admin_stat_total_schools')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('admin_stat_kabupaten')), findsOneWidget);
        expect(
          find.byKey(const Key('admin_stat_verified_photos')),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('admin_stat_total_schools')),
            matching: find.text('24'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byKey(const Key('admin_stat_verified_photos')),
            matching: find.text('24'),
          ),
          findsOneWidget,
        );
        expect(find.text('15/15'), findsOneWidget);
        expect(find.byKey(const Key('admin_add_school_fab')), findsOneWidget);

        // Pindah ke Tab 2 — Validasi Draf PPDB
        await tester.tap(find.text('Validasi Draf PPDB'));
        await tester.pumpAndSettle();

        expect(find.text('Fajar Pratama'), findsOneWidget);
        expect(find.text('NISN: 0087778889'), findsOneWidget);
        expect(find.text('Validasi / Ubah Status'), findsOneWidget);

        // Buka modal validasi & ubah ke Tahap 4 + isi catatan operator
        await tester.tap(
          find.byKey(const Key('admin_validate_draft_btn_draft_admin_ui_1')),
        );
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('admin_validate_stage_option_4')),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('admin_validate_note_field')),
          'Berkas KK dan domisili telah diverifikasi operator.',
        );
        await tester.ensureVisible(
          find.byKey(const Key('admin_validate_save_button')),
        );
        await tester.tap(find.byKey(const Key('admin_validate_save_button')));
        await tester.pumpAndSettle();

        expect(
          find.text('Berkas KK dan domisili telah diverifikasi operator.'),
          findsOneWidget,
        );
        expect(
          sandboxProvider.getDraftById('draft_admin_ui_1')?.statusSeleksi,
          4,
        );
        expect(
          sandboxProvider.getDraftById('draft_admin_ui_1')?.validatedBy,
          'Ibu Sari Operator',
        );
      },
    );

    testWidgets(
      'AdminDashboardScreen menolak akses untuk akun non-Admin (Siswa / Tamu)',
      (WidgetTester tester) async {
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'uid_siswa_non_admin',
            nama: 'Dina Siswa',
            email: 'dina@example.com',
            role: AppUserModel.roleSiswa,
            createdAt: DateTime(2026, 1, 1),
          ),
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);

        addTearDown(() {
          authProvider.dispose();
          authService.dispose();
        });

        await tester.pumpWidget(
          ChangeNotifierProvider<AuthProvider>.value(
            value: authProvider,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const AdminDashboardScreen(enableNetworkTiles: false),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('admin_access_denied_view')),
          findsOneWidget,
        );
        expect(find.text('Akses Ditolak'), findsOneWidget);
        expect(find.byKey(const Key('admin_dashboard_screen')), findsNothing);
      },
    );

    testWidgets(
      'TrackingSandboxScreen menampilkan kotak info catatanOperator berikon terverifikasi bila tidak kosong',
      (WidgetTester tester) async {
        final FirestoreService firestore =
            FirestoreService(forceLocalFallback: true);
        await firestore.createRegistrationDraft(
          RegistrationDraftModel(
            idRegistrasi: 'draft_with_note',
            idSchool: 'sman2_bdl',
            namaSekolah: 'SMAN 2 Bandar Lampung',
            namaSiswa: 'Alya Putri',
            nisn: '0095554443',
            jalurPilihan: 'Zonasi',
            rataRataRapor: 90.0,
            jarakMeter: 350,
            statusSeleksi: PpdbConstants.statusTerkirimSimulasi,
            createdAt: DateTime(2026, 6, 4, 11, 0),
            userId: 'uid_alya',
            catatanOperator: 'Dokumen KK asli cocok, siap daftar portal resmi.',
            validatedBy: 'Operator SMAN 2',
          ),
        );
        await firestore.createRegistrationDraft(
          RegistrationDraftModel(
            idRegistrasi: 'draft_without_note',
            idSchool: 'sman1_metro',
            namaSekolah: 'SMAN 1 Metro',
            namaSiswa: 'Alya Cadangan',
            nisn: '0095554443',
            jalurPilihan: 'Prestasi',
            rataRataRapor: 90.0,
            jarakMeter: 1800,
            statusSeleksi: PpdbConstants.statusDrafTersimpan,
            createdAt: DateTime(2026, 6, 3, 9, 0),
            userId: 'uid_alya',
          ),
        );

        final AppUserModel alyaUser = AppUserModel(
          uid: 'uid_alya',
          nama: 'Alya Putri',
          email: 'alya@example.com',
          role: AppUserModel.roleSiswa,
          createdAt: DateTime(2026, 1, 1),
        );
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: alyaUser,
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestore,
          locationService: const _FakeLocationService(),
        );
        await schoolProvider.loadSchools();
        final SandboxProvider sandboxProvider = SandboxProvider(
          firestoreService: firestore,
          initialUser: alyaUser,
        );
        await sandboxProvider.loadDrafts();

        addTearDown(() {
          sandboxProvider.dispose();
          authProvider.dispose();
          authService.dispose();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SchoolProvider>.value(
                value: schoolProvider,
              ),
              ChangeNotifierProvider<SandboxProvider>.value(
                value: sandboxProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const TrackingSandboxScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final Finder noteBox =
            find.byKey(const Key('sandbox_operator_note_draft_with_note'));
        final Finder sandboxScrollable = find
            .descendant(
              of: find.byKey(const Key('sandbox_draft_list_view')),
              matching: find.byType(Scrollable),
            )
            .first;

        await tester.scrollUntilVisible(
          noteBox,
          150,
          scrollable: sandboxScrollable,
        );
        await tester.pumpAndSettle();

        expect(noteBox, findsOneWidget);
        expect(
          find.descendant(
            of: noteBox,
            matching: find.byIcon(Icons.verified_rounded),
          ),
          findsOneWidget,
        );
        expect(
          find.text('Catatan Operator Sekolah • Operator SMAN 2'),
          findsOneWidget,
        );
        expect(
          find.text('Dokumen KK asli cocok, siap daftar portal resmi.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('sandbox_operator_note_draft_without_note')),
          findsNothing,
        );
      },
    );
  });
}
