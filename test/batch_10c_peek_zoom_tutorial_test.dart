import 'dart:async';
import 'dart:io';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/utils/user_level_helper.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/models/school_review_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/external_launcher_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/review_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/developer_about_screen.dart';
import 'package:ayo_sekolah/presentation/screens/home_screen.dart';
import 'package:ayo_sekolah/presentation/screens/main_navigation_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_photo_viewer_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_screen.dart';
import 'package:ayo_sekolah/presentation/screens/settings_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/interactive_tutorial_overlay.dart';
import 'package:ayo_sekolah/presentation/widgets/school_card.dart';
import 'package:ayo_sekolah/presentation/widgets/school_peek_overlay.dart';
import 'package:ayo_sekolah/presentation/widgets/welcome_greeting_banner.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class _FakeConnectivityService extends ConnectivityService {
  _FakeConnectivityService({this.online = true});

  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool online;

  @override
  Future<bool> hasInternetConnection() async => online;

  @override
  Stream<bool> get onStatusChanged => _controller.stream;

  Future<void> dispose() async {
    await _controller.close();
  }
}

class _FakeExternalLauncherService extends ExternalLauncherService {
  _FakeExternalLauncherService();

  int mapsLaunchCount = 0;
  String? lastLabel;

  @override
  Future<ExternalLaunchResult> openGoogleMapsDirections({
    required double latitude,
    required double longitude,
    String? label,
    String? kabupaten,
  }) async {
    mapsLaunchCount += 1;
    lastLabel = label;
    return const ExternalLaunchResult(
      success: true,
      message: 'Berhasil membuka peta (simulasi).',
    );
  }
}

AppUserModel _makeUser({
  required String uid,
  required String nama,
  String email = 'user@lampung.id',
  String role = AppUserModel.roleSiswa,
  String photoUrl = '',
  List<String> bookmarks = const <String>[],
}) {
  return AppUserModel(
    uid: uid,
    nama: nama,
    email: email,
    role: role,
    photoUrl: photoUrl,
    bookmarks: bookmarks,
    createdAt: DateTime(2026, 5, 1),
  );
}

