import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/onboarding_screen.dart';
import 'package:ayo_sekolah/presentation/screens/splash_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_logo_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/school_card_skeleton.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Batch 8B — AppLogoWidget', () {
    testWidgets(
      'merender logo resmi Ayo Sekolah dengan ukuran dan Semantics yang tepat',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: Center(child: AppLogoWidget(size: 80)),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('app_logo_widget')), findsOneWidget);
        expect(find.byType(Image), findsOneWidget);
        expect(find.bySemanticsLabel('Logo Ayo Sekolah'), findsOneWidget);

        final Size renderedSize = tester.getSize(
          find.byKey(const Key('app_logo_widget')),
        );
        expect(renderedSize.width, 80);
        expect(renderedSize.height, 80);
      },
    );

    testWidgets(
      'menampilkan fallback ikon sekolah saat aset logo tidak ditemukan',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: Center(
                child: AppLogoWidget(
                  size: 64,
                  assetPath: 'assets/images/tidak_ada_logo.png',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('app_logo_fallback')), findsOneWidget);
        expect(find.byIcon(Icons.school_rounded), findsOneWidget);
      },
    );
  });

  group('Batch 8B — SchoolCardSkeleton (Light & Dark Mode)', () {
    testWidgets(
      'merender SchoolCardSkeletonList pada Light Mode dengan warna shimmer terang',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: SingleChildScrollView(
                child: SchoolCardSkeletonList(count: 3),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const Key('school_card_skeleton_list')),
          findsOneWidget,
        );
        expect(find.byType(SchoolCardSkeleton), findsNWidgets(3));

        final Shimmer shimmer = tester.widget<Shimmer>(
          find.byType(Shimmer).first,
        );
        final LinearGradient gradient = shimmer.gradient as LinearGradient;
        expect(gradient.colors, contains(const Color(0xFFE2E8F0)));
        expect(gradient.colors, contains(const Color(0xFFF8FAFC)));
      },
    );

    testWidgets(
      'merender SchoolCardSkeleton pada Dark Mode dengan warna shimmer gelap',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: ThemeMode.dark,
            home: const Scaffold(
              body: SingleChildScrollView(child: SchoolCardSkeleton()),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('school_card_skeleton')), findsOneWidget);
        expect(
          Theme.of(
            tester.element(find.byKey(const Key('school_card_skeleton'))),
          ).brightness,
          Brightness.dark,
        );

        final Shimmer shimmer = tester.widget<Shimmer>(find.byType(Shimmer));
        final LinearGradient gradient = shimmer.gradient as LinearGradient;
        expect(gradient.colors, contains(const Color(0xFF1E293B)));
        expect(gradient.colors, contains(const Color(0xFF334155)));
      },
    );
  });

  group('Batch 8B — OnboardingScreen (3 Slide & hasSeenOnboarding)', () {
    testWidgets(
      'menampilkan 3 slide onboarding, tombol Lanjut hingga Mulai Sekarang, dan menyimpan hasSeenOnboarding',
      (WidgetTester tester) async {
        final SettingsProvider settingsProvider = SettingsProvider();
        await settingsProvider.initialize();
        addTearDown(settingsProvider.dispose);

        expect(kOnboardingSlides.length, 3);
        expect(settingsProvider.hasSeenOnboarding, isFalse);

        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              home: OnboardingScreen(
                nextBuilder: (BuildContext context) =>
                    const Scaffold(body: Text('TARGET_AUTH_GATE')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Slide 1
        expect(find.byKey(const Key('onboarding_screen')), findsOneWidget);
        expect(find.text(kOnboardingSlides[0].title), findsOneWidget);
        expect(find.text('Lanjut'), findsOneWidget);

        // Slide 2
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();
        expect(find.text(kOnboardingSlides[1].title), findsOneWidget);
        expect(find.text('Lanjut'), findsOneWidget);

        // Slide 3
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();
        expect(find.text(kOnboardingSlides[2].title), findsOneWidget);
        expect(find.text('Mulai Sekarang'), findsOneWidget);

        // Selesai onboarding -> simpan hasSeenOnboarding = true & pindah layar
        await tester.tap(find.byKey(const Key('onboarding_next_button')));
        await tester.pumpAndSettle();

        expect(settingsProvider.hasSeenOnboarding, isTrue);
        expect(find.text('TARGET_AUTH_GATE'), findsOneWidget);
      },
    );

    testWidgets(
      'tombol Lewati langsung menyimpan hasSeenOnboarding dan berpindah ke layar berikutnya',
      (WidgetTester tester) async {
        final SettingsProvider settingsProvider = SettingsProvider();
        await settingsProvider.initialize();
        addTearDown(settingsProvider.dispose);

        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: OnboardingScreen(
                nextBuilder: (BuildContext context) =>
                    const Scaffold(body: Text('TARGET_AFTER_SKIP')),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('onboarding_skip_button')));
        await tester.pumpAndSettle();

        expect(settingsProvider.hasSeenOnboarding, isTrue);
        expect(find.text('TARGET_AFTER_SKIP'), findsOneWidget);
      },
    );
  });

  group('Batch 8B — SplashScreen (Animasi & Tanpa Pending Timer)', () {
    testWidgets(
      'SplashScreen bertransisi ke OnboardingScreen bila hasSeenOnboarding false tanpa pending timer',
      (WidgetTester tester) async {
        final SettingsProvider settingsProvider = SettingsProvider();
        await settingsProvider.initialize();
        addTearDown(settingsProvider.dispose);

        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: SplashScreen(
                nextBuilder: (BuildContext context) =>
                    const Scaffold(body: Text('TARGET_AUTH_GATE')),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('splash_screen')), findsOneWidget);
        expect(find.byType(AppLogoWidget), findsOneWidget);
        expect(find.text('Ayo Sekolah'), findsOneWidget);
        expect(
          find.text('Radar Zonasi & Simulasi PPDB Provinsi Lampung'),
          findsOneWidget,
        );

        await tester.pumpAndSettle();

        expect(find.byKey(const Key('onboarding_screen')), findsOneWidget);
        expect(find.text(kOnboardingSlides[0].title), findsOneWidget);
      },
    );

    testWidgets(
      'SplashScreen langsung menuju nextBuilder bila hasSeenOnboarding true tanpa pending timer',
      (WidgetTester tester) async {
        final SettingsProvider settingsProvider = SettingsProvider();
        await settingsProvider.initialize();
        await settingsProvider.setHasSeenOnboarding(true);
        addTearDown(settingsProvider.dispose);

        await tester.pumpWidget(
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: SplashScreen(
                nextBuilder: (BuildContext context) =>
                    const Scaffold(body: Text('TARGET_DIRECT_HOME')),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.byKey(const Key('splash_screen')), findsOneWidget);

        await tester.pumpAndSettle();

        expect(find.text('TARGET_DIRECT_HOME'), findsOneWidget);
        expect(find.byKey(const Key('onboarding_screen')), findsNothing);
      },
    );
  });
}
