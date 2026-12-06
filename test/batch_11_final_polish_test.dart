import 'dart:async';
import 'dart:io';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/models/school_review_model.dart';
import 'package:ayo_sekolah/data/seed/lampung_schools_data.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/review_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/compare_advisor_screen.dart';
import 'package:ayo_sekolah/presentation/screens/developer_about_screen.dart';
import 'package:ayo_sekolah/presentation/screens/home_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_screen.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/screens/settings_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/premium_icon_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/school_card.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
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
      pesan: 'GPS nonaktif pada pengujian Batch 11.',
    );
  }
}

class _OnlineConnectivityService extends ConnectivityService {
  final StreamController<List<ConnectivityResult>> _controller =
      StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _controller.stream;

  @override
  Future<bool> hasInternetConnection() async => true;

  Future<void> dispose() => _controller.close();
}

void _setPhoneViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

AppUserModel _sampleStudentUser({List<String> bookmarks = const <String>[]}) {
  return AppUserModel(
    uid: 'student_v231',
    nama: 'Nadia Putri',
    email: 'nadia@example.com',
    role: AppUserModel.roleSiswa,
    bookmarks: bookmarks,
    nisn: '0081234567',
    jenjangTujuan: 'SMA',
    nilaiRapor: 90.5,
    homeLat: -5.4292,
    homeLng: 105.2610,
    homeLabel: 'Rumah Kedaton',
    createdAt: DateTime(2026, 1, 10),
  );
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Batch 11 — Design System 90/10, Tipografi, & Versi v2.3.1+7', () {
    test('AppTheme menerapkan palet 90/10 Light & Dark, elevation 0, tight tracking, & transisi horizontal', () {
      final ThemeData light = AppTheme.lightTheme;
      final ThemeData dark = AppTheme.darkTheme;

      // Light Mode 90/10
      expect(light.scaffoldBackgroundColor, const Color(0xFFF7F8FA));
      expect(light.cardColor, const Color(0xFFFFFFFF));
      expect(light.dividerColor, const Color(0xFFE6E8EC));
      expect(light.colorScheme.primary, const Color(0xFF065F46));
      expect(AppTheme.primaryEmeraldAccent, const Color(0xFF059669));
      expect(AppTheme.textPrimary, const Color(0xFF0F172A));
      expect(AppTheme.textSecondary, const Color(0xFF64748B));
      expect(light.cardTheme.elevation, 0);

      // Dark Mode 90/10
      expect(dark.scaffoldBackgroundColor, const Color(0xFF0A0E17));
      expect(dark.cardColor, const Color(0xFF131A26));
      expect(AppTheme.darkSurfaceElevated, const Color(0xFF1B2434));
      expect(dark.dividerColor, const Color(0xFF232E42));
      expect(dark.colorScheme.primary, const Color(0xFF10B981));
      expect(AppTheme.darkTextPrimary, const Color(0xFFF8FAFC));
      expect(AppTheme.darkTextSecondary, const Color(0xFF94A3B8));
      expect(dark.cardTheme.elevation, 0);

      // Tight editorial letter spacing (-0.4 s.d. -0.6)
      expect(light.textTheme.headlineSmall?.letterSpacing, inInclusiveRange(-0.6, -0.4));
      expect(light.textTheme.titleLarge?.letterSpacing, inInclusiveRange(-0.6, -0.4));
      expect(light.textTheme.titleMedium?.letterSpacing, inInclusiveRange(-0.6, -0.4));
      expect(AppTheme.tabularFigures, contains(const FontFeature.tabularFigures()));

      // Transisi horizontal flagship (identik Android & iOS)
      expect(
        light.pageTransitionsTheme.builders[TargetPlatform.android],
        same(light.pageTransitionsTheme.builders[TargetPlatform.iOS]),
      );
      expect(
        dark.pageTransitionsTheme.builders[TargetPlatform.android],
        same(dark.pageTransitionsTheme.builders[TargetPlatform.iOS]),
      );

      // Bottom bar ramping tanpa kapsul tebal
      expect(light.navigationBarTheme.indicatorColor, Colors.transparent);
      expect(dark.navigationBarTheme.indicatorColor, Colors.transparent);
      expect(light.navigationBarTheme.elevation, 0);
    });

    test('pubspec.yaml & konstanta versi menggunakan 2.3.1+7', () {
      final String pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: 2.3.1+7'));
      expect(
        kSettingsAppVersionLabel,
        'Versi 2.3.1 (Rilis Final UAS • Provinsi Lampung)',
      );
    });

    testWidgets('DeveloperAboutScreen menampilkan badge v2.3.1 & footer resmi', (
      WidgetTester tester,
    ) async {
      _setPhoneViewport(tester);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DeveloperAboutScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('v2.3.1'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const Key('developer_about_version_footer')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Versi 2.3.1 (Rilis Final UAS • Provinsi Lampung)'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('PremiumIconBadge tampil soft-tinted datar tanpa gradien & drop shadow', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Center(
              child: PremiumIconBadge.emerald(icon: Icons.settings_rounded),
            ),
          ),
        ),
      );
      final Container container = tester.widget<Container>(
        find.descendant(
          of: find.byType(PremiumIconBadge),
          matching: find.byType(Container),
        ),
      );
      final BoxDecoration decoration = container.decoration! as BoxDecoration;
      expect(decoration.gradient, isNull);
      expect(decoration.boxShadow, isNull);
      expect(decoration.color, isNotNull);
      expect(decoration.color!.a, inInclusiveRange(0.09, 0.16));
    });
  });

  group('Batch 11 — Fluid Motion & Sliding Toggle Tanpa Pending Timer', () {
    testWidgets('FluidAnimatedNumber menganimasikan angka tabular & bersih saat dispose awal', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Column(
              children: <Widget>[
                FluidAnimatedNumber(
                  textKey: Key('num_percent'),
                  value: 86,
                  suffix: '%',
                ),
                FluidAnimatedNumber(
                  textKey: Key('num_rating'),
                  value: 4.8,
                  fractionDigits: 1,
                ),
              ],
            ),
          ),
        ),
      );

      // Frame awal berada di 0 sebelum settle
      expect(find.text('0%'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('86%'), findsOneWidget);
      expect(find.text('4.8'), findsOneWidget);

      final Text percentText = tester.widget<Text>(
        find.byKey(const Key('num_percent')),
      );
      expect(
        percentText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      // Update nilai lalu dispose di tengah animasi (pastikan 0 pending timers)
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: FluidAnimatedNumber(
              textKey: Key('num_percent'),
              value: 94,
              suffix: '%',
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });

    testWidgets('FluidProgressBar mengisi lebar halus (solid & gradient) tanpa pending timer', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: Column(
                children: <Widget>[
                  FluidProgressBar(
                    key: Key('bar_solid'),
                    value: 0.72,
                    color: AppTheme.primaryEmeraldAccent,
                    semanticsLabel: 'Kuota Zonasi',
                  ),
                  SizedBox(height: 12),
                  FluidProgressBar(
                    key: Key('bar_gradient'),
                    value: 1.4,
                    gradient: LinearGradient(
                      colors: <Color>[Color(0xFF059669), Color(0xFF10B981)],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 150));
      await tester.pumpAndSettle();

      final FractionallySizedBox solidFill = tester.widget<FractionallySizedBox>(
        find.descendant(
          of: find.byKey(const Key('bar_solid')),
          matching: find.byType(FractionallySizedBox),
        ),
      );
      expect(solidFill.widthFactor, closeTo(0.72, 0.001));

      final FractionallySizedBox gradFill = tester.widget<FractionallySizedBox>(
        find.descendant(
          of: find.byKey(const Key('bar_gradient')),
          matching: find.byType(FractionallySizedBox),
        ),
      );
      expect(gradFill.widthFactor, 1.0);

      // Dispose cepat tanpa sisa timer
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });

    testWidgets('TactileScaleTap menggunakan skala 0.975, tekan 100ms, lepas 180ms easeOutBack', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: const Scaffold(
            body: Center(
              child: TactileScaleTap(
                child: SizedBox(
                  key: Key('tactile_box'),
                  width: 120,
                  height: 48,
                ),
              ),
            ),
          ),
        ),
      );

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('tactile_box'))),
      );
      await tester.pump();
      AnimatedScale animatedScale = tester.widget<AnimatedScale>(
        find.byType(AnimatedScale),
      );
      expect(animatedScale.scale, 0.975);
      expect(animatedScale.duration, const Duration(milliseconds: 100));

      await gesture.up();
      await tester.pump();
      animatedScale = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
      expect(animatedScale.scale, 1.0);
      expect(animatedScale.duration, const Duration(milliseconds: 180));
      expect(animatedScale.curve, Curves.easeOutBack);

      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('Sliding segmented toggle Daftar/Peta meluncur halus via AnimatedAlign tanpa pending timer', (
      WidgetTester tester,
    ) async {
      _setPhoneViewport(tester);
      final _OnlineConnectivityService connectivity = _OnlineConnectivityService();
      final ConnectivityProvider connectivityProvider = ConnectivityProvider(
        connectivityService: connectivity,
      );
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: FirestoreService(forceLocalFallback: true),
        locationService: const _DisabledLocationService(),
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
            ChangeNotifierProvider<SchoolProvider>.value(value: schoolProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const HomeScreen(enableNetworkTiles: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Finder alignFinder = find.descendant(
        of: find.byKey(const Key('home_view_mode_toggle')),
        matching: find.byType(AnimatedAlign),
      );
      expect(alignFinder, findsOneWidget);
      expect(
        tester.widget<AnimatedAlign>(alignFinder).alignment,
        Alignment.centerLeft,
      );
      expect(
        tester.widget<AnimatedAlign>(alignFinder).duration,
        const Duration(milliseconds: 240),
      );
      expect(
        tester.widget<AnimatedAlign>(alignFinder).curve,
        Curves.easeOutCubic,
      );

      // Geser ke Peta
      await tester.tap(find.byKey(const Key('home_view_mode_map')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<AnimatedAlign>(alignFinder).alignment,
        Alignment.centerRight,
      );
      expect(find.byKey(const Key('home_zonasi_map')), findsOneWidget);

      // Geser balik ke Daftar lalu dispose di tengah transisi
      await tester.tap(find.byKey(const Key('home_view_mode_list')));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    });
  });

  group('Batch 11 — Zero Overflow 360x800 (Light & Dark Mode)', () {
    for (final ThemeMode mode in const <ThemeMode>[
      ThemeMode.light,
      ThemeMode.dark,
    ]) {
      final String modeName = mode == ThemeMode.light ? 'Light' : 'Dark';

      testWidgets('HomeScreen & SchoolCard editorial ($modeName Mode, 360x800)', (
        WidgetTester tester,
      ) async {
        _setPhoneViewport(tester);
        final FirestoreService firestore = FirestoreService(
          forceLocalFallback: true,
        );
        final SchoolModel firstSchool = lampungSchoolsData.first;
        await firestore.saveReview(
          SchoolReviewModel(
            idReview: '${firstSchool.idSchool}_u1',
            idSchool: firstSchool.idSchool,
            userId: 'u1',
            authorName: 'Rina',
            authorRole: AppUserModel.roleOrangTua,
            reviewerStatus: 'Orang Tua Siswa',
            authorLevel: 2,
            authorBadgeTitle: 'Pencari Cermat',
            rating: 5,
            komentar: 'Sekolah sangat bersih dan rapi.',
            createdAt: DateTime(2026, 2, 1),
            updatedAt: DateTime(2026, 2, 1),
          ),
        );

        final _OnlineConnectivityService connectivity =
            _OnlineConnectivityService();
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivity,
        );
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestore,
          locationService: const _DisabledLocationService(),
        );
        final ReviewProvider reviewProvider = ReviewProvider(
          firestoreService: firestore,
        );
        addTearDown(() async {
          reviewProvider.dispose();
          schoolProvider.dispose();
          connectivityProvider.dispose();
          await connectivity.dispose();
        });
        await connectivityProvider.initialize();
        await schoolProvider.loadSchools();
        await reviewProvider.loadReviews();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<ConnectivityProvider>.value(
                value: connectivityProvider,
              ),
              ChangeNotifierProvider<SchoolProvider>.value(
                value: schoolProvider,
              ),
              ChangeNotifierProvider<ReviewProvider>.value(
                value: reviewProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: const HomeScreen(enableNetworkTiles: false),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Header menyatu dengan scaffoldBackgroundColor
        final AppBar appBar = tester.widget<AppBar>(find.byType(AppBar));
        final Color expectedCanvas = mode == ThemeMode.light
            ? AppTheme.surfaceBackground
            : AppTheme.darkScaffoldBackground;
        expect(appBar.backgroundColor, expectedCanvas);

        // Kartu editorial memakai AspectRatio 16:10 & 1 frosted ZonasiBadge
        final Finder firstCard = find.byType(SchoolCard).first;
        final AspectRatio ratioWidget = tester.widget<AspectRatio>(
          find.descendant(
            of: firstCard,
            matching: find.byType(AspectRatio),
          ),
        );
        expect(ratioWidget.aspectRatio, closeTo(16 / 10, 0.001));
        final ZonasiBadge badge = tester.widget<ZonasiBadge>(
          find.descendant(of: firstCard, matching: find.byType(ZonasiBadge)),
        );
        expect(badge.frosted, isTrue);
        expect(badge.showDistance, isFalse);
        expect(tester.takeException(), isNull);
      });

      testWidgets('SchoolDetailScreen parallax + tab Kuota & Ulasan ($modeName Mode, 360x800)', (
        WidgetTester tester,
      ) async {
        _setPhoneViewport(tester);
        final FirestoreService firestore = FirestoreService(
          forceLocalFallback: true,
        );
        final SchoolModel school = lampungSchoolsData.first;
        await firestore.saveReview(
          SchoolReviewModel(
            idReview: '${school.idSchool}_u2',
            idSchool: school.idSchool,
            userId: 'u2',
            authorName: 'Budi',
            authorRole: AppUserModel.roleOrangTua,
            reviewerStatus: 'Orang Tua Siswa',
            authorLevel: 3,
            authorBadgeTitle: 'Pejuang PPDB',
            rating: 4,
            komentar: 'Lingkungan belajar nyaman dan guru ramah.',
            createdAt: DateTime(2026, 2, 1),
            updatedAt: DateTime(2026, 2, 1),
          ),
        );
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestore,
          locationService: const _DisabledLocationService(),
        );
        final ReviewProvider reviewProvider = ReviewProvider(
          firestoreService: firestore,
        );
        addTearDown(() {
          reviewProvider.dispose();
          schoolProvider.dispose();
        });
        await schoolProvider.loadSchools();
        await reviewProvider.loadReviews();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SchoolProvider>.value(
                value: schoolProvider,
              ),
              ChangeNotifierProvider<ReviewProvider>.value(
                value: reviewProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: SchoolDetailScreen(
                school: school,
                enableNetworkTiles: false,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final SliverAppBar sliverAppBar = tester.widget<SliverAppBar>(
          find.byType(SliverAppBar),
        );
        expect(sliverAppBar.stretch, isTrue);
        final FlexibleSpaceBar flexibleSpace = tester.widget<FlexibleSpaceBar>(
          find.byType(FlexibleSpaceBar),
        );
        expect(flexibleSpace.collapseMode, CollapseMode.parallax);
        expect(
          flexibleSpace.stretchModes,
          contains(StretchMode.zoomBackground),
        );

        // Buka Tab Kuota -> cek FluidProgressBar & FluidAnimatedNumber
        await tester.tap(find.byKey(const Key('detail_tab_kuota')));
        await tester.pumpAndSettle();
        expect(find.byType(FluidProgressBar), findsNWidgets(4));
        expect(find.byType(FluidAnimatedNumber), findsAtLeastNWidgets(4));

        // Buka Tab Ulasan -> cek distribusi 5 bar FluidProgressBar
        await tester.tap(find.byKey(const Key('detail_tab_ulasan')));
        await tester.pumpAndSettle();
        expect(find.byType(FluidProgressBar), findsNWidgets(5));
        expect(
          tester
              .widget<Text>(find.byKey(const Key('school_review_average_text')))
              .data,
          '4.0',
        );
        expect(tester.takeException(), isNull);
      });

      testWidgets('CompareAdvisorScreen fluid bars & numbers ($modeName Mode, 360x800)', (
        WidgetTester tester,
      ) async {
        _setPhoneViewport(tester);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: FirestoreService(forceLocalFallback: true),
          locationService: const _DisabledLocationService(),
        );
        addTearDown(schoolProvider.dispose);
        await schoolProvider.loadSchools();
        schoolProvider.toggleCompareSchool(lampungSchoolsData[0]);
        schoolProvider.toggleCompareSchool(lampungSchoolsData[1]);

        await tester.pumpWidget(
          ChangeNotifierProvider<SchoolProvider>.value(
            value: schoolProvider,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: const CompareAdvisorScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(
            Key('advisor_pathway_tile_${lampungSchoolsData[0].idSchool}_Zonasi'),
          ),
          260,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.byType(FluidProgressBar), findsAtLeastNWidgets(4));
        expect(find.byType(FluidAnimatedNumber), findsAtLeastNWidgets(1));
        expect(tester.takeException(), isNull);
      });

      testWidgets('ProfileScreen & SettingsScreen render bersih ($modeName Mode, 360x800)', (
        WidgetTester tester,
      ) async {
        _setPhoneViewport(tester);
        final FirestoreService firestore = FirestoreService(
          forceLocalFallback: true,
        );
        final AppUserModel user = _sampleStudentUser(
          bookmarks: <String>[lampungSchoolsData.first.idSchool],
        );
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: user,
        );
        final AuthProvider authProvider = AuthProvider(
          authService: authService,
        );
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestore,
          locationService: const _DisabledLocationService(),
        );
        final SandboxProvider sandboxProvider = SandboxProvider(
          firestoreService: firestore,
        );
        final ReviewProvider reviewProvider = ReviewProvider(
          firestoreService: firestore,
        );
        final SettingsProvider settingsProvider = SettingsProvider();
        addTearDown(() {
          settingsProvider.dispose();
          reviewProvider.dispose();
          sandboxProvider.dispose();
          schoolProvider.dispose();
          authProvider.dispose();
          authService.dispose();
        });
        await settingsProvider.initialize();
        await schoolProvider.loadSchools();

        // 1. ProfileScreen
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
              ChangeNotifierProvider<ReviewProvider>.value(
                value: reviewProvider,
              ),
              ChangeNotifierProvider<SettingsProvider>.value(
                value: settingsProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: const ProfileScreen(enableNetworkTiles: false),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('profile_level_progress_card')), findsOneWidget);
        expect(find.byType(FluidProgressBar), findsOneWidget);
        expect(find.byType(FluidAnimatedNumber), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 2. SettingsScreen
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
              ChangeNotifierProvider<SettingsProvider>.value(
                value: settingsProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: const SettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.byKey(const Key('settings_version_tile')),
          300,
          scrollable: find.byType(Scrollable).first,
        );
        expect(
          find.text('Versi 2.3.1 (Rilis Final UAS • Provinsi Lampung)'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });
}