SchoolModel _sampleSchool({
  String id = 'sch_test_peek',
  String nama = 'SMAN 2 Bandar Lampung',
  String jenjang = 'SMA',
}) {
  return SchoolModel(
    idSchool: id,
    namaSekolah: nama,
    jenjang: jenjang,
    status: 'Negeri',
    akreditasi: 'A',
    kabupaten: 'Kota Bandar Lampung',
    kecamatan: 'Tanjung Karang Pusat',
    npsn: '10807063',
    latitude: -5.4085,
    longitude: 105.2582,
    kontakWa: '',
    kuota: const <String, int>{
      'Zonasi': 180,
      'Prestasi': 108,
      'Afirmasi': 54,
      'Mutasi': 18,
    },
    passingGrade: 88.5,
    fasilitas: const <String>['Laboratorium IPA', 'Perpustakaan'],
    urlPortalPpdb: 'https://lampung.spmb.id',
    alamatPosko: 'Jl. Amir Hamzah No. 01, Gotong Royong, Bandar Lampung',
    fotoUtama: '',
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Batch 10C — Long-Press Peek & Pop Blur pada SchoolCard', () {
    testWidgets(
      'onLongPress pada SchoolCard di HomeScreen membuka SchoolPeekOverlay dengan 5 menu aksi cepat, rating bintang, & menutup bersih saat area blur diketuk',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final _FakeConnectivityService connectivityService =
            _FakeConnectivityService(online: true);
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivityService,
        );
        await connectivityProvider.initialize();
        final FirestoreService firestoreService = FirestoreService(
          forceLocalFallback: true,
        );
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: _makeUser(
            uid: 'uid_peek_1',
            nama: 'Raka Pratama',
          ),
        );
        final AuthProvider authProvider = AuthProvider(
          authService: authService,
        );
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestoreService,
          locationService: const _DisabledLocationService(),
        );
        await schoolProvider.loadSchools();
        final ReviewProvider reviewProvider = ReviewProvider(
          firestoreService: firestoreService,
        );
        await reviewProvider.loadReviews();

        final SchoolModel firstSchool = schoolProvider.filteredSchools.first;
        final DateTime reviewNow = DateTime(2026, 6, 1, 9, 0);
        await reviewProvider.submitReview(
          SchoolReviewModel(
            idReview: '${firstSchool.idSchool}_uid_peek_1',
            idSchool: firstSchool.idSchool,
            userId: 'uid_peek_1',
            authorName: 'Raka Pratama',
            authorRole: AppUserModel.roleSiswa,
            reviewerStatus: SchoolReviewModel.statusSiswaAlumni,
            authorLevel: 1,
            authorBadgeTitle: 'Penjelajah Baru',
            rating: 5,
            komentar: 'Sekolah nyaman dengan fasilitas lengkap.',
            createdAt: reviewNow,
            updatedAt: reviewNow,
          ),
        );

        addTearDown(() async {
          reviewProvider.dispose();
          schoolProvider.dispose();
          authProvider.dispose();
          authService.dispose();
          connectivityProvider.dispose();
          await connectivityService.dispose();
        });

        int compareNavCalls = 0;
        SchoolModel? simulatedSchool;
        final _FakeExternalLauncherService fakeLauncher =
            _FakeExternalLauncherService();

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
              ChangeNotifierProvider<ReviewProvider>.value(
                value: reviewProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: HomeScreen(
                enableNetworkTiles: false,
                launcherService: fakeLauncher,
                onNavigateToCompare: () => compareNavCalls += 1,
                onStartSandboxSimulation: (SchoolModel s) =>
                    simulatedSchool = s,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final Finder firstCard = find.byType(SchoolCard).first;
        expect(firstCard, findsOneWidget);

        // 1. Long-press membuka overlay blur dengan 5 aksi cepat
        await tester.longPress(firstCard);
        await tester.pumpAndSettle();

        expect(find.byType(SchoolPeekOverlay), findsOneWidget);
        expect(find.byKey(const Key('school_peek_overlay')), findsOneWidget);
        expect(
          find.byKey(const Key('school_peek_backdrop_filter')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('school_peek_card')), findsOneWidget);
        expect(
          find.byKey(const Key('school_peek_rating_chip')),
          findsOneWidget,
        );
        expect(find.text('Lihat Detail Sekolah'), findsOneWidget);
        expect(find.text('Bandingkan Sekolah'), findsOneWidget);
        expect(find.text('Simpan Favorit'), findsOneWidget);
        expect(find.text('Rute Google Maps'), findsOneWidget);
        expect(find.text('Simulasi Daftar'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. Ketuk area blur di pojok kiri atas untuk menutup bersih
        await tester.tapAt(const Offset(6, 6));
        await tester.pumpAndSettle();
        expect(find.byType(SchoolPeekOverlay), findsNothing);

        // 3. Uji aksi cepat: Simpan Favorit -> label berubah jadi Hapus Favorit
        await tester.longPress(firstCard);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('school_peek_action_bookmark')));
        await tester.pumpAndSettle();
        expect(authProvider.isBookmarked(firstSchool.idSchool), isTrue);

        await tester.longPress(firstCard);
        await tester.pumpAndSettle();
        expect(find.text('Hapus Favorit'), findsOneWidget);

        // 4. Uji aksi cepat: Bandingkan Sekolah -> tambah & pindah tab
        await tester.tap(find.byKey(const Key('school_peek_action_compare')));
        await tester.pumpAndSettle();
        expect(schoolProvider.isSchoolCompared(firstSchool.idSchool), isTrue);
        expect(compareNavCalls, 1);

        // 5. Uji aksi cepat: Rute Google Maps (online)
        await tester.longPress(firstCard);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('school_peek_action_maps')));
        await tester.pumpAndSettle();
        expect(fakeLauncher.mapsLaunchCount, 1);
        expect(fakeLauncher.lastLabel, firstSchool.namaSekolah);

        // 6. Uji aksi cepat: Simulasi Daftar
        await tester.longPress(firstCard);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('school_peek_action_simulate')));
        await tester.pumpAndSettle();
        expect(simulatedSchool?.idSchool, firstSchool.idSchool);

        // 7. Uji aksi cepat: Lihat Detail Sekolah
        await tester.longPress(firstCard);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('school_peek_action_detail')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('school_detail_screen')), findsOneWidget);
      },
    );

    testWidgets(
      'SchoolPeekOverlay menahan bookmark Tamu & menampilkan peringatan offline saat Rute Maps dibuka tanpa internet',
      (WidgetTester tester) async {
        final _FakeConnectivityService connectivityService =
            _FakeConnectivityService(online: false);
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivityService,
        );
        await connectivityProvider.initialize();
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: _makeUser(
            uid: 'guest_peek',
            nama: 'Tamu',
            email: '',
            role: AppUserModel.roleTamu,
          ),
        );
        final AuthProvider authProvider = AuthProvider(
          authService: authService,
        );
        final _FakeExternalLauncherService fakeLauncher =
            _FakeExternalLauncherService();
        final SchoolModel school = _sampleSchool();

        addTearDown(() async {
          authProvider.dispose();
          authService.dispose();
          connectivityProvider.dispose();
          await connectivityService.dispose();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ConnectivityProvider>.value(
                value: connectivityProvider,
              ),
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ],
            child: MaterialApp(
              theme: AppTheme.darkTheme,
              home: Scaffold(
                body: Builder(
                  builder: (BuildContext ctx) {
                    return Center(
                      child: ElevatedButton(
                        key: const Key('open_peek_btn'),
                        onPressed: () => showSchoolPeekOverlay(
                          ctx,
                          school: school,
                          jarakMeter: 620,
                          launcherService: fakeLauncher,
                        ),
                        child: const Text('Buka Peek'),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        // Cek Tamu saat menekan Simpan Favorit
        await tester.tap(find.byKey(const Key('open_peek_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('school_peek_action_bookmark')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('guest_auth_prompt_dialog')), findsOneWidget);
        await tester.tap(find.text('Nanti Saja'));
        await tester.pumpAndSettle();

        // Cek Offline saat menekan Rute Google Maps
        await tester.tap(find.byKey(const Key('open_peek_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('school_peek_action_maps')));
        await tester.pumpAndSettle();
        expect(fakeLauncher.mapsLaunchCount, 0);
        expect(
          find.byKey(const Key('offline_warning_snackbar')),
          findsOneWidget,
        );
      },
    );
  });

  group('Batch 10C — Zoom Foto Profil Layar Penuh (ProfilePhotoViewerScreen)', () {
    testWidgets(
      'ketuk avatar di ProfileScreen membuka ProfilePhotoViewerScreen dengan InteractiveViewer, Hero, level badge, & tombol Ubah Foto; ketuk ikon kamera langsung buka picker',
      (WidgetTester tester) async {
        final _FakeConnectivityService connectivityService =
            _FakeConnectivityService(online: true);
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivityService,
        );
        await connectivityProvider.initialize();
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: _makeUser(
            uid: 'uid_zoom_1',
            nama: 'Nadia Kartika',
            role: AppUserModel.roleSiswa,
            bookmarks: const <String>['sch_sman2_bdl'],
          ),
        );
        final AuthProvider authProvider = AuthProvider(
          authService: authService,
        );
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
          locationService: const _DisabledLocationService(),
        );
        await schoolProvider.loadSchools();

        addTearDown(() async {
          schoolProvider.dispose();
          authProvider.dispose();
          authService.dispose();
          connectivityProvider.dispose();
          await connectivityService.dispose();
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
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const ProfileScreen(enableNetworkTiles: false),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Ketuk area utama avatar -> buka ProfilePhotoViewerScreen
        await tester.tap(find.byKey(const Key('profile_user_avatar')));
        await tester.pumpAndSettle();

        expect(find.byType(ProfilePhotoViewerScreen), findsOneWidget);
        expect(
          find.byKey(const Key('profile_photo_viewer_screen')),
          findsOneWidget,
        );
        final InteractiveViewer viewer = tester.widget<InteractiveViewer>(
          find.byKey(const Key('profile_photo_viewer_interactive')),
        );
        expect(viewer.minScale, 1.0);
        expect(viewer.maxScale, 4.0);
        expect(
          find.byKey(const Key('profile_photo_viewer_initials_avatar')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_photo_viewer_level_badge')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_photo_viewer_edit_button')),
          findsOneWidget,
        );
        expect(find.text('Nadia Kartika'), findsOneWidget);

        // Double-tap memperbesar & double-tap lagi mereset zoom
        final Finder doubleTapArea = find.byKey(
          const Key('profile_photo_viewer_double_tap_area'),
        );
        await tester.tap(doubleTapArea);
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tap(doubleTapArea);
        await tester.pumpAndSettle();
        expect(
          find.text('Ketuk 2× untuk kembali ke ukuran awal'),
          findsOneWidget,
        );

        // Ketuk tombol Ubah Foto di AppBar -> buka modal ganti foto
        await tester.tap(
          find.byKey(const Key('profile_photo_viewer_edit_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('profile_photo_picker_sheet')),
          findsOneWidget,
        );
        await tester.tap(find.text('Batal'));
        await tester.pumpAndSettle();

        // Kembali ke ProfileScreen
        await tester.pageBack();
        await tester.pumpAndSettle();
        expect(find.byType(ProfilePhotoViewerScreen), findsNothing);

        // 2. Ketuk ikon kamera kecil di pojok kanan bawah -> langsung buka picker
        await tester.tap(find.byKey(const Key('user_avatar_edit_badge')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('profile_photo_picker_sheet')),
          findsOneWidget,
        );
        expect(find.byType(ProfilePhotoViewerScreen), findsNothing);
      },
    );

    testWidgets(
      'ProfilePhotoViewerScreen menyembunyikan tombol Ubah Foto untuk akun Tamu',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: ProfilePhotoViewerScreen(
              nama: 'Tamu',
              isGuest: true,
              levelInfo: calculateUserLevel(
                user: _makeUser(
                  uid: 'g1',
                  nama: 'Tamu',
                  email: '',
                  role: AppUserModel.roleTamu,
                ),
                bookmarkCount: 0,
                draftCount: 0,
                reviewCount: 0,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('profile_photo_viewer_edit_button')),
          findsNothing,
        );
        expect(find.text('Pengunjung Tamu'), findsOneWidget);
      },
    );
  });

  group('Batch 10C — Tutorial Lintas 4 Tab (6 Langkah) & Sapaan Adaptif', () {
    Future<({AuthProvider auth, SettingsProvider settings})> pumpMainNavigation(
      WidgetTester tester, {
      required AppUserModel user,
      required AuthEntryReason entryReason,
      SettingsProvider? settingsProvider,
      DateTime Function()? nowProvider,
      bool enableAutoTutorial = true,
      bool settle = false,
    }) async {
      final SettingsProvider settings = settingsProvider ?? SettingsProvider();
      if (!settings.isLoaded) {
        await settings.initialize();
      }
      final _FakeConnectivityService connectivityService =
          _FakeConnectivityService(online: true);
      final ConnectivityProvider connectivityProvider = ConnectivityProvider(
        connectivityService: connectivityService,
      );
      await connectivityProvider.initialize();
      final FirestoreService firestoreService = FirestoreService(
        forceLocalFallback: true,
      );
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: user,
      );
      final AuthProvider authProvider = AuthProvider(
        authService: authService,
        initialEntryReason: entryReason,
      );
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: firestoreService,
        locationService: const _DisabledLocationService(),
      );
      final SandboxProvider sandboxProvider = SandboxProvider(
        firestoreService: firestoreService,
        initialUser: user,
      );
      final ReviewProvider reviewProvider = ReviewProvider(
        firestoreService: firestoreService,
      );

      addTearDown(() async {
        if (settingsProvider == null) {
          settings.dispose();
        }
        reviewProvider.dispose();
        sandboxProvider.dispose();
        schoolProvider.dispose();
        authProvider.dispose();
        authService.dispose();
        connectivityProvider.dispose();
        await connectivityService.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
            Provider<ConnectivityService>.value(value: connectivityService),
            ChangeNotifierProvider<ConnectivityProvider>.value(
              value: connectivityProvider,
            ),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<SchoolProvider>.value(value: schoolProvider),
            ChangeNotifierProvider<SandboxProvider>.value(
              value: sandboxProvider,
            ),
            ChangeNotifierProvider<ReviewProvider>.value(value: reviewProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: MainNavigationScreen(
              key: ValueKey<String>(
                'nav_${user.uid}_${entryReason.name}',
              ),
              enableAutoTutorial: enableAutoTutorial,
              nowProvider: nowProvider,
            ),
          ),
        ),
      );

      if (settle) {
        await tester.pumpAndSettle();
      } else {
        // Pump beberapa frame agar postFrameCallback & animasi masuk selesai
        // tanpa menunggu auto-dismiss banner (3,8 detik).
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        await tester.pump(const Duration(milliseconds: 320));
      }

      return (auth: authProvider, settings: settings);
    }

    test('AuthProvider membedakan freshRegister, returningLogin, dan appLaunch', () async {
      final AuthService authService = AuthService(forceLocalFallback: true);
      final AuthProvider auth = AuthProvider(authService: authService);
      addTearDown(() {
        auth.dispose();
        authService.dispose();
      });

      expect(auth.entryReason, AuthEntryReason.appLaunch);

      final bool registered = await auth.register(
        nama: 'Dina Larasati',
        email: 'dina.10c@lampung.id',
        password: 'password123',
        role: AppUserModel.roleSiswa,
      );
      expect(registered, isTrue);
      expect(auth.entryReason, AuthEntryReason.freshRegister);
      expect(auth.isNewlyRegisteredSession, isTrue);
      expect(auth.justSignedInExistingAccount, isFalse);

      await auth.logout();
      expect(auth.entryReason, AuthEntryReason.appLaunch);

      final bool loggedIn = await auth.login(
        'dina.10c@lampung.id',
        'password123',
      );
      expect(loggedIn, isTrue);
      expect(auth.entryReason, AuthEntryReason.returningLogin);
      expect(auth.justSignedInExistingAccount, isTrue);
      expect(auth.isNewlyRegisteredSession, isFalse);

      await auth.logout();
      final bool guestOk = await auth.loginAsGuest();
      expect(guestOk, isTrue);
      expect(auth.entryReason, AuthEntryReason.appLaunch);
    });

    test('resolveTimeGreetingPrefix memetakan pagi, siang, sore, dan malam secara tepat', () {
      expect(resolveTimeGreetingPrefix(DateTime(2026, 6, 1, 7, 30)), 'Selamat pagi');
      expect(resolveTimeGreetingPrefix(DateTime(2026, 6, 1, 12, 15)), 'Selamat siang');
      expect(resolveTimeGreetingPrefix(DateTime(2026, 6, 1, 16, 45)), 'Selamat sore');
      expect(resolveTimeGreetingPrefix(DateTime(2026, 6, 1, 20, 0)), 'Selamat malam');
      expect(resolveTimeGreetingPrefix(DateTime(2026, 6, 1, 2, 0)), 'Selamat malam');
    });

    testWidgets(
      'Skenario 1 — Akun Baru (freshRegister) menjalankan tutorial 6 langkah otomatis, memindahkan 4 tab (Beranda -> Bandingkan -> Simulasi -> Profil), mendukung Kembali, kembali ke Beranda, dan menandai hasSeenTutorialForUser',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final AppUserModel newUser = _makeUser(
          uid: 'uid_fresh_10c',
          nama: 'Bagas Wijaya',
        );

        final ({AuthProvider auth, SettingsProvider settings}) ctx =
            await pumpMainNavigation(
          tester,
          user: newUser,
          entryReason: AuthEntryReason.freshRegister,
          settle: true,
        );

        int activeTab() =>
            tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

        expect(find.byType(InteractiveTutorialOverlay), findsOneWidget);
        expect(find.byType(WelcomeGreetingBanner), findsNothing);
        expect(ctx.settings.hasSeenTutorialForUser(newUser.uid), isFalse);

        // Langkah 1/6 — Tab Beranda (0)
        expect(find.text('1/6'), findsOneWidget);
        expect(find.text('Cari & Filter 15 Kab/Kota'), findsOneWidget);
        expect(find.byKey(const Key('tutorial_back_button')), findsNothing);
        expect(activeTab(), 0);

        // Langkah 2/6 — Tab Beranda (0)
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('2/6'), findsOneWidget);
        expect(find.text('Peta & Radius Jarak'), findsOneWidget);
        expect(find.byKey(const Key('tutorial_back_button')), findsOneWidget);
        expect(activeTab(), 0);

        // Langkah 3/6 — Tab Beranda (0)
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('3/6'), findsOneWidget);
        expect(find.text('Tekan Tahan untuk Menu Cepat'), findsOneWidget);
        expect(activeTab(), 0);

        // Langkah 4/6 — Tab Bandingkan (1) otomatis aktif
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('4/6'), findsOneWidget);
        expect(find.text('Bandingkan & Cek Peluang'), findsOneWidget);
        expect(activeTab(), 1);

        // Uji tombol Kembali -> mundur ke Langkah 3/6 & Tab Beranda (0)
        await tester.tap(find.byKey(const Key('tutorial_back_button')));
        await tester.pumpAndSettle();
        expect(find.text('3/6'), findsOneWidget);
        expect(activeTab(), 0);

        // Maju kembali ke Langkah 4/6 (Bandingkan)
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(activeTab(), 1);

        // Langkah 5/6 — Tab Simulasi (2) otomatis aktif
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('5/6'), findsOneWidget);
        expect(find.text('Latihan Daftar & Cek Berkas'), findsOneWidget);
        expect(activeTab(), 2);

        // Langkah 6/6 — Tab Profil (3) otomatis aktif
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('6/6'), findsOneWidget);
        expect(find.text('Profil, Level Lencana & Pengaturan'), findsOneWidget);
        expect(find.text('Mulai Jelajah'), findsOneWidget);
        expect(activeTab(), 3);
        expect(tester.takeException(), isNull);

        // Selesai -> kembali ke Tab Beranda (0) & tandai sudah dilihat
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveTutorialOverlay), findsNothing);
        expect(activeTab(), 0);
        expect(ctx.settings.hasSeenTutorialForUser(newUser.uid), isTrue);
      },
    );

    testWidgets(
      'Skenario 2 — Akun Lama Login Ulang (returningLogin) menampilkan sapaan Selamat datang kembali tanpa auto-tutorial & tombol Panduan membuka tur 6 langkah',
      (WidgetTester tester) async {
        final AppUserModel returningUser = _makeUser(
          uid: 'uid_returning_10c',
          nama: 'Siti Aminah',
        );

        await pumpMainNavigation(
          tester,
          user: returningUser,
          entryReason: AuthEntryReason.returningLogin,
          settle: false,
        );

        expect(find.byType(InteractiveTutorialOverlay), findsNothing);
        expect(find.byType(WelcomeGreetingBanner), findsOneWidget);
        expect(
          find.text('Halo, selamat datang kembali, Siti Aminah!'),
          findsOneWidget,
        );
        expect(
          find.text('Senang melihatmu lagi di Ayo Sekolah.'),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('welcome_greeting_guide_button')),
          findsOneWidget,
        );

        // Ketuk tombol Panduan -> menutup sapaan & memulai tutorial 6 langkah
        await tester.tap(
          find.byKey(const Key('welcome_greeting_guide_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(WelcomeGreetingBanner), findsNothing);
        expect(find.byType(InteractiveTutorialOverlay), findsOneWidget);
        expect(find.text('1/6'), findsOneWidget);

        // Lewati -> bersih
        await tester.tap(find.byKey(const Key('tutorial_skip_button')));
        await tester.pumpAndSettle();
        expect(find.byType(InteractiveTutorialOverlay), findsNothing);
      },
    );

    testWidgets(
      'Skenario 3 — Buka Aplikasi (appLaunch) menampilkan sapaan sesuai jam lokal & untuk Tamu tanpa meninggalkan pending timer saat dispose awal',
      (WidgetTester tester) async {
        final SettingsProvider settings = SettingsProvider(
          initialSeenTutorialUids: const <String>['uid_existing_10c'],
        );
        await settings.initialize();
        addTearDown(settings.dispose);

        final AppUserModel existingUser = _makeUser(
          uid: 'uid_existing_10c',
          nama: 'Ahmad Fauzi',
        );

        // Pagi (08:00)
        await pumpMainNavigation(
          tester,
          user: existingUser,
          entryReason: AuthEntryReason.appLaunch,
          settingsProvider: settings,
          nowProvider: () => DateTime(2026, 6, 1, 8, 0),
          settle: false,
        );
        expect(find.byType(InteractiveTutorialOverlay), findsNothing);
        expect(find.byType(WelcomeGreetingBanner), findsOneWidget);
        expect(find.text('Selamat pagi, Ahmad Fauzi!'), findsOneWidget);
        expect(
          find.text('Yuk, temukan sekolah terbaik untukmu hari ini.'),
          findsOneWidget,
        );

        // Dispose lebih awal saat banner masih tampil -> harus bebas pending timer!
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        expect(find.byType(WelcomeGreetingBanner), findsNothing);

        // Mode Tamu -> "Selamat datang di Ayo Sekolah!" lalu auto-dismiss via pumpAndSettle
        final AppUserModel guestUser = _makeUser(
          uid: 'uid_guest_10c',
          nama: 'Tamu',
          email: '',
          role: AppUserModel.roleTamu,
        );
        await pumpMainNavigation(
          tester,
          user: guestUser,
          entryReason: AuthEntryReason.appLaunch,
          settingsProvider: settings,
          nowProvider: () => DateTime(2026, 6, 1, 20, 30),
          settle: false,
        );
        expect(find.text('Selamat datang di Ayo Sekolah!'), findsOneWidget);
        expect(
          find.text('Yuk, temukan sekolah terbaik untukmu hari ini.'),
          findsOneWidget,
        );
        await tester.pumpAndSettle();
        expect(find.byType(WelcomeGreetingBanner), findsNothing);
      },
    );
  });

  group('Batch 10C — Konsistensi Versi Final v2.3.0+6', () {
    const String expectedLabel =
        'Versi 2.3.0 (Rilis Final UAS • Provinsi Lampung)';

    test('pubspec.yaml & konstanta versi menggunakan 2.3.0+6', () {
      final String pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: 2.3.0+6'));
      expect(kSettingsAppVersionLabel, expectedLabel);
    });

    testWidgets(
      'DeveloperAboutScreen menampilkan badge v2.3.0 dan footer versi final',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const DeveloperAboutScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('v2.3.0'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text(expectedLabel),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(expectedLabel), findsOneWidget);
      },
    );
  });
}
