import 'dart:io';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/compare_advisor_screen.dart';
import 'package:ayo_sekolah/presentation/screens/developer_about_screen.dart';
import 'package:ayo_sekolah/presentation/screens/main_navigation_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_screen.dart';
import 'package:ayo_sekolah/presentation/screens/settings_screen.dart';
import 'package:ayo_sekolah/presentation/screens/tracking_sandbox_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/interactive_tutorial_overlay.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeOnlineConnectivityService extends ConnectivityService {
  _FakeOnlineConnectivityService() : super();

  @override
  Future<bool> hasInternetConnection() async => true;

  @override
  Stream<bool> get onStatusChanged => const Stream<bool>.empty();
}

class _DisabledLocationService extends LocationService {
  const _DisabledLocationService();

  @override
  Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return const LocationResult(
      status: LocationStatus.serviceDisabled,
      pesan: 'GPS nonaktif pada pengujian Batch 9C.',
    );
  }
}

AppUserModel _buildUser(String uid, String nama) {
  return AppUserModel(
    uid: uid,
    nama: nama,
    email: '$uid@example.com',
    role: AppUserModel.roleOrangTua,
    createdAt: DateTime(2026, 1, 1),
  );
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Batch 9C — SettingsProvider Tutorial Per-Akun (uid)', () {
    test(
      'melacak status tutorial terpisah per uid, persist di SharedPreferences, serta mendukung reset & replay',
      () async {
        final SettingsProvider provider = SettingsProvider();
        await provider.initialize();
        addTearDown(provider.dispose);

        // Akun baru A & B belum melihat tutorial; uid kosong dianggap selesai.
        expect(provider.hasSeenTutorialForUser('uid_akun_a'), isFalse);
        expect(provider.hasSeenTutorialForUser('uid_akun_b'), isFalse);
        expect(provider.hasSeenTutorialForUser('   '), isTrue);

        // Tandai akun A sudah melihat -> akun B tetap false.
        await provider.markTutorialSeenForUser('uid_akun_a');
        expect(provider.hasSeenTutorialForUser('uid_akun_a'), isTrue);
        expect(provider.hasSeenTutorialForUser('uid_akun_b'), isFalse);

        // Verifikasi persistensi pada instance baru SharedPreferences.
        final SettingsProvider reloaded = SettingsProvider();
        await reloaded.initialize();
        addTearDown(reloaded.dispose);
        expect(reloaded.hasSeenTutorialForUser('uid_akun_a'), isTrue);
        expect(reloaded.hasSeenTutorialForUser('uid_akun_b'), isFalse);

        // Reset akun A -> kembali false dan tersimpan ke disk.
        await reloaded.resetTutorialForUser('uid_akun_a');
        expect(reloaded.hasSeenTutorialForUser('uid_akun_a'), isFalse);

        final SettingsProvider afterReset = SettingsProvider();
        await afterReset.initialize();
        addTearDown(afterReset.dispose);
        expect(afterReset.hasSeenTutorialForUser('uid_akun_a'), isFalse);

        // Flag replay satu kali pakai.
        expect(provider.requestReplayTutorial, isFalse);
        int notifyCount = 0;
        provider.addListener(() => notifyCount += 1);
        provider.triggerReplayTutorial();
        expect(provider.requestReplayTutorial, isTrue);
        expect(notifyCount, 1);

        provider.consumeReplayTutorialRequest();
        expect(provider.requestReplayTutorial, isFalse);
        expect(notifyCount, 2);
      },
    );
  });

  group('Batch 9C — InteractiveTutorialOverlay (4 Langkah, Lewati & Selesai)', () {
    testWidgets(
      'menavigasi 4 langkah berurutan hingga Selesai dengan target GlobalKey nyata & fallback terpusat',
      (WidgetTester tester) async {
        final GlobalKey searchKey = GlobalKey();
        final GlobalKey toggleKey = GlobalKey();
        bool completed = false;
        bool dismissed = false;

        final List<TutorialStepData> steps = buildDefaultAppTutorialSteps(
          searchFilterKey: searchKey,
          viewModeToggleKey: toggleKey,
          // Langkah 3 s.d. 6 sengaja null untuk menguji fallback kartu terpusat.
          firstSchoolCardKey: null,
          compareTabKey: null,
          sandboxTabKey: null,
          profileTabKey: null,
        );
        expect(steps.length, 6);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Column(
                    children: <Widget>[
                      const SizedBox(height: 40),
                      Container(
                        key: searchKey,
                        width: 280,
                        height: 48,
                        color: Colors.teal,
                      ),
                      const SizedBox(height: 16),
                      Container(
                        key: toggleKey,
                        width: 140,
                        height: 44,
                        color: Colors.green,
                      ),
                    ],
                  ),
                  InteractiveTutorialOverlay(
                    steps: steps,
                    onComplete: () => completed = true,
                    onDismissed: () => dismissed = true,
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Langkah 1/6
        expect(find.text('1/6'), findsOneWidget);
        expect(find.text('Cari & Filter 15 Kab/Kota'), findsOneWidget);
        expect(find.text('Lanjut'), findsOneWidget);
        expect(find.text('Lewati'), findsOneWidget);

        // Langkah 2/6
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('2/6'), findsOneWidget);
        expect(find.text('Peta & Radius Jarak'), findsOneWidget);

        // Langkah 3/6 (fallback terpusat)
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('3/6'), findsOneWidget);
        expect(find.text('Tekan Tahan untuk Menu Cepat'), findsOneWidget);
        expect(
          find.byKey(const Key('tutorial_centered_fallback')),
          findsOneWidget,
        );

        // Langkah 4/6
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('4/6'), findsOneWidget);
        expect(find.text('Bandingkan & Cek Peluang'), findsOneWidget);

        // Langkah 5/6
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('5/6'), findsOneWidget);
        expect(find.text('Latihan Daftar & Cek Berkas'), findsOneWidget);

        // Langkah 6/6
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(find.text('6/6'), findsOneWidget);
        expect(find.text('Profil, Level Lencana & Pengaturan'), findsOneWidget);
        expect(find.text('Mulai Jelajah'), findsOneWidget);

        // Tekan Mulai Jelajah
        await tester.tap(find.byKey(const Key('tutorial_next_button')));
        await tester.pumpAndSettle();
        expect(completed, isTrue);
        expect(dismissed, isTrue);
      },
    );

    testWidgets('tombol Lewati langsung memicu onSkip & menutup overlay bersih', (
      WidgetTester tester,
    ) async {
      bool skipped = false;
      bool dismissed = false;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: InteractiveTutorialOverlay(
              steps: buildDefaultAppTutorialSteps(),
              onSkip: () => skipped = true,
              onDismissed: () => dismissed = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('tutorial_skip_button')));
      await tester.pumpAndSettle();
      expect(skipped, isTrue);
      expect(dismissed, isTrue);
    });
  });

  group('Batch 9C — Auto-Tutorial Per-Akun & Tombol Ulangi di Profil/Pengaturan', () {
    Future<void> pumpMainNav(
      WidgetTester tester, {
      required AppUserModel user,
      required SettingsProvider settingsProvider,
      bool enableAutoTutorial = true,
      AuthEntryReason entryReason = AuthEntryReason.freshRegister,
    }) async {
      final _FakeOnlineConnectivityService connectivityService =
          _FakeOnlineConnectivityService();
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

      addTearDown(() {
        connectivityProvider.dispose();
        authProvider.dispose();
        authService.dispose();
        schoolProvider.dispose();
        sandboxProvider.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(
              value: settingsProvider,
            ),
            Provider<ConnectivityService>.value(value: connectivityService),
            ChangeNotifierProvider<ConnectivityProvider>.value(
              value: connectivityProvider,
            ),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<SchoolProvider>.value(value: schoolProvider),
            ChangeNotifierProvider<SandboxProvider>.value(
              value: sandboxProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            home: MainNavigationScreen(
              key: ValueKey<String>('main_nav_${user.uid}_$enableAutoTutorial'),
              enableAutoTutorial: enableAutoTutorial,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'otomatis tampil 1x untuk akun A, tidak tampil lagi saat login ulang akun A, tetap tampil untuk akun B, dan dapat diulang dari Profil & Pengaturan',
      (WidgetTester tester) async {
        final SettingsProvider settings = SettingsProvider();
        await settings.initialize();
        addTearDown(settings.dispose);

        final AppUserModel userA = _buildUser('uid_a', 'Budi Santoso');
        final AppUserModel userB = _buildUser('uid_b', 'Siti Rahma');

        // 1. Login pertama akun A -> tutorial muncul otomatis 1x
        await pumpMainNav(tester, user: userA, settingsProvider: settings);
        expect(
          find.byKey(const Key('interactive_tutorial_overlay')),
          findsOneWidget,
        );
        expect(find.text('1/6'), findsOneWidget);

        // Lewati -> ditandai sudah dilihat untuk akun A
        await tester.tap(find.byKey(const Key('tutorial_skip_button')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('interactive_tutorial_overlay')),
          findsNothing,
        );
        expect(settings.hasSeenTutorialForUser(userA.uid), isTrue);

        // 2. Mount ulang dengan akun A -> TIDAK muncul lagi
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await pumpMainNav(tester, user: userA, settingsProvider: settings);
        expect(
          find.byKey(const Key('interactive_tutorial_overlay')),
          findsNothing,
        );

        // 3. Tekan "Ulangi Tutorial Aplikasi" di Profil -> kembali ke Beranda & tur tampil
        final Finder navBar = find.byType(NavigationBar);
        await tester.tap(
          find.descendant(of: navBar, matching: find.text('Profil')),
        );
        await tester.pumpAndSettle();

        final Finder profileReplayTile =
            find.byKey(const Key('profile_replay_tutorial_tile'));
        await tester.ensureVisible(profileReplayTile);
        await tester.pumpAndSettle();
        expect(find.text('Ulangi Tutorial Aplikasi'), findsOneWidget);
        await tester.tap(profileReplayTile);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('interactive_tutorial_overlay')),
          findsOneWidget,
        );
        expect(find.text('1/6'), findsOneWidget);

        // Tutup overlay
        await tester.tap(find.byKey(const Key('tutorial_skip_button')));
        await tester.pumpAndSettle();

        // 4. Buka Profil -> Pengaturan -> "Ulangi Tutorial Aplikasi" -> kembali ke Beranda & tur tampil
        await tester.tap(
          find.descendant(of: navBar, matching: find.text('Profil')),
        );
        await tester.pumpAndSettle();
        final Finder settingsMenuTile =
            find.byKey(const Key('profile_settings_menu_tile'));
        await tester.ensureVisible(settingsMenuTile);
        await tester.pumpAndSettle();
        await tester.tap(settingsMenuTile);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('settings_screen')), findsOneWidget);

        final Finder settingsReplayTile =
            find.byKey(const Key('settings_replay_tutorial_tile'));
        await tester.scrollUntilVisible(
          settingsReplayTile,
          240,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(settingsReplayTile);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('settings_screen')), findsNothing);
        expect(
          find.byKey(const Key('interactive_tutorial_overlay')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('tutorial_skip_button')));
        await tester.pumpAndSettle();

        // 5. Ganti akun B (baru) -> tutorial otomatis tampil 1x
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await pumpMainNav(tester, user: userB, settingsProvider: settings);
        expect(
          find.byKey(const Key('interactive_tutorial_overlay')),
          findsOneWidget,
        );
        expect(settings.hasSeenTutorialForUser(userB.uid), isFalse);
      },
    );
  });

  group('Batch 9C — Tombol Bantuan ? di CompareAdvisorScreen & TrackingSandboxScreen', () {
    testWidgets(
      'ikon ? pada CompareAdvisorScreen membuka bottom sheet 3 langkah ramah awam',
      (WidgetTester tester) async {
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
        );
        addTearDown(schoolProvider.dispose);

        await tester.pumpWidget(
          ChangeNotifierProvider<SchoolProvider>.value(
            value: schoolProvider,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const CompareAdvisorScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final Finder helpButton = find.byKey(const Key('compare_help_button'));
        expect(helpButton, findsOneWidget);
        expect(
          find.descendant(
            of: helpButton,
            matching: find.byIcon(Icons.help_outline_rounded),
          ),
          findsOneWidget,
        );

        await tester.tap(helpButton);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('compare_help_sheet')), findsOneWidget);
        expect(find.text('Cara Pakai Bandingkan & Peluang'), findsOneWidget);
        expect(find.text('Pilih sampai 2 sekolah'), findsOneWidget);
        expect(find.text('Masukkan nilai rapor'), findsOneWidget);
        expect(find.text('Lihat jalur paling cocok'), findsOneWidget);

        await tester.tap(find.byKey(const Key('quick_help_close_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('compare_help_sheet')), findsNothing);
      },
    );

    testWidgets(
      'ikon ? pada TrackingSandboxScreen membuka bottom sheet 3 langkah ramah awam',
      (WidgetTester tester) async {
        final FirestoreService firestore = FirestoreService(
          forceLocalFallback: true,
        );
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestore,
        );
        final SandboxProvider sandboxProvider = SandboxProvider(
          firestoreService: firestore,
        );
        addTearDown(() {
          schoolProvider.dispose();
          sandboxProvider.dispose();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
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

        final Finder helpButton = find.byKey(const Key('sandbox_help_button'));
        expect(helpButton, findsOneWidget);
        expect(
          find.descendant(
            of: helpButton,
            matching: find.byIcon(Icons.help_outline_rounded),
          ),
          findsOneWidget,
        );

        await tester.tap(helpButton);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('sandbox_help_sheet')), findsOneWidget);
        expect(find.text('Cara Pakai Simulasi Daftar'), findsOneWidget);
        expect(find.text('Buat draf latihan baru'), findsOneWidget);
        expect(find.text('Cek kelengkapan berkas'), findsOneWidget);
        expect(find.text('Daftar di portal resmi'), findsOneWidget);

        await tester.tap(find.byKey(const Key('quick_help_close_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sandbox_help_sheet')), findsNothing);
      },
    );
  });

  group('Batch 9C — Fluid Animations (TactileScaleTap, StaggeredFadeSlide, FluidIndexedStack)', () {
    testWidgets(
      'TactileScaleTap menskalakan 1.0 -> 0.975 saat ditekan dan meneruskan ketukan tanpa error',
      (WidgetTester tester) async {
        bool tapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: Center(
                child: TactileScaleTap(
                  child: FilledButton(
                    key: const Key('tactile_child_button'),
                    onPressed: () => tapped = true,
                    child: const Text('Tekan Saya'),
                  ),
                ),
              ),
            ),
          ),
        );

        AnimatedScale scaleWidget = tester.widget<AnimatedScale>(
          find.byType(AnimatedScale),
        );
        expect(scaleWidget.scale, 1.0);

        final TestGesture gesture = await tester.startGesture(
          tester.getCenter(find.byKey(const Key('tactile_child_button'))),
        );
        await tester.pump(const Duration(milliseconds: 40));
        scaleWidget = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
        expect(scaleWidget.scale, 0.975);

        await gesture.up();
        await tester.pumpAndSettle();
        scaleWidget = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
        expect(scaleWidget.scale, 1.0);
        expect(tapped, isTrue);
      },
    );

    testWidgets(
      'StaggeredFadeSlide merender item <= 5 dengan animasi, item >= 6 instan, dan bebas pending timer walau di-dispose awal',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: ListView.builder(
                itemCount: 8,
                itemBuilder: (BuildContext context, int index) {
                  return StaggeredFadeSlide(
                    index: index,
                    child: SizedBox(
                      height: 44,
                      child: Text('Item $index'),
                    ),
                  );
                },
              ),
            ),
          ),
        );

        // Dispose segera pada frame pertama untuk memastikan 0 pending timer.
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.text('Item 0'), findsOneWidget);
        expect(find.text('Item 6'), findsOneWidget);

        // Item ke-7 (index 6) melewati maxAnimatedItems (6) -> langsung render tanpa Opacity wrapper.
        final Finder item6 = find.text('Item 6');
        expect(
          find.ancestor(of: item6, matching: find.byType(Opacity)),
          findsNothing,
        );

        await tester.pumpAndSettle();
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      },
    );

    testWidgets('FluidIndexedStack menjaga state tab & bertransisi halus', (
      WidgetTester tester,
    ) async {
      int activeTab = 0;
      late StateSetter updateHost;

      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              updateHost = setState;
              return Scaffold(
                body: FluidIndexedStack(
                  index: activeTab,
                  children: const <Widget>[
                    Text('Tab Pertama'),
                    Text('Tab Kedua'),
                  ],
                ),
              );
            },
          ),
        ),
      );

      expect(find.text('Tab Pertama'), findsOneWidget);
      expect(find.text('Tab Kedua'), findsNothing);

      updateHost(() => activeTab = 1);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      expect(find.text('Tab Kedua'), findsOneWidget);
      expect(find.text('Tab Pertama'), findsNothing);
    });
  });

  group('Batch 9C — Konsistensi Versi Final v2.3.1+7', () {
    const String expectedVersionText =
        'Versi 2.3.1 (Rilis Final UAS • Provinsi Lampung)';

    test('pubspec.yaml memakai version: 2.3.1+7', () {
      final String content = File('pubspec.yaml').readAsStringSync();
      expect(content, contains('version: 2.3.1+7'));
      expect(kSettingsAppVersionLabel, expectedVersionText);
    });

    testWidgets(
      'ProfileScreen, SettingsScreen, dan DeveloperAboutScreen menampilkan teks versi final v2.3.1',
      (WidgetTester tester) async {
        final SettingsProvider settings = SettingsProvider();
        await settings.initialize();
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: _buildUser('uid_v22', 'Ayu Wulandari'),
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
        );
        addTearDown(() {
          settings.dispose();
          authProvider.dispose();
          authService.dispose();
          schoolProvider.dispose();
        });

        // 1. ProfileScreen
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SettingsProvider>.value(value: settings),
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
        await tester.scrollUntilVisible(
          find.byKey(const Key('profile_version_footer')),
          240,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(expectedVersionText), findsOneWidget);

        // 2. SettingsScreen
        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settings,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('settings_version_tile')),
          240,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(expectedVersionText), findsOneWidget);

        // 3. DeveloperAboutScreen
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const DeveloperAboutScreen(),
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byKey(const Key('developer_about_version_footer')),
          240,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text(expectedVersionText), findsOneWidget);
      },
    );
  });
}
