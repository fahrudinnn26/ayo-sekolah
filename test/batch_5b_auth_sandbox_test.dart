import 'dart:async';

import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/registration_draft_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/data/services/sample_schools_data.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/main.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _TestLocationService extends LocationService {
  const _TestLocationService();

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

class _TestConnectivityService extends ConnectivityService {
  _TestConnectivityService({required this.onlineValue});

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
          ? const <ConnectivityResult>[ConnectivityResult.wifi]
          : const <ConnectivityResult>[ConnectivityResult.none],
    );
  }

  Future<void> dispose() => _controller.close();
}

void main() {
  group('AppUserModel & RegistrationDraftModel', () {
    test('AppUserModel helper getters, fromMap/toMap, copyWith, dan deduplikasi bookmark', () {
      final DateTime created = DateTime(2026, 5, 1, 9, 30);
      final AppUserModel user = AppUserModel.fromMap(
        <String, dynamic>{
          'nama': 'Siti Rahmawati',
          'email': 'siti@example.com',
          'role': 'orang_tua',
          'bookmarks': <String>['sch_1', 'sch_2', 'sch_1', ' '],
          'createdAt': Timestamp.fromDate(created),
        },
        documentId: 'uid_siti',
      );

      expect(user.uid, 'uid_siti');
      expect(user.isGuest, isFalse);
      expect(user.isAdmin, isFalse);
      expect(user.roleLabel, 'Orang Tua / Wali');
      expect(user.initials, 'SR');
      expect(user.bookmarks, <String>['sch_1', 'sch_2']);
      expect(user.createdAt, created);

      final Map<String, dynamic> map = user.toMap();
      expect(map['uid'], 'uid_siti');
      expect(map['role'], 'orang_tua');
      expect(map['bookmarks'], <String>['sch_1', 'sch_2']);
      expect(map['createdAt'], isA<Timestamp>());

      final AppUserModel admin = user.copyWith(role: AppUserModel.roleAdmin);
      expect(admin.isAdmin, isTrue);
      expect(admin.roleLabel, 'Admin / Operator');

      final AppUserModel guest = AppUserModel.guest(uid: 'guest_1');
      expect(guest.isGuest, isTrue);
      expect(guest.nama, 'Tamu');
      expect(guest.roleLabel, 'Tamu');
    });

    test('RegistrationDraftModel backward-compatible untuk dokumen lama tanpa userId', () {
      final RegistrationDraftModel legacy = RegistrationDraftModel.fromMap(
        <String, dynamic>{
          'idSchool': 'sman2_bdl',
          'namaSekolah': 'SMAN 2 Bandar Lampung',
          'namaSiswa': 'Siswa Lama',
          'nisn': '0090000001',
          'jalurPilihan': 'Zonasi',
          'rataRataRapor': 87.5,
          'jarakMeter': 500,
          'statusSeleksi': 1,
          'createdAt': DateTime(2026, 3, 1),
        },
        documentId: 'legacy_doc_1',
      );

      expect(legacy.idRegistrasi, 'legacy_doc_1');
      expect(legacy.userId, isNull);
      expect(legacy.toMap().containsKey('userId'), isFalse);

      final RegistrationDraftModel owned = legacy.copyWith(userId: 'uid_abc');
      expect(owned.userId, 'uid_abc');
      expect(owned.toMap()['userId'], 'uid_abc');
      expect(
        RegistrationDraftModel.fromMap(owned.toMap()).userId,
        'uid_abc',
      );
    });
  });

  group('AuthService (multi-role & error Bahasa Indonesia)', () {
    test('Validasi kode akses operator OPERATOR2026 saat registrasi admin', () async {
      final AuthService service = AuthService(forceLocalFallback: true);
      addTearDown(service.dispose);

      expect(AuthService.operatorAccessCode, 'OPERATOR2026');

      await expectLater(
        () => service.registerWithEmail(
          nama: 'Operator Gagal',
          email: 'op1@example.com',
          password: 'password123',
          role: AppUserModel.roleAdmin,
          accessCode: 'SALAH123',
        ),
        throwsA(
          isA<AuthServiceException>().having(
            (AuthServiceException e) => e.message,
            'message',
            contains('Kode akses operator tidak valid'),
          ),
        ),
      );

      final AppUserModel admin = await service.registerWithEmail(
        nama: 'Operator Lampung',
        email: 'op@example.com',
        password: 'password123',
        role: AppUserModel.roleAdmin,
        accessCode: 'OPERATOR2026',
      );
      expect(admin.isAdmin, isTrue);
      expect(admin.roleLabel, 'Admin / Operator');

      final AppUserModel? fetched = await service.fetchUserProfile(admin.uid);
      expect(fetched, isNotNull);
      expect(fetched!.email, 'op@example.com');
    });

    test('mapFirebaseAuthError mengembalikan pesan Bahasa Indonesia yang jelas', () {
      expect(
        AuthService.mapFirebaseAuthError(
          FirebaseAuthException(code: 'invalid-email'),
        ),
        contains('tidak valid'),
      );
      expect(
        AuthService.mapFirebaseAuthError(
          FirebaseAuthException(code: 'weak-password'),
        ),
        contains('terlalu lemah'),
      );
      expect(
        AuthService.mapFirebaseAuthError(
          FirebaseAuthException(code: 'email-already-in-use'),
        ),
        contains('sudah terdaftar'),
      );
      expect(
        AuthService.mapFirebaseAuthError(
          FirebaseAuthException(code: 'user-not-found'),
        ),
        contains('tidak ditemukan'),
      );
      expect(
        AuthService.mapFirebaseAuthError(
          FirebaseAuthException(code: 'network-request-failed'),
        ),
        contains('Jaringan bermasalah'),
      );
    });
  });

  group('Isolasi Draf PPDB Sandbox per userId & ganti akun', () {
    test('Siswa/Orang Tua hanya melihat draf sendiri, Admin melihat semua, Tamu diblokir', () async {
      final FirestoreService firestore =
          FirestoreService(forceLocalFallback: true);
      final SchoolModel school = SampleSchoolsData.schools.first;

      // Seed 1 draf lama tanpa userId + 1 draf siswa A + 1 draf orang tua B
      await firestore.createRegistrationDraft(
        RegistrationDraftModel(
          idRegistrasi: 'draft_legacy',
          idSchool: school.idSchool,
          namaSekolah: school.namaSekolah,
          namaSiswa: 'Pendaftar Lama',
          nisn: '0011111111',
          jalurPilihan: 'Zonasi',
          rataRataRapor: 85,
          jarakMeter: 600,
          statusSeleksi: 1,
          createdAt: DateTime(2026, 4, 1, 8, 0),
        ),
      );
      await firestore.createRegistrationDraft(
        RegistrationDraftModel(
          idRegistrasi: 'draft_a_1',
          idSchool: school.idSchool,
          namaSekolah: school.namaSekolah,
          namaSiswa: 'Andi Siswa',
          nisn: '0022222222',
          jalurPilihan: 'Prestasi',
          rataRataRapor: 91,
          jarakMeter: 1100,
          statusSeleksi: 2,
          createdAt: DateTime(2026, 4, 2, 10, 0),
          userId: 'uid_siswa_a',
        ),
      );
      await firestore.createRegistrationDraft(
        RegistrationDraftModel(
          idRegistrasi: 'draft_b_1',
          idSchool: school.idSchool,
          namaSekolah: school.namaSekolah,
          namaSiswa: 'Citra Anak Wali',
          nisn: '0033333333',
          jalurPilihan: 'Afirmasi',
          rataRataRapor: 86,
          jarakMeter: 450,
          statusSeleksi: 1,
          createdAt: DateTime(2026, 4, 3, 12, 0),
          userId: 'uid_ortu_b',
        ),
      );

      final AppUserModel siswaA = AppUserModel(
        uid: 'uid_siswa_a',
        nama: 'Andi',
        email: 'andi@example.com',
        role: AppUserModel.roleSiswa,
        createdAt: DateTime(2026, 1, 1),
      );
      final AppUserModel ortuB = AppUserModel(
        uid: 'uid_ortu_b',
        nama: 'Ibu Citra',
        email: 'citra@example.com',
        role: AppUserModel.roleOrangTua,
        createdAt: DateTime(2026, 1, 1),
      );
      final AppUserModel admin = AppUserModel(
        uid: 'uid_admin',
        nama: 'Operator',
        email: 'admin@example.com',
        role: AppUserModel.roleAdmin,
        createdAt: DateTime(2026, 1, 1),
      );
      final AppUserModel guest = AppUserModel.guest(uid: 'uid_guest');

      final SandboxProvider provider =
          SandboxProvider(firestoreService: firestore);
      addTearDown(provider.dispose);

      // 1. Login sebagai siswa A
      provider.syncWithAuthUser(siswaA, scheduleAsync: false);
      await Future<void>.delayed(Duration.zero);
      expect(provider.drafts.map((RegistrationDraftModel d) => d.idRegistrasi), <String>['draft_a_1']);

      // Tambah draf baru -> otomatis menyimpan userId = uid_siswa_a
      final RegistrationDraftModel? createdA = await provider.createDraft(
        school: school,
        namaSiswa: 'Andi Draft Kedua',
        nisn: '0022222229',
        jalurPilihan: 'Zonasi',
        rataRataRapor: 89,
        jarakMeter: 700,
      );
      expect(createdA, isNotNull);
      expect(createdA!.userId, 'uid_siswa_a');
      expect(provider.totalDrafts, 2);

      // 2. Ganti akun ke Orang Tua B -> hanya melihat draf milik B
      provider.syncWithAuthUser(ortuB, scheduleAsync: false);
      await Future<void>.delayed(Duration.zero);
      expect(provider.drafts.map((RegistrationDraftModel d) => d.idRegistrasi), <String>['draft_b_1']);

      // 3. Ganti akun ke Admin -> melihat SEMUA 4 draf terurut terbaru dulu
      provider.syncWithAuthUser(admin, scheduleAsync: false);
      await Future<void>.delayed(Duration.zero);
      expect(provider.totalDrafts, 4);
      expect(provider.drafts.last.idRegistrasi, 'draft_legacy');

      // 4. Ganti ke Tamu -> 0 draf & createDraft diblokir
      provider.syncWithAuthUser(guest, scheduleAsync: false);
      await Future<void>.delayed(Duration.zero);
      expect(provider.totalDrafts, 0);
      final RegistrationDraftModel? blocked = await provider.createDraft(
        school: school,
        namaSiswa: 'Tamu Coba',
        nisn: '0099999999',
        jalurPilihan: 'Zonasi',
        rataRataRapor: 80,
        jarakMeter: 500,
      );
      expect(blocked, isNull);
      expect(provider.errorMessage, isNotNull);
    });
  });

  group('AuthGate, AuthScreen, Profil, Bookmark, & Proteksi Tamu/Offline', () {
    testWidgets(
      'AuthGate menampilkan AuthScreen, kolom kode akses muncul untuk Admin, dan aksi diblokir saat offline',
      (WidgetTester tester) async {
        final _TestConnectivityService connectivity =
            _TestConnectivityService(onlineValue: false);
        final AuthService authService = AuthService(forceLocalFallback: true);
        addTearDown(() async {
          authService.dispose();
          await connectivity.dispose();
        });

        await tester.pumpWidget(
          AyoSekolahApp(
            skipSplash: true,
            firestoreService: FirestoreService(forceLocalFallback: true),
            locationService: const _TestLocationService(),
            connectivityService: connectivity,
            authService: authService,
          ),
        );
        await tester.pumpAndSettle();

        // AuthScreen & OfflineBanner tampil saat belum login & offline
        expect(find.byKey(const Key('auth_screen')), findsOneWidget);
        expect(
          find.text('Cari Sekolah & Cek Peluang PPDB Lampung'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('offline_banner')), findsOneWidget);

        // Tekan tombol Tamu saat offline -> tampilkan showOfflineWarning
        await tester.ensureVisible(find.byKey(const Key('auth_guest_button')));
        await tester.tap(find.byKey(const Key('auth_guest_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('offline_warning_snackbar')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('auth_screen')), findsOneWidget);

        // Pindah ke mode Daftar Akun & pilih peran Admin / Operator
        final Finder registerTab = find.byKey(
          const Key('auth_mode_register_tab'),
        );
        await tester.ensureVisible(registerTab);
        await tester.pumpAndSettle();
        await tester.tap(registerTab);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('auth_access_code_field')),
          findsNothing,
        );

        await tester.ensureVisible(
          find.byKey(const Key('auth_role_chip_admin')),
        );
        await tester.tap(find.byKey(const Key('auth_role_chip_admin')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('auth_access_code_field')),
          findsOneWidget,
        );
        expect(find.text('Kode akses operator: OPERATOR2026'), findsOneWidget);

        // Pulihkan koneksi & daftar sebagai Admin dengan kode OPERATOR2026
        connectivity.setOnline(true);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('offline_banner')), findsNothing);

        await tester.enterText(
          find.byKey(const Key('auth_nama_field')),
          'Operator Provinsi',
        );
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'operator@lampung.go.id',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'rahasia123',
        );
        await tester.enterText(
          find.byKey(const Key('auth_access_code_field')),
          'OPERATOR2026',
        );
        await tester.ensureVisible(find.byKey(const Key('auth_submit_button')));
        await tester.tap(find.byKey(const Key('auth_submit_button')));
        await tester.pumpAndSettle();

        // Masuk ke MainNavigationScreen (4 tab)
        expect(find.byType(NavigationBar), findsOneWidget);

        // Cek tab PPDB Sandbox menampilkan badge "Mode Pantau Admin"
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Simulasi'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('sandbox_admin_mode_badge')),
          findsOneWidget,
        );
        expect(find.text('Mode Pantau Admin'), findsOneWidget);

        // Cek tab Profil menampilkan Panel Admin & membuka AdminDashboardScreen
        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        expect(find.text('Operator Provinsi'), findsOneWidget);
        expect(find.text('Admin / Operator'), findsOneWidget);
        expect(
          find.byKey(const Key('profile_admin_panel_card')),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('profile_admin_panel_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('admin_dashboard_screen')),
          findsOneWidget,
        );
        expect(find.text('Kelola Sekolah'), findsOneWidget);
        expect(find.text('Validasi Draf PPDB'), findsOneWidget);
      },
    );

    testWidgets(
      'Mode Tamu: bookmark memunculkan dialog login, PPDB Sandbox menampilkan halaman info & tombol Masuk/Daftar',
      (WidgetTester tester) async {
        final _TestConnectivityService connectivity =
            _TestConnectivityService(onlineValue: true);
        final AuthService authService = AuthService(forceLocalFallback: true);
        addTearDown(() async {
          authService.dispose();
          await connectivity.dispose();
        });

        await tester.pumpWidget(
          AyoSekolahApp(
            skipSplash: true,
            firestoreService: FirestoreService(forceLocalFallback: true),
            locationService: const _TestLocationService(),
            connectivityService: connectivity,
            authService: authService,
          ),
        );
        await tester.pumpAndSettle();

        // Masuk sebagai Tamu
        await tester.ensureVisible(find.byKey(const Key('auth_guest_button')));
        await tester.tap(find.byKey(const Key('auth_guest_button')));
        await tester.pumpAndSettle();

        // Ketuk ikon bookmark di SchoolCard pertama -> dialog ramah muncul
        final Finder firstBookmarkIcon =
            find.byIcon(Icons.bookmark_border_rounded).first;
        await tester.ensureVisible(firstBookmarkIcon);
        await tester.tap(firstBookmarkIcon);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('guest_auth_prompt_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.text('Nanti Saja'));
        await tester.pumpAndSettle();

        // Buka tab Profil -> cek lencana Tamu & CTA Masuk / Daftar Akun
        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        expect(find.text('Akses Tanpa Akun'), findsOneWidget);
        expect(find.byKey(const Key('profile_guest_cta_card')), findsOneWidget);

        // Buka tab PPDB Sandbox -> cek info ramah Tamu & FAB tidak tampil
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Simulasi'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('sandbox_guest_info_view')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('sandbox_new_simulation_fab')),
          findsNothing,
        );
        expect(find.text('Masuk / Daftar Sekarang'), findsOneWidget);

        // Tekan tombol "Masuk / Daftar Sekarang" -> kembali ke AuthScreen
        await tester.tap(find.byKey(const Key('sandbox_guest_login_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('auth_screen')), findsOneWidget);
      },
    );

    testWidgets(
      'Bookmark sekolah tersimpan di Tab Profil, proteksi offline Sandbox, & konfirmasi Keluar Akun',
      (WidgetTester tester) async {
        final _TestConnectivityService connectivity =
            _TestConnectivityService(onlineValue: true);
        final FirestoreService firestore =
            FirestoreService(forceLocalFallback: true);
        final SchoolModel firstSample = SampleSchoolsData.schools.first;

        await firestore.createRegistrationDraft(
          RegistrationDraftModel(
            idRegistrasi: 'draft_ortu_offline_test',
            idSchool: firstSample.idSchool,
            namaSekolah: firstSample.namaSekolah,
            namaSiswa: 'Nadia Putri',
            nisn: '0081234567',
            jalurPilihan: 'Zonasi',
            rataRataRapor: 88,
            jarakMeter: 400,
            statusSeleksi: 1,
            createdAt: DateTime(2026, 5, 2, 10, 0),
            userId: 'uid_ortu_1',
          ),
        );

        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'uid_ortu_1',
            nama: 'Dewi Anggraini',
            email: 'dewi@example.com',
            role: AppUserModel.roleOrangTua,
            createdAt: DateTime(2026, 1, 1),
          ),
        );
        addTearDown(() async {
          authService.dispose();
          await connectivity.dispose();
        });

        await tester.pumpWidget(
          AyoSekolahApp(
            skipSplash: true,
            firestoreService: firestore,
            locationService: const _TestLocationService(),
            connectivityService: connectivity,
            authService: authService,
          ),
        );
        await tester.pumpAndSettle();

        // Bookmark 1 sekolah dari Beranda
        final Finder bookmarkBtn =
            find.byKey(Key('school_card_bookmark_${firstSample.idSchool}'));
        await tester.scrollUntilVisible(
          bookmarkBtn,
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(bookmarkBtn);
        await tester.pumpAndSettle();

        // Verifikasi muncul di Tab Profil & ketuk membuka Detail Sekolah
        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        expect(find.text('Dewi Anggraini'), findsOneWidget);
        final Finder savedCard = find.byKey(
          Key('profile_bookmark_card_${firstSample.idSchool}'),
        );
        expect(savedCard, findsOneWidget);
        final Finder versionScrollable = find.descendant(
          of: find.byKey(const Key('profile_screen')),
          matching: find.byType(Scrollable),
        );
        await tester.scrollUntilVisible(
          find.text('Versi 2.3.0 (Rilis Final UAS • Provinsi Lampung)'),
          180,
          scrollable: versionScrollable.first,
        );
        expect(
          find.text('Versi 2.3.0 (Rilis Final UAS • Provinsi Lampung)'),
          findsOneWidget,
        );
        await tester.scrollUntilVisible(
          savedCard,
          -180,
          scrollable: versionScrollable.first,
        );
        await tester.pumpAndSettle();

        await tester.tap(savedCard);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('school_detail_screen')), findsOneWidget);
        expect(
          find.byKey(const Key('school_detail_bookmark_button')),
          findsOneWidget,
        );
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Simulasikan offline -> aksi Sandbox (FAB & Hapus) memicu showOfflineWarning
        await tester.tap(
          find.descendant(
            of: find.byType(NavigationBar),
            matching: find.text('Simulasi'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Nadia Putri'), findsOneWidget);

        connectivity.setOnline(false);
        await tester.pumpAndSettle();
        expect(find.text(kOfflineBannerMessage), findsOneWidget);

        void clearSnackBars() {
          ScaffoldMessenger.of(
            tester.element(find.byType(NavigationBar)),
          ).clearSnackBars();
        }

        await tester.tap(find.byKey(const Key('sandbox_new_simulation_fab')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('offline_warning_snackbar')),
          findsOneWidget,
        );

        // Tutup SnackBar (yang memiliki action "Cek Ulang") sebelum aksi berikutnya
        clearSnackBars();
        await tester.pumpAndSettle();

        // Stepper saat offline juga ditahan & memunculkan showOfflineWarning
        final Finder sandboxScrollable = find
            .descendant(
              of: find.byKey(const Key('sandbox_draft_list_view')),
              matching: find.byType(Scrollable),
            )
            .first;
        final Finder nextStepBtn = find.text('Lanjut: Kelengkapan Berkas');
        await tester.scrollUntilVisible(
          nextStepBtn,
          150,
          scrollable: sandboxScrollable,
        );
        await tester.ensureVisible(nextStepBtn);
        await tester.pumpAndSettle();
        await tester.tap(nextStepBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('offline_warning_snackbar')),
          findsOneWidget,
        );
        expect(find.text('Progres Simulasi (Tahap 1/4)'), findsOneWidget);

        // Edit & Hapus saat offline juga ditahan
        clearSnackBars();
        await tester.pumpAndSettle();
        final Finder editBtn = find.widgetWithText(OutlinedButton, 'Edit');
        await tester.scrollUntilVisible(
          editBtn,
          150,
          scrollable: sandboxScrollable,
        );
        await tester.ensureVisible(editBtn);
        await tester.pumpAndSettle();
        await tester.tap(editBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('offline_warning_snackbar')),
          findsOneWidget,
        );
        expect(find.text('Edit Draf Simulasi PPDB'), findsNothing);

        clearSnackBars();
        await tester.pumpAndSettle();
        final Finder deleteBtn = find.widgetWithText(OutlinedButton, 'Hapus');
        await tester.ensureVisible(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('offline_warning_snackbar')),
          findsOneWidget,
        );
        expect(find.text('Hapus Draf Simulasi?'), findsNothing);

        // Tutup SnackBar lalu keluar akun dari Tab Profil dengan dialog konfirmasi
        clearSnackBars();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        final Finder profileScrollable = find
            .descendant(
              of: find.byKey(const Key('profile_screen')),
              matching: find.byType(Scrollable),
            )
            .first;
        final Finder logoutBtn = find.byKey(const Key('profile_logout_button'));
        await tester.scrollUntilVisible(
          logoutBtn,
          200,
          scrollable: profileScrollable,
        );
        await tester.ensureVisible(logoutBtn);
        await tester.pumpAndSettle();
        await tester.tap(logoutBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('profile_logout_dialog')), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('profile_logout_confirm_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('auth_screen')), findsOneWidget);
      },
    );
  });
}
