import 'dart:io';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/smart_pathway_advisor.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/compare_advisor_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_screen.dart';
import 'package:ayo_sekolah/presentation/screens/settings_screen.dart';
import 'package:ayo_sekolah/presentation/screens/tracking_sandbox_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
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
      pesan: 'GPS nonaktif pada pengujian.',
    );
  }
}

SchoolModel _sampleSchool({
  int kuotaAfirmasi = 45,
  int kuotaMutasi = 15,
}) {
  return SchoolModel(
    idSchool: 'sman_test_9d',
    namaSekolah: 'SMAN 2 Bandar Lampung',
    jenjang: 'SMA',
    status: 'Negeri',
    akreditasi: 'A',
    latitude: -5.4292,
    longitude: 105.2610,
    kontakWa: '',
    kuota: <String, int>{
      PpdbConstants.jalurZonasi: 150,
      PpdbConstants.jalurPrestasi: 90,
      PpdbConstants.jalurAfirmasi: kuotaAfirmasi,
      PpdbConstants.jalurMutasi: kuotaMutasi,
    },
    passingGrade: 88.0,
    fasilitas: const <String>['Perpustakaan', 'Lab Komputer', 'Masjid'],
    urlPortalPpdb: 'https://lampung.spmb.id',
    alamatPosko: 'Jl. Amir Hamzah No. 1, Bandar Lampung',
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Batch 9D — Kalibrasi Skor Afirmasi & Mutasi (Dekat vs Jauh)', () {
    test(
      'Skor Afirmasi & Mutasi turun realistis saat jarak >3 km dan Mutasi selalu lebih ketat',
      () {
        final SchoolModel school = _sampleSchool();
        final SchoolModel bigSchool = _sampleSchool(
          kuotaAfirmasi: 95,
          kuotaMutasi: 32,
        );

        final RekomendasiJalurResult dekat = SmartPathwayAdvisor.evaluasi(
          sekolah: school,
          jarakMeter: 500,
          rataRataRapor: 82.0,
          memilikiDokumenAfirmasi: true,
          memilikiSuratMutasi: true,
        );
        final RekomendasiJalurResult sedang = SmartPathwayAdvisor.evaluasi(
          sekolah: school,
          jarakMeter: 1200,
          rataRataRapor: 82.0,
          memilikiDokumenAfirmasi: true,
          memilikiSuratMutasi: true,
        );
        final RekomendasiJalurResult menengah = SmartPathwayAdvisor.evaluasi(
          sekolah: school,
          jarakMeter: 2400,
          rataRataRapor: 82.0,
          memilikiDokumenAfirmasi: true,
          memilikiSuratMutasi: true,
        );
        final RekomendasiJalurResult jauh = SmartPathwayAdvisor.evaluasi(
          sekolah: school,
          jarakMeter: 5500,
          rataRataRapor: 82.0,
          memilikiDokumenAfirmasi: true,
          memilikiSuratMutasi: true,
        );
        final RekomendasiJalurResult jauhKuotaBesar =
            SmartPathwayAdvisor.evaluasi(
          sekolah: bigSchool,
          jarakMeter: 3200,
          rataRataRapor: 82.0,
          memilikiDokumenAfirmasi: true,
          memilikiSuratMutasi: true,
        );

        final double afDekat =
            dekat.getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;
        final double afSedang =
            sedang.getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;
        final double afMenengah =
            menengah.getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;
        final double afJauh =
            jauh.getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;
        final double afJauhBesar =
            jauhKuotaBesar.getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;

        final double mutDekat =
            dekat.getEvaluasi(PpdbConstants.jalurMutasi)!.skor;
        final double mutSedang =
            sedang.getEvaluasi(PpdbConstants.jalurMutasi)!.skor;
        final double mutMenengah =
            menengah.getEvaluasi(PpdbConstants.jalurMutasi)!.skor;
        final double mutJauh =
            jauh.getEvaluasi(PpdbConstants.jalurMutasi)!.skor;
        final double mutJauhBesar =
            jauhKuotaBesar.getEvaluasi(PpdbConstants.jalurMutasi)!.skor;

        expect(afDekat, inInclusiveRange(78.0, 85.0));
        expect(afSedang, inInclusiveRange(68.0, 77.0));
        expect(afMenengah, inInclusiveRange(56.0, 67.0));
        expect(afJauh, inInclusiveRange(45.0, 55.0));
        expect(afJauhBesar, lessThanOrEqualTo(58.0));

        expect(mutDekat, inInclusiveRange(72.0, 80.0));
        expect(mutSedang, inInclusiveRange(62.0, 71.0));
        expect(mutMenengah, inInclusiveRange(50.0, 61.0));
        expect(mutJauh, inInclusiveRange(40.0, 49.0));
        expect(mutJauhBesar, lessThanOrEqualTo(52.0));

        expect(mutDekat, lessThan(afDekat));
        expect(mutSedang, lessThan(afSedang));
        expect(mutMenengah, lessThan(afMenengah));
        expect(mutJauh, lessThan(afJauh));
        expect(mutJauhBesar, lessThan(afJauhBesar));
      },
    );
  });

  group('Batch 9D — Model ChildProfileModel, AppUserModel, Auth & Home Location', () {
    test(
      'AppUserModel backward-compatible untuk dokumen lama & menyimpan profil siswa, anak, serta titik rumah',
      () {
        // Dokumen Firestore versi lama tanpa field v2.2.1
        final AppUserModel legacy = AppUserModel.fromMap(
          <String, dynamic>{
            'uid': 'uid_legacy',
            'nama': 'Budi Lama',
            'email': 'budi@lampung.id',
            'role': 'siswa',
            'bookmarks': <String>['sman_1'],
          },
        );
        expect(legacy.hasHomeLocation, isFalse);
        expect(legacy.homeLabel, isEmpty);
        expect(legacy.nisn, isEmpty);
        expect(legacy.jenjangTujuan, 'SMA');
        expect(legacy.nilaiRapor, isNull);
        expect(legacy.hasStudentAcademicProfile, isFalse);
        expect(legacy.children, isEmpty);

        // Model lengkap Orang Tua + 2 anak + titik rumah
        const ChildProfileModel andi = ChildProfileModel(
          id: 'c_andi',
          nama: 'Andi',
          nisn: '0091112223',
          jenjangTujuan: 'SMP',
          nilaiRapor: 87.5,
          isAfirmasi: true,
          isMutasi: false,
        );
        const ChildProfileModel rina = ChildProfileModel(
          id: 'c_rina',
          nama: 'Rina',
          nisn: '0084445556',
          jenjangTujuan: 'SMA',
          nilaiRapor: 92.0,
          isAfirmasi: false,
          isMutasi: true,
        );
        final AppUserModel parent = AppUserModel(
          uid: 'uid_ortu_1',
          nama: 'Ibu Sari',
          email: 'sari@lampung.id',
          role: AppUserModel.roleOrangTua,
          homeLat: -5.3821,
          homeLng: 105.2582,
          homeLabel: 'Kedaton, Bandar Lampung',
          children: const <ChildProfileModel>[andi, rina],
          createdAt: DateTime(2026, 6, 1),
        );

        final Map<String, dynamic> serialized = parent.toMap();
        final AppUserModel restored = AppUserModel.fromMap(serialized);
        expect(restored.hasHomeLocation, isTrue);
        expect(restored.homeLat, closeTo(-5.3821, 0.00001));
        expect(restored.homeLng, closeTo(105.2582, 0.00001));
        expect(restored.homeLabel, 'Kedaton, Bandar Lampung');
        expect(restored.children.length, 2);
        expect(restored.children.first, andi);
        expect(restored.children.last, rina);
      },
    );

    test(
      'AuthProvider menyimpan data akademik siswa, titik rumah, & CRUD multi-anak dengan activeChild otomatis',
      () async {
        // 1. Akun Calon Siswa
        final AuthService studentService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'uid_s1',
            nama: 'Dina Kartika',
            email: 'dina@lampung.id',
            role: AppUserModel.roleSiswa,
            createdAt: DateTime(2026, 6, 1),
          ),
        );
        final AuthProvider studentAuth =
            AuthProvider(authService: studentService);

        final bool okAcademic = await studentAuth.updateStudentAcademicProfile(
          nisn: '0098765432',
          jenjangTujuan: 'SMK',
          nilaiRapor: 89.5,
          isAfirmasi: true,
          isMutasi: false,
        );
        expect(okAcademic, isTrue);
        expect(studentAuth.currentUser!.nisn, '0098765432');
        expect(studentAuth.currentUser!.jenjangTujuan, 'SMK');
        expect(studentAuth.currentUser!.nilaiRapor, 89.5);
        expect(studentAuth.currentUser!.isAfirmasi, isTrue);
        expect(studentAuth.currentUser!.hasStudentAcademicProfile, isTrue);

        // Tolak saveChildProfile untuk non-orang_tua
        final bool blockedChild = await studentAuth.saveChildProfile(
          const ChildProfileModel(id: 'c1', nama: 'Adik'),
        );
        expect(blockedChild, isFalse);

        // Simpan titik rumah & sinkron ke SchoolProvider
        final bool okHome = await studentAuth.updateHomeLocation(
          lat: -4.8260,
          lng: 104.8810,
          label: 'Kotabumi',
        );
        expect(okHome, isTrue);
        expect(studentAuth.currentUser!.hasHomeLocation, isTrue);

        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
          locationService: const _DisabledLocationService(),
        );
        schoolProvider.syncWithAuthUser(
          studentAuth.currentUser,
          scheduleAsync: false,
        );
        expect(schoolProvider.isUsingSavedHome, isTrue);
        expect(schoolProvider.activeLocationTitle, 'Rumah Tersimpan • Kotabumi');
        expect(schoolProvider.currentLocation.latitude, closeTo(-4.8260, 0.001));

        // Bisa ganti ke kabupaten manual lalu kembali ke rumah tersimpan
        schoolProvider.setFallbackKabupaten('Kota Metro');
        expect(schoolProvider.isUsingSavedHome, isFalse);
        schoolProvider.useSavedHomeLocation();
        expect(schoolProvider.isUsingSavedHome, isTrue);

        studentAuth.dispose();
        studentService.dispose();
        schoolProvider.dispose();

        // 2. Akun Orang Tua / Wali (multi-anak)
        final AuthService parentService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'uid_p1',
            nama: 'Bapak Hendra',
            email: 'hendra@lampung.id',
            role: AppUserModel.roleOrangTua,
            createdAt: DateTime(2026, 6, 1),
          ),
        );
        final AuthProvider parentAuth = AuthProvider(authService: parentService);
        expect(parentAuth.activeChild, isNull);

        expect(
          await parentAuth.saveChildProfile(
            const ChildProfileModel(
              id: 'child_1',
              nama: 'Andi',
              jenjangTujuan: 'SMP',
              nilaiRapor: 86.0,
              isAfirmasi: true,
            ),
          ),
          isTrue,
        );
        expect(parentAuth.activeChild?.id, 'child_1');

        expect(
          await parentAuth.saveChildProfile(
            const ChildProfileModel(
              id: 'child_2',
              nama: 'Rina',
              jenjangTujuan: 'SMA',
              nilaiRapor: 93.5,
              isMutasi: true,
            ),
          ),
          isTrue,
        );
        expect(parentAuth.currentUser!.children.length, 2);
        expect(parentAuth.activeChild?.id, 'child_2');

        parentAuth.selectActiveChild('child_1');
        expect(parentAuth.activeChild?.nama, 'Andi');

        expect(await parentAuth.deleteChildProfile('child_1'), isTrue);
        expect(parentAuth.currentUser!.children.length, 1);
        expect(parentAuth.activeChild?.id, 'child_2');

        parentAuth.dispose();
        parentService.dispose();
      },
    );

    test('firestore.rules mengizinkan dan memvalidasi field profil baru & pubspec versi 2.3.0+6', () {
      final String rules = File('firestore.rules').readAsStringSync();
      expect(rules, contains('isValidOptionalHomeLocation'));
      expect(rules, contains('isValidOptionalAcademicProfile'));
      expect(rules, contains('isValidOptionalChildren'));
      expect(rules, contains('homeLat'));
      expect(rules, contains('nilaiRapor'));
      expect(rules, contains('children'));

      final String pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: 2.3.0+6'));
      expect(
        kSettingsAppVersionLabel,
        'Versi 2.3.0 (Rilis Final UAS • Provinsi Lampung)',
      );
    });
  });

  group('Batch 9D — Diferensiasi Tampilan ProfileScreen per Peran', () {
    Future<void> pumpProfileForUser(
      WidgetTester tester,
      AppUserModel user, {
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final FirestoreService firestore =
          FirestoreService(forceLocalFallback: true);
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: user,
      );
      final AuthProvider authProvider = AuthProvider(authService: authService);
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: firestore,
        locationService: const _DisabledLocationService(),
      );
      await schoolProvider.loadSchools();
      final SandboxProvider sandboxProvider = SandboxProvider(
        firestoreService: firestore,
        initialUser: user,
      );
      addTearDown(() {
        authProvider.dispose();
        authService.dispose();
        schoolProvider.dispose();
        sandboxProvider.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<SchoolProvider>.value(value: schoolProvider),
            ChangeNotifierProvider<SandboxProvider>.value(
              value: sandboxProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            home: const ProfileScreen(enableNetworkTiles: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    testWidgets(
      'Peran siswa menampilkan Data Akademik Saya + Titik Lokasi Rumah tanpa Daftar Anak / Ringkasan Admin',
      (WidgetTester tester) async {
        await pumpProfileForUser(
          tester,
          AppUserModel(
            uid: 'siswa_9d',
            nama: 'Raka Pratama',
            email: 'raka@lampung.id',
            role: AppUserModel.roleSiswa,
            createdAt: DateTime(2026, 6, 1),
          ),
        );

        expect(
          find.byKey(const Key('profile_student_academic_card')),
          findsOneWidget,
        );
        expect(find.text('Data Akademik Saya'), findsOneWidget);
        expect(
          find.text(
            'Lengkapi data agar cek peluang & simulasi terisi otomatis',
          ),
          findsOneWidget,
        );
        expect(find.text('Titik Lokasi Rumah'), findsOneWidget);
        expect(find.byKey(const Key('profile_children_card')), findsNothing);
        expect(
          find.byKey(const Key('profile_admin_summary_card')),
          findsNothing,
        );

        // Buka bottom sheet edit data akademik dan simpan
        await tester.tap(
          find.byKey(const Key('profile_student_academic_edit_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('student_academic_form_sheet')),
          findsOneWidget,
        );

        await tester.enterText(
          find.byKey(const Key('student_academic_nisn_field')),
          '0091234567',
        );
        await tester.enterText(
          find.byKey(const Key('student_academic_rapor_field')),
          '91.0',
        );
        final Finder saveBtn =
            find.byKey(const Key('student_academic_save_button'));
        await tester.ensureVisible(saveBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(find.text('0091234567'), findsOneWidget);
        expect(find.text('91.0'), findsOneWidget);
      },
    );

    testWidgets(
      'Peran orang_tua menampilkan Daftar Anak, Tambah Anak, & Titik Lokasi Rumah Keluarga',
      (WidgetTester tester) async {
        await pumpProfileForUser(
          tester,
          AppUserModel(
            uid: 'ortu_9d',
            nama: 'Ibu Lestari',
            email: 'lestari@lampung.id',
            role: AppUserModel.roleOrangTua,
            children: const <ChildProfileModel>[
              ChildProfileModel(
                id: 'c_andi',
                nama: 'Andi',
                jenjangTujuan: 'SMP',
                nilaiRapor: 88.0,
                isAfirmasi: true,
              ),
            ],
            createdAt: DateTime(2026, 6, 1),
          ),
          themeMode: ThemeMode.dark,
        );

        expect(find.text('Daftar Anak'), findsOneWidget);
        expect(
          find.byKey(const Key('profile_add_child_button')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('profile_children_card')), findsOneWidget);
        expect(find.text('Andi'), findsOneWidget);
        expect(find.text('Afirmasi'), findsOneWidget);
        expect(find.text('Titik Lokasi Rumah Keluarga'), findsOneWidget);
        expect(
          find.byKey(const Key('profile_student_academic_card')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('profile_admin_summary_card')),
          findsNothing,
        );

        // Buka bottom sheet Tambah Anak & pastikan bebas assertion Material
        await tester.tap(find.byKey(const Key('profile_add_child_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('child_profile_form_sheet')),
          findsOneWidget,
        );
        await tester.enterText(
          find.byKey(const Key('child_form_nama_field')),
          'Rina',
        );
        await tester.enterText(
          find.byKey(const Key('child_form_rapor_field')),
          '91.5',
        );
        final Finder saveChildBtn =
            find.byKey(const Key('child_form_save_button'));
        await tester.ensureVisible(saveChildBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveChildBtn);
        await tester.pumpAndSettle();
        expect(find.text('Rina'), findsOneWidget);
      },
    );

    testWidgets(
      'Peran admin menampilkan Ringkasan Operasional & Panel Admin tanpa form nilai rapor / daftar anak',
      (WidgetTester tester) async {
        await pumpProfileForUser(
          tester,
          AppUserModel(
            uid: 'admin_9d',
            nama: 'Operator Lampung',
            email: 'operator@lampung.id',
            role: AppUserModel.roleAdmin,
            createdAt: DateTime(2026, 6, 1),
          ),
        );

        expect(find.text('Ringkasan Operasional'), findsOneWidget);
        expect(
          find.byKey(const Key('profile_admin_summary_card')),
          findsOneWidget,
        );
        expect(find.text('Total Sekolah'), findsOneWidget);
        expect(find.text('Foto Terverifikasi'), findsOneWidget);
        expect(find.text('Draf PPDB Masuk'), findsOneWidget);
        expect(find.text('Panel Admin & Operator'), findsOneWidget);

        // Tidak ada form nilai rapor, daftar anak, atau titik rumah
        expect(
          find.byKey(const Key('profile_student_academic_card')),
          findsNothing,
        );
        expect(find.byKey(const Key('profile_children_card')), findsNothing);
        expect(
          find.byKey(const Key('profile_home_location_card')),
          findsNothing,
        );
      },
    );
  });

  group('Batch 9D — Auto-Fill & Pemilih Multi-Anak pada Bandingkan & Simulasi', () {
    testWidgets(
      'CompareAdvisorScreen otomatis mengisi profil siswa dan menampilkan Skor Kecocokan + disclaimer',
      (WidgetTester tester) async {
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'siswa_af',
            nama: 'Nabila Azzahra',
            email: 'nabila@lampung.id',
            role: AppUserModel.roleSiswa,
            nisn: '0095556667',
            jenjangTujuan: 'SMA',
            nilaiRapor: 93.5,
            isAfirmasi: true,
            isMutasi: false,
            createdAt: DateTime(2026, 6, 1),
          ),
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
          locationService: const _DisabledLocationService(),
        );
        await schoolProvider.loadSchools();
        addTearDown(() {
          authProvider.dispose();
          authService.dispose();
          schoolProvider.dispose();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SchoolProvider>.value(
                value: schoolProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CompareAdvisorScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Siswa tidak melihat bar pemilih multi-anak
        expect(
          find.byKey(const Key('compare_child_selector_bar')),
          findsNothing,
        );

        final Finder raporField =
            find.byKey(const Key('advisor_rapor_textfield'));
        await tester.scrollUntilVisible(
          raporField,
          220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        final TextField tf = tester.widget<TextField>(raporField);
        expect(tf.controller?.text, '93.5');
        expect(find.byKey(const Key('advisor_autofill_note')), findsOneWidget);

        // Tetap bisa diubah manual untuk skenario "bagaimana jika nilai naik"
        await tester.enterText(raporField, '96.0');
        await tester.pumpAndSettle();
        expect(tf.controller?.text, '96.0');

        // Verifikasi label Skor Kecocokan & catatan estimasi di bawah hasil
        final Finder disclaimer =
            find.byKey(const Key('advisor_score_disclaimer'));
        await tester.scrollUntilVisible(
          disclaimer,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Skor Kecocokan'), findsWidgets);
        expect(
          find.text(
            'Skor adalah estimasi kecocokan jalur berdasarkan jarak, nilai, dan kuota kursi.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'CompareAdvisorScreen menampilkan chip Pilih Anak untuk orang_tua dan auto-fill berubah saat pindah anak',
      (WidgetTester tester) async {
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'ortu_af',
            nama: 'Ibu Maya',
            email: 'maya@lampung.id',
            role: AppUserModel.roleOrangTua,
            children: const <ChildProfileModel>[
              ChildProfileModel(
                id: 'andi',
                nama: 'Andi',
                nisn: '0091111111',
                jenjangTujuan: 'SMP',
                nilaiRapor: 81.5,
                isAfirmasi: true,
                isMutasi: false,
              ),
              ChildProfileModel(
                id: 'rina',
                nama: 'Rina',
                nisn: '0082222222',
                jenjangTujuan: 'SMA',
                nilaiRapor: 94.0,
                isAfirmasi: false,
                isMutasi: true,
              ),
            ],
            createdAt: DateTime(2026, 6, 1),
          ),
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
          locationService: const _DisabledLocationService(),
        );
        await schoolProvider.loadSchools();
        addTearDown(() {
          authProvider.dispose();
          authService.dispose();
          schoolProvider.dispose();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SchoolProvider>.value(
                value: schoolProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CompareAdvisorScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('compare_child_selector_bar')),
          findsOneWidget,
        );
        expect(find.text('Andi • SMP'), findsOneWidget);
        expect(find.text('Rina • SMA'), findsOneWidget);
        expect(
          find.byKey(const Key('compare_manage_children_button')),
          findsOneWidget,
        );

        final Finder raporField =
            find.byKey(const Key('advisor_rapor_textfield'));
        await tester.scrollUntilVisible(
          raporField,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(raporField).controller?.text, '81.5');

        // Scroll kembali ke atas dan pilih chip Rina • SMA
        final Finder rinaChip = find.byKey(const Key('compare_child_chip_rina'));
        await tester.scrollUntilVisible(
          rinaChip,
          -220,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(rinaChip);
        await tester.pumpAndSettle();

        expect(authProvider.activeChild?.id, 'rina');
        await tester.scrollUntilVisible(
          raporField,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(tester.widget<TextField>(raporField).controller?.text, '94.0');
        expect(find.textContaining('profil Rina'), findsOneWidget);
      },
    );

    testWidgets(
      'TrackingSandboxScreen menyediakan pemilih anak dan auto-fill formulir + Simulasi Baru',
      (WidgetTester tester) async {
        final FirestoreService firestore =
            FirestoreService(forceLocalFallback: true);
        final AppUserModel parentUser = AppUserModel(
          uid: 'ortu_sb',
          nama: 'Pak Rudi',
          email: 'rudi@lampung.id',
          role: AppUserModel.roleOrangTua,
          children: const <ChildProfileModel>[
            ChildProfileModel(
              id: 'andi',
              nama: 'Andi Saputra',
              nisn: '0091234501',
              jenjangTujuan: 'SMP',
              nilaiRapor: 84.5,
            ),
            ChildProfileModel(
              id: 'rina',
              nama: 'Rina Kusuma',
              nisn: '0081234502',
              jenjangTujuan: 'SMA',
              nilaiRapor: 92.5,
            ),
          ],
          createdAt: DateTime(2026, 6, 1),
        );
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: parentUser,
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestore,
          locationService: const _DisabledLocationService(),
        );
        await schoolProvider.loadSchools();
        final SandboxProvider sandboxProvider = SandboxProvider(
          firestoreService: firestore,
          initialUser: parentUser,
        );
        await sandboxProvider.loadDrafts();
        addTearDown(() {
          authProvider.dispose();
          authService.dispose();
          schoolProvider.dispose();
          sandboxProvider.dispose();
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

        expect(
          find.byKey(const Key('sandbox_child_selector_bar')),
          findsOneWidget,
        );

        // Pilih chip Rina sebelum tekan + Simulasi Baru
        await tester.tap(find.byKey(const Key('sandbox_child_chip_rina')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('sandbox_new_simulation_fab')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('sandbox_autofill_badge')), findsOneWidget);
        expect(find.text('Rina Kusuma'), findsOneWidget);
        expect(find.text('0081234502'), findsOneWidget);
        expect(find.text('92.5'), findsOneWidget);
      },
    );

    testWidgets(
      'TrackingSandboxScreen otomatis mengisi Nama, NISN, dan Nilai Rapor untuk peran siswa',
      (WidgetTester tester) async {
        final FirestoreService firestore =
            FirestoreService(forceLocalFallback: true);
        final AppUserModel studentUser = AppUserModel(
          uid: 'siswa_sb',
          nama: 'Fajar Ramadhan',
          email: 'fajar@lampung.id',
          role: AppUserModel.roleSiswa,
          nisn: '0097778889',
          jenjangTujuan: 'SMA',
          nilaiRapor: 89.0,
          createdAt: DateTime(2026, 6, 1),
        );
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: studentUser,
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestore,
          locationService: const _DisabledLocationService(),
        );
        await schoolProvider.loadSchools();
        final SandboxProvider sandboxProvider = SandboxProvider(
          firestoreService: firestore,
          initialUser: studentUser,
        );
        await sandboxProvider.loadDrafts();
        addTearDown(() {
          authProvider.dispose();
          authService.dispose();
          schoolProvider.dispose();
          sandboxProvider.dispose();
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

        expect(
          find.byKey(const Key('sandbox_child_selector_bar')),
          findsNothing,
        );
        await tester.tap(find.byKey(const Key('sandbox_new_simulation_fab')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('sandbox_autofill_badge')), findsOneWidget);
        expect(find.text('Fajar Ramadhan'), findsOneWidget);
        expect(find.text('0097778889'), findsOneWidget);
        expect(find.text('89.0'), findsOneWidget);
      },
    );
  });
}
