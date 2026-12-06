import 'dart:async';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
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
import 'package:ayo_sekolah/presentation/screens/auth_screen.dart';
import 'package:ayo_sekolah/presentation/screens/main_navigation_screen.dart';
import 'package:ayo_sekolah/presentation/screens/splash_screen.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _initializeFirebaseSafely();

  final SettingsProvider settingsProvider = SettingsProvider();
  await settingsProvider.initialize();

  final FirestoreService firestoreService = FirestoreService();
  if (firestoreService.isCloudConnected) {
    unawaited(
      firestoreService.syncLampungSchoolsV2().catchError((Object error) {
        debugPrint(
          'Sinkronisasi v2 koleksi schools saat startup tertunda '
          '(akan dicoba ulang saat memuat daftar sekolah): $error',
        );
      }),
    );
  }

  runApp(
    AyoSekolahApp(
      firestoreService: firestoreService,
      settingsProvider: settingsProvider,
    ),
  );
}

/// Menginisialisasi Firebase secara aman dalam blok `try-catch`.
///
/// Pada Android dengan `android/app/google-services.json` yang terkonfigurasi,
/// `Firebase.initializeApp()` otomatis menghubungkan aplikasi ke proyek
/// Firebase. Jika konfigurasi belum tersedia (misalnya saat pengujian lokal),
/// aplikasi tetap berjalan normal menggunakan mode fallback in-memory di
/// [FirestoreService].
Future<void> _initializeFirebaseSafely() async {
  try {
    final FirebaseApp app = Firebase.apps.isEmpty
        ? await Firebase.initializeApp()
        : Firebase.app();
    debugPrint(
      'Firebase berhasil diinisialisasi (projectId: ${app.options.projectId}).',
    );
  } catch (error) {
    debugPrint(
      'Inisialisasi Firebase dilewati (berjalan pada mode fallback lokal): $error',
    );
  }
}

/// Widget root aplikasi **Ayo Sekolah** (Pilot Kota Bandar Lampung).
class AyoSekolahApp extends StatelessWidget {
  const AyoSekolahApp({
    super.key,
    this.firestoreService,
    this.locationService,
    this.connectivityService,
    this.authService,
    this.settingsProvider,
    this.skipSplash = false,
    this.enableAutoTutorial,
  });

  /// Jika `true`, melewati [SplashScreen] & onboarding dan langsung membuka
  /// [AuthGate] (dipakai widget test agar cepat dan bebas *pending timer*).
  final bool skipSplash;

  /// Mengatur pemicu otomatis tutorial sorot 4 langkah per akun.
  /// Secara default bernilai `true` saat [skipSplash] `false` (mode produksi)
  /// dan `false` saat [skipSplash] `true` agar test integrasi lama tidak
  /// terhalang overlay (bisa dioverride eksplisit menjadi `true`).
  final bool? enableAutoTutorial;

  final FirestoreService? firestoreService;
  final LocationService? locationService;
  final ConnectivityService? connectivityService;
  final AuthService? authService;
  final SettingsProvider? settingsProvider;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        if (settingsProvider != null)
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider!,
          )
        else
          ChangeNotifierProvider<SettingsProvider>(
            create: (_) {
              final SettingsProvider provider = SettingsProvider();
              unawaited(provider.initialize());
              return provider;
            },
          ),
        Provider<ConnectivityService>(
          create: (_) => connectivityService ?? ConnectivityService(),
        ),
        ChangeNotifierProvider<ConnectivityProvider>(
          create: (BuildContext context) => ConnectivityProvider(
            connectivityService: context.read<ConnectivityService>(),
          ),
        ),
        Provider<FirestoreService>(
          create: (_) => firestoreService ?? FirestoreService(),
        ),
        Provider<AuthService>(
          create: (_) => authService ?? AuthService(),
          dispose: (_, AuthService service) {
            if (authService == null) {
              service.dispose();
            }
          },
        ),
        ChangeNotifierProvider<AuthProvider>(
          create: (BuildContext context) => AuthProvider(
            authService: context.read<AuthService>(),
          ),
        ),
        ChangeNotifierProxyProvider<AuthProvider, SchoolProvider>(
          create: (BuildContext context) => SchoolProvider(
            firestoreService: context.read<FirestoreService>(),
            locationService: locationService,
          ),
          update: (
            BuildContext context,
            AuthProvider authProvider,
            SchoolProvider? previous,
          ) {
            final SchoolProvider schoolProvider = previous ??
                SchoolProvider(
                  firestoreService: context.read<FirestoreService>(),
                  locationService: locationService,
                );
            schoolProvider.syncWithAuthUser(authProvider.currentUser);
            return schoolProvider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, SandboxProvider>(
          create: (BuildContext context) => SandboxProvider(
            firestoreService: context.read<FirestoreService>(),
          ),
          update: (
            BuildContext context,
            AuthProvider authProvider,
            SandboxProvider? previous,
          ) {
            final SandboxProvider sandbox = previous ??
                SandboxProvider(
                  firestoreService: context.read<FirestoreService>(),
                );
            sandbox.syncWithAuthUser(authProvider.currentUser);
            return sandbox;
          },
        ),
        ChangeNotifierProvider<ReviewProvider>(
          create: (BuildContext context) => ReviewProvider(
            firestoreService: context.read<FirestoreService>(),
          ),
        ),
      ],
      child: Consumer<SettingsProvider>(
        builder: (
          BuildContext context,
          SettingsProvider activeSettings,
          Widget? _,
        ) {
          return MaterialApp(
            title: 'Ayo Sekolah',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: activeSettings.themeMode,
            home: skipSplash
                ? AuthGate(
                    enableAutoTutorial: enableAutoTutorial ?? false,
                  )
                : SplashScreen(
                    nextBuilder: (BuildContext _) => AuthGate(
                      enableAutoTutorial: enableAutoTutorial ?? true,
                    ),
                  ),
          );
        },
      ),
    );
  }
}

/// Gerbang autentikasi utama aplikasi yang mengarahkan pengguna secara otomatis:
/// - Menampilkan loading ringan saat [AuthProvider] masih inisialisasi awal.
/// - Menampilkan [AuthScreen] bila `currentUser == null`.
/// - Menampilkan [MainNavigationScreen] bila sudah login (termasuk Tamu).
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    this.enableAutoTutorial = true,
  });

  /// Diteruskan ke [MainNavigationScreen.enableAutoTutorial].
  final bool enableAutoTutorial;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ConnectivityProvider>().initialize();
    });
  }

  @override
  Widget build(BuildContext context) {
    final AuthProvider authProvider = context.watch<AuthProvider>();

    if (authProvider.isInitializing) {
      final ThemeData theme = Theme.of(context);
      final ColorScheme colorScheme = theme.colorScheme;
      return Scaffold(
        key: const Key('auth_gate_loading'),
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(
                Icons.school_rounded,
                size: 48,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 16),
              CircularProgressIndicator(color: colorScheme.primary),
              const SizedBox(height: 14),
              Text(
                'Menyiapkan sesi akun...',
                style: TextStyle(
                  fontSize: 14,
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (authProvider.currentUser == null) {
      return const AuthScreen();
    }

    return MainNavigationScreen(
      enableAutoTutorial: widget.enableAutoTutorial,
    );
  }
}
