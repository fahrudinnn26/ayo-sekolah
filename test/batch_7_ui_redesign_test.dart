import 'dart:async';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/registration_draft_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/seed/lampung_schools_data.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/auth_screen.dart';
import 'package:ayo_sekolah/presentation/screens/compare_advisor_screen.dart';
import 'package:ayo_sekolah/presentation/screens/home_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_screen.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/screens/tracking_sandbox_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/school_card.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _TestDisabledLocationService extends LocationService {
  const _TestDisabledLocationService();

  @override
  Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return const LocationResult(
      status: LocationStatus.serviceDisabled,
      pesan: 'GPS nonaktif pada pengujian Sprint 7.',
    );
  }
}

class _TestOnlineConnectivityService extends ConnectivityService {
  final StreamController<List<ConnectivityResult>> _controller =
      StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _controller.stream;

  @override
  Future<bool> hasInternetConnection() async => true;

  Future<void> dispose() => _controller.close();
}

/// Menetapkan ukuran layar ponsel ramping (`360x800`) untuk memverifikasi
/// seluruh redesign bebas RenderFlex overflow.
void _setNarrowPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  group('Sprint Minggu 7 — Redesign UI/UX Menyeluruh', () {
    test('AppTheme menerapkan palet 90/10 #F7F8FA & border halus #E6E8EC', () {
      expect(AppTheme.surfaceBackground, const Color(0xFFF7F8FA));
      expect(AppTheme.dividerColor, const Color(0xFFE6E8EC));
      expect(AppTheme.lightTheme.scaffoldBackgroundColor, const Color(0xFFF7F8FA));
      expect(AppTheme.minTouchTargetSize, 48.0);
    });

    testWidgets(
      'HomeScreen & SchoolCard render bersih tanpa overflow pada layar 360dp',
      (WidgetTester tester) async {
        _setNarrowPhoneViewport(tester);

        final _TestOnlineConnectivityService connectivity =
            _TestOnlineConnectivityService();
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivity,
        );
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
          locationService: const _TestDisabledLocationService(),
        );
        addTearDown(() async {
          schoolProvider.dispose();
          connectivityProvider.dispose();
          await connectivity.dispose();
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

        expect(
          find.byKey(const Key('home_compact_location_bar')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('home_refresh_gps_button')), findsOneWidget);
        expect(find.byKey(const Key('home_view_mode_toggle')), findsOneWidget);
        expect(
          find.byKey(const Key('home_region_filter_button')),
          findsOneWidget,
        );
        expect(find.byType(SchoolCard), findsWidgets);
        expect(find.textContaining('kursi'), findsWidgets);
        expect(find.textContaining('Akreditasi'), findsWidgets);

        // Pastikan target sentuh tombol minimal 48dp
        final Size gpsBtnSize = tester.getSize(
          find.byKey(const Key('home_refresh_gps_button')),
        );
        expect(gpsBtnSize.height, greaterThanOrEqualTo(48.0));
        expect(gpsBtnSize.width, greaterThanOrEqualTo(48.0));

        // Pastikan mode Peta juga bebas overflow di 360dp
        await tester.tap(find.byKey(const Key('home_view_mode_map')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('home_zonasi_map')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'SchoolDetailScreen mendukung pergantian 3 tab, sticky action bar, & bebas overflow pada layar 360dp',
      (WidgetTester tester) async {
        _setNarrowPhoneViewport(tester);

        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
          locationService: const _TestDisabledLocationService(),
        );
        addTearDown(schoolProvider.dispose);
        await schoolProvider.loadSchools();

        final SchoolModel school = lampungSchoolsData.first;

        await tester.pumpWidget(
          ChangeNotifierProvider<SchoolProvider>.value(
            value: schoolProvider,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: SchoolDetailScreen(
                school: school,
                enableNetworkTiles: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Verifikasi hero, strip 3 metrik cepat, & sticky bottom action bar
        expect(
          find.byKey(const Key('school_detail_hero_photo')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('school_detail_photo_count_badge')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('school_detail_metrics_strip')),
          findsOneWidget,
        );
        expect(find.text('Jarak'), findsOneWidget);
        expect(find.text('Passing Grade'), findsOneWidget);
        expect(find.text('Total Kuota'), findsOneWidget);

        expect(
          find.byKey(const Key('school_detail_sticky_action_bar')),
          findsOneWidget,
        );
        expect(find.text('Simulasi Daftar'), findsOneWidget);
        expect(find.text('Chat WA'), findsOneWidget);
        expect(find.text('Portal PPDB'), findsOneWidget);

        // Target sentuh tombol sticky bar >= 48dp
        expect(
          tester
              .getSize(find.byKey(const Key('school_detail_simulate_button')))
              .height,
          greaterThanOrEqualTo(48.0),
        );
        expect(
          tester
              .getSize(find.byKey(const Key('school_detail_wa_button')))
              .height,
          greaterThanOrEqualTo(48.0),
        );
        expect(
          tester
              .getSize(find.byKey(const Key('school_detail_portal_button')))
              .height,
          greaterThanOrEqualTo(48.0),
        );

        // Tab 1 aktif secara default: Ringkasan (4 tab: Ringkasan, Kuota, Fasilitas, Ulasan)
        expect(find.text('Ringkasan'), findsOneWidget);
        expect(find.text('Kuota'), findsOneWidget);
        expect(find.text('Fasilitas'), findsOneWidget);
        expect(find.text('Ulasan'), findsOneWidget);
        expect(
          find.byKey(const Key('detail_tab_content_ringkasan')),
          findsOneWidget,
        );
        expect(find.text('Alamat Sekolah / Posko'), findsOneWidget);
        expect(find.byKey(const Key('school_detail_mini_map')), findsOneWidget);
        expect(find.text('Perbesar Peta'), findsOneWidget);
        expect(find.text('Rute Google Maps'), findsOneWidget);
        expect(
          find.byKey(const Key('detail_tab_content_kuota')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('detail_tab_content_dokumentasi')),
          findsNothing,
        );

        // Pindah ke Tab 2: Kuota Jalur (grid 2x2 4 jalur + progress bar)
        await tester.tap(find.byKey(const Key('detail_tab_kuota')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('detail_tab_content_kuota')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('detail_tab_content_ringkasan')),
          findsNothing,
        );
        expect(find.text('Zonasi'), findsOneWidget);
        expect(find.text('Prestasi'), findsOneWidget);
        expect(find.text('Afirmasi'), findsOneWidget);
        expect(find.text('Mutasi'), findsOneWidget);
        expect(find.byType(FluidProgressBar), findsNWidgets(4));
        expect(find.text('Total Daya Tampung'), findsOneWidget);

        // Pindah ke Tab 3: Dokumentasi & Fasilitas
        await tester.tap(find.byKey(const Key('detail_tab_dokumentasi')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('detail_tab_content_dokumentasi')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('detail_tab_content_kuota')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('school_detail_gallery_section')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('school_detail_gallery_item_0')),
          findsOneWidget,
        );
        expect(find.text('Daftar Fasilitas'), findsOneWidget);

        // Kembali ke Tab 1: Ringkasan & Peta
        await tester.tap(find.byKey(const Key('detail_tab_ringkasan')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('detail_tab_content_ringkasan')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('school_detail_mini_map')), findsOneWidget);

        // Sticky bar tetap tampil di akhir
        expect(
          find.byKey(const Key('school_detail_sticky_action_bar')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CompareAdvisorScreen mendukung expand/collapse 4 jalur, pill toggle ringkas, & bebas overflow pada 360dp',
      (WidgetTester tester) async {
        _setNarrowPhoneViewport(tester);

        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
          locationService: const _TestDisabledLocationService(),
        );
        addTearDown(schoolProvider.dispose);
        await schoolProvider.loadSchools();

        final SchoolModel schoolA = schoolProvider.allSchools[0];
        final SchoolModel schoolB = schoolProvider.allSchools[1];
        schoolProvider.addSchoolToCompare(schoolA);
        schoolProvider.addSchoolToCompare(schoolB);

        await tester.pumpWidget(
          ChangeNotifierProvider<SchoolProvider>.value(
            value: schoolProvider,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: CompareAdvisorScreen(
                onStartSandboxSimulation: (
                  SchoolModel school, {
                  String? initialJalur,
                  double? initialRapor,
                }) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Pastikan kotak penjelasan instruksional panjang telah dihapus
        expect(
          find.textContaining('Kotak berwarna hijau menandakan'),
          findsNothing,
        );
        expect(
          find.textContaining('Bandingkan maksimal 2 sekolah'),
          findsNothing,
        );
        expect(find.byKey(const Key('compare_matrix_card')), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_rounded), findsWidgets);

        final Finder scrollable = find.byType(Scrollable).first;

        // Verifikasi kartu ringkas Profil Nilai Siswa + 2 pill toggle >= 48dp
        final Finder afirmasiToggle =
            find.byKey(const Key('advisor_afirmasi_switch'));
        final Finder mutasiToggle =
            find.byKey(const Key('advisor_mutasi_switch'));
        await tester.scrollUntilVisible(
          afirmasiToggle,
          250,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();

        expect(find.text('Profil Nilai Siswa'), findsOneWidget);
        expect(afirmasiToggle, findsOneWidget);
        expect(mutasiToggle, findsOneWidget);
        expect(tester.getSize(afirmasiToggle).height, greaterThanOrEqualTo(48));
        expect(tester.getSize(mutasiToggle).height, greaterThanOrEqualTo(48));

        await tester.tap(afirmasiToggle);
        await tester.pumpAndSettle();

        // Scroll ke kartu expandable jalur pertama (Zonasi) milik schoolA
        final Finder zonasiTile = find.byKey(
          Key('advisor_pathway_tile_${schoolA.idSchool}_Zonasi'),
        );
        final Finder zonasiDetail = find.byKey(
          Key('advisor_pathway_detail_${schoolA.idSchool}_Zonasi'),
        );
        final Finder prestasiTile = find.byKey(
          Key('advisor_pathway_tile_${schoolA.idSchool}_Prestasi'),
        );
        final Finder prestasiDetail = find.byKey(
          Key('advisor_pathway_detail_${schoolA.idSchool}_Prestasi'),
        );

        await tester.scrollUntilVisible(
          zonasiTile,
          220,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();

        // Awalnya seluruh rincian jalur tertutup (collapsed)
        expect(zonasiTile, findsOneWidget);
        expect(zonasiDetail, findsNothing);
        expect(prestasiDetail, findsNothing);

        // Ketuk Zonasi -> terbuka (expanded) dan menampilkan alasan & syarat
        await tester.tap(zonasiTile);
        await tester.pumpAndSettle();
        expect(zonasiDetail, findsOneWidget);
        expect(
          find.descendant(
            of: zonasiDetail,
            matching: find.textContaining('Syarat utama:'),
          ),
          findsOneWidget,
        );

        // Ketuk header Zonasi lagi -> kembali tertutup (collapsed)
        await tester.tap(
          find.descendant(
            of: zonasiTile,
            matching: find.text('Zonasi'),
          ),
        );
        await tester.pumpAndSettle();
        expect(zonasiDetail, findsNothing);

        // Ketuk Prestasi -> terbuka secara independen
        await tester.scrollUntilVisible(
          prestasiTile,
          180,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(prestasiTile);
        await tester.pumpAndSettle();
        expect(prestasiDetail, findsOneWidget);
        expect(zonasiDetail, findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'TrackingSandboxScreen checklist berkas lipat (expand/collapse + progres X/4 siap) & bebas overflow pada 360dp',
      (WidgetTester tester) async {
        _setNarrowPhoneViewport(tester);

        final FirestoreService firestore =
            FirestoreService(forceLocalFallback: true);
        const String draftId = 'draft_sprint7_1';
        await firestore.createRegistrationDraft(
          RegistrationDraftModel(
            idRegistrasi: draftId,
            idSchool: lampungSchoolsData.first.idSchool,
            namaSekolah: lampungSchoolsData.first.namaSekolah,
            namaSiswa: 'Nabila Azzahra',
            nisn: '0091122334',
            jalurPilihan: PpdbConstants.jalurZonasi,
            rataRataRapor: 89.2,
            jarakMeter: 480,
            statusSeleksi: PpdbConstants.statusKelengkapanBerkas,
            createdAt: DateTime(2026, 7, 1, 9, 30),
            userId: 'uid_sprint7',
            catatanOperator: 'Kartu Keluarga sudah sesuai.',
            validatedBy: 'Operator Lampung',
          ),
        );

        final AppUserModel user = AppUserModel(
          uid: 'uid_sprint7',
          nama: 'Nabila Azzahra',
          email: 'nabila@example.com',
          role: AppUserModel.roleSiswa,
          createdAt: DateTime(2026, 1, 1),
        );
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: user,
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestore,
          locationService: const _TestDisabledLocationService(),
        );
        final SandboxProvider sandboxProvider = SandboxProvider(
          firestoreService: firestore,
          initialUser: user,
        );
        addTearDown(() {
          sandboxProvider.dispose();
          schoolProvider.dispose();
          authProvider.dispose();
          authService.dispose();
        });
        await schoolProvider.loadSchools();
        await sandboxProvider.loadDrafts();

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

        // Strip info ramping 1-2 baris
        expect(find.byKey(const Key('sandbox_info_strip')), findsOneWidget);
        expect(
          find.text('Latihan Mandiri • Bukan portal resmi'),
          findsOneWidget,
        );

        final Finder scrollable = find.byType(Scrollable).first;
        final Finder checklistTile =
            find.byKey(const Key('sandbox_checklist_tile_$draftId'));
        final Finder checklistBadge =
            find.byKey(const Key('sandbox_checklist_badge_$draftId'));
        final Finder firstCheckItem =
            find.byKey(const Key('sandbox_checklist_item_${draftId}_0'));
        final Finder secondCheckItem =
            find.byKey(const Key('sandbox_checklist_item_${draftId}_1'));

        await tester.scrollUntilVisible(
          checklistTile,
          180,
          scrollable: scrollable,
        );
        await tester.pumpAndSettle();

        // Awalnya checklist berkas tertutup (collapsed) dengan ringkasan 0/4 siap
        expect(checklistTile, findsOneWidget);
        expect(
          find.descendant(of: checklistBadge, matching: find.text('0/4 siap')),
          findsOneWidget,
        );
        expect(firstCheckItem, findsNothing);

        // Ketuk untuk membuka checklist (expand)
        await tester.tap(checklistTile);
        await tester.pumpAndSettle();
        expect(firstCheckItem, findsOneWidget);
        expect(secondCheckItem, findsOneWidget);
        expect(find.byType(CheckboxListTile), findsNWidgets(4));

        // Centang 2 berkas -> badge menjadi 2/4 siap
        await tester.ensureVisible(firstCheckItem);
        await tester.tap(firstCheckItem);
        await tester.pumpAndSettle();
        await tester.ensureVisible(secondCheckItem);
        await tester.tap(secondCheckItem);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: checklistBadge, matching: find.text('2/4 siap')),
          findsOneWidget,
        );

        // Ketuk judul checklist untuk melipat kembali (collapse)
        await tester.ensureVisible(checklistTile);
        await tester.tap(find.text('Checklist Berkas'));
        await tester.pumpAndSettle();
        expect(firstCheckItem, findsNothing);
        expect(
          find.descendant(of: checklistBadge, matching: find.text('2/4 siap')),
          findsOneWidget,
        );

        // Pastikan FAB tidak menimpa tombol portal saat scroll mentok bawah
        final ScrollableState scrollableState =
            tester.state<ScrollableState>(scrollable);
        scrollableState.position
            .jumpTo(scrollableState.position.maxScrollExtent);
        await tester.pumpAndSettle();

        final Rect portalRect =
            tester.getRect(find.text('Buka Portal Resmi PPDB'));
        final Rect fabRect = tester.getRect(
          find.byKey(const Key('sandbox_new_simulation_fab')),
        );
        expect(portalRect.overlaps(fabRect), isFalse);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'ProfileScreen & AuthScreen render bersih tanpa overflow pada layar 360dp',
      (WidgetTester tester) async {
        _setNarrowPhoneViewport(tester);

        final _TestOnlineConnectivityService connectivity =
            _TestOnlineConnectivityService();
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivity,
        );
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'uid_admin_s7',
            nama: 'Hendra Operator Lampung',
            email: 'hendra.operator@lampung.go.id',
            role: AppUserModel.roleAdmin,
            bookmarks: <String>[lampungSchoolsData.first.idSchool],
            createdAt: DateTime(2026, 1, 1),
          ),
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
          locationService: const _TestDisabledLocationService(),
        );
        addTearDown(() async {
          schoolProvider.dispose();
          authProvider.dispose();
          authService.dispose();
          connectivityProvider.dispose();
          await connectivity.dispose();
        });
        await connectivityProvider.initialize();
        await schoolProvider.loadSchools();

        // 1. ProfileScreen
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
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const ProfileScreen(enableNetworkTiles: false),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('profile_screen')), findsOneWidget);
        expect(find.text('Hendra Operator Lampung'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. AuthScreen (Masuk & Daftar Akun)
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ConnectivityProvider>.value(
                value: connectivityProvider,
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const AuthScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('auth_screen')), findsOneWidget);

        await tester.tap(find.byKey(const Key('auth_mode_register_tab')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('auth_nama_field')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
