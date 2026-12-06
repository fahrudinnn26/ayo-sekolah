import 'dart:async';
import 'dart:io';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/admin_dashboard_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_screen.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _ToggleConnectivityService extends ConnectivityService {
  _ToggleConnectivityService({this.online = true});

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

class _PermissionDeniedSyncFirestoreService extends FirestoreService {
  _PermissionDeniedSyncFirestoreService() : super(forceLocalFallback: true);

  @override
  Future<void> syncLampungSchoolsV2({
    bool rethrowPermissionDenied = false,
    bool forceOverwriteSeedData = false,
  }) async {
    if (rethrowPermissionDenied) {
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
        message: 'Missing or insufficient permissions.',
      );
    }
  }
}

void main() {
  group('Sprint Minggu 8 — Firestore Security Rules & Sinkronisasi Admin', () {
    test('File firestore.rules tersedia dan memuat helper serta aturan peran', () {
      final File rulesFile = File('firestore.rules');
      expect(rulesFile.existsSync(), isTrue);

      final String content = rulesFile.readAsStringSync();
      expect(content, contains("rules_version = '2';"));
      expect(content, contains('function isSignedIn()'));
      expect(content, contains('function isRegisteredUser()'));
      expect(content, contains("sign_in_provider != 'anonymous'"));
      expect(content, contains('function isAdmin()'));
      expect(content, contains('match /users/{userId}'));
      expect(content, contains("['orang_tua', 'siswa', 'admin']"));
      expect(content, contains('match /schools/{schoolId}'));
      expect(content, contains('allow read: if true;'));
      expect(content, contains('allow create, update, delete: if isAdmin();'));
      expect(content, contains('match /ppdb_registrations/{draftId}'));
      expect(content, contains('^[0-9]{10}\$'));
      expect(content, contains('rataRataRapor'));
      expect(content, contains('statusSeleksi'));
      expect(content, contains('allow read, write: if false;'));
    });

    test(
      'isPermissionDeniedError dan syncLampungSchoolsV2ForAdmin menangani permission-denied dengan bersih',
      () async {
        expect(
          FirestoreService.isPermissionDeniedError(
            FirebaseException(
              plugin: 'cloud_firestore',
              code: 'permission-denied',
            ),
          ),
          isTrue,
        );
        expect(
          FirestoreService.isPermissionDeniedError(
            FirebaseException(
              plugin: 'cloud_firestore',
              code: 'unavailable',
            ),
          ),
          isFalse,
        );

        final _PermissionDeniedSyncFirestoreService deniedService =
            _PermissionDeniedSyncFirestoreService();
        final SchoolProvider provider = SchoolProvider(
          firestoreService: deniedService,
        );

        // Pemanggilan otomatis untuk non-admin tidak melempar galat / error banner.
        await provider.loadSchools(autoSeed: true);
        expect(provider.errorMessage, isNull);
        expect(provider.allSchools.length, 24);

        // Pemanggilan eksplisit yang ditolak permission-denied menghasilkan pesan rapi.
        final SchoolSyncResult? result =
            await provider.syncLampungSchoolsV2ForAdmin();
        expect(result, isNull);
        expect(provider.errorMessage, isNotNull);
        expect(provider.errorMessage, contains('Firestore Rules'));
      },
    );

    testWidgets(
      'AdminDashboardScreen menampilkan tombol Sinkronkan 24 Sekolah Lampung (cek offline & snackbar jumlah tersinkron)',
      (WidgetTester tester) async {
        final _ToggleConnectivityService connectivityService =
            _ToggleConnectivityService(online: true);
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivityService,
        );
        await connectivityProvider.initialize();

        final AppUserModel adminUser = AppUserModel(
          uid: 'uid_admin_sync',
          nama: 'Operator Provinsi',
          email: 'operator@lampung.sch.id',
          role: AppUserModel.roleAdmin,
          createdAt: DateTime(2026, 1, 1),
        );
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: adminUser,
        );
        final AuthProvider authProvider = AuthProvider(authService: authService);
        final FirestoreService firestoreService = FirestoreService(
          forceLocalFallback: true,
        );
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestoreService,
        );
        final SandboxProvider sandboxProvider = SandboxProvider(
          firestoreService: firestoreService,
          initialUser: adminUser,
        );

        addTearDown(() async {
          sandboxProvider.dispose();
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

        final Finder syncButton = find.byKey(
          const Key('admin_sync_schools_button'),
        );
        expect(syncButton, findsOneWidget);
        expect(find.text('Sinkronkan 24 Sekolah Lampung'), findsOneWidget);

        // Saat online -> menampilkan SnackBar jumlah sekolah tersinkron.
        await tester.tap(syncButton);
        await tester.pumpAndSettle();
        expect(find.textContaining('24 sekolah Lampung'), findsOneWidget);

        // Tutup SnackBar lalu uji kondisi offline -> memicu peringatan offline.
        connectivityService.setOnline(false);
        await tester.pumpAndSettle();
        await tester.tap(syncButton);
        await tester.pumpAndSettle();
        expect(
          find.textContaining('membutuhkan koneksi internet'),
          findsOneWidget,
        );
      },
    );
  });

  group('Sprint Minggu 8 — Audit AndroidManifest & Versi Rilis v2.3.0', () {
    test('pubspec.yaml menggunakan versi 2.3.0+6', () {
      final String pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('version: 2.3.0+6'));
    });

    test('AndroidManifest.xml memuat izin, label Ayo Sekolah, dan queries Android 11+', () {
      final String manifest =
          File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      expect(manifest, contains('android.permission.INTERNET'));
      expect(manifest, contains('android.permission.ACCESS_NETWORK_STATE'));
      expect(manifest, contains('android.permission.ACCESS_FINE_LOCATION'));
      expect(manifest, contains('android.permission.ACCESS_COARSE_LOCATION'));
      expect(manifest, contains('android:label="Ayo Sekolah"'));
      expect(manifest, contains('<queries>'));
      expect(manifest, contains('android:scheme="https"'));
      expect(manifest, contains('android:scheme="http"'));
      expect(manifest, contains('android:host="wa.me"'));
      expect(manifest, contains('android:scheme="whatsapp"'));
      expect(manifest, contains('android:host="www.google.com"'));
      expect(manifest, contains('android:scheme="geo"'));
    });

    testWidgets(
        'ProfileScreen menampilkan label versi Versi 2.3.0 (Rilis Final UAS • Provinsi Lampung)',
        (
      WidgetTester tester,
    ) async {
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: AppUserModel(
          uid: 'uid_versi_check',
          nama: 'Rina Wali',
          email: 'rina@example.com',
          role: AppUserModel.roleOrangTua,
          createdAt: DateTime(2026, 1, 1),
        ),
      );
      final AuthProvider authProvider = AuthProvider(authService: authService);
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: FirestoreService(forceLocalFallback: true),
      );

      addTearDown(() {
        authProvider.dispose();
        authService.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<SchoolProvider>.value(value: schoolProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ProfileScreen(enableNetworkTiles: false),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Versi 2.3.0 (Rilis Final UAS • Provinsi Lampung)'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(
        find.text('Versi 2.3.0 (Rilis Final UAS • Provinsi Lampung)'),
        findsOneWidget,
      );
    });
  });
}
