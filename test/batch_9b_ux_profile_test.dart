import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/cloudinary_constants.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/cloudinary_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/developer_about_screen.dart';
import 'package:ayo_sekolah/presentation/screens/main_navigation_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_screen.dart';
import 'package:ayo_sekolah/presentation/screens/settings_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_logo_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/premium_icon_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/profile_photo_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/user_avatar_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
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
      pesan: 'GPS nonaktif pada pengujian Batch 9B.',
    );
  }
}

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

class _FakeImagePicker extends ImagePicker {
  _FakeImagePicker({this.fileToReturn});

  final XFile? fileToReturn;
  ImageSource? lastSource;
  int? lastImageQuality;
  double? lastMaxWidth;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    lastSource = source;
    lastImageQuality = imageQuality;
    lastMaxWidth = maxWidth;
    return fileToReturn;
  }
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Batch 9B — Bahasa Ramah Awam & Logo Header Beranda', () {
    testWidgets(
      'HomeScreen menampilkan logo resmi di header serta tab navigasi Beranda, Bandingkan, Simulasi, Profil',
      (WidgetTester tester) async {
        final SettingsProvider settingsProvider = SettingsProvider();
        await settingsProvider.initialize();
        final _FakeConnectivityService connectivityService =
            _FakeConnectivityService(online: true);
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivityService,
        );
        await connectivityProvider.initialize();

        final AppUserModel parentUser = AppUserModel(
          uid: 'uid_parent_9b',
          nama: 'Dewi Lestari',
          email: 'dewi@lampung.id',
          role: AppUserModel.roleOrangTua,
          createdAt: DateTime(2026, 5, 1),
        );
        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: parentUser,
        );
        final AuthProvider authProvider =
            AuthProvider(authService: authService);
        final FirestoreService firestoreService =
            FirestoreService(forceLocalFallback: true);
        final SchoolProvider schoolProvider = SchoolProvider(
          firestoreService: firestoreService,
          locationService: const _DisabledLocationService(),
        );
        final SandboxProvider sandboxProvider = SandboxProvider(
          firestoreService: firestoreService,
          initialUser: parentUser,
        );

        addTearDown(() async {
          sandboxProvider.dispose();
          schoolProvider.dispose();
          authProvider.dispose();
          authService.dispose();
          connectivityProvider.dispose();
          await connectivityService.dispose();
          settingsProvider.dispose();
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
              ChangeNotifierProvider<SchoolProvider>.value(
                value: schoolProvider,
              ),
              ChangeNotifierProvider<SandboxProvider>.value(
                value: sandboxProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              home: const MainNavigationScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Logo resmi di sisi kanan header HomeScreen
        expect(find.byKey(const Key('home_header_app_logo')), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('home_header_app_logo')),
            matching: find.byType(AppLogoWidget),
          ),
          findsOneWidget,
        );
        expect(find.text('Ayo Sekolah'), findsOneWidget);
        expect(
          find.text('Sekolah Terdekat • Provinsi Lampung'),
          findsOneWidget,
        );

        // Label 4 tab NavigationBar ramah awam
        final Finder navBar = find.byType(NavigationBar);
        expect(
          find.descendant(of: navBar, matching: find.text('Beranda')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: navBar, matching: find.text('Bandingkan')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: navBar, matching: find.text('Simulasi')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: navBar, matching: find.text('Profil')),
          findsOneWidget,
        );

        // Pastikan label teknis lama tidak muncul pada NavigationBar
        expect(
          find.descendant(of: navBar, matching: find.text('Komparasi')),
          findsNothing,
        );
        expect(
          find.descendant(of: navBar, matching: find.text('PPDB Sandbox')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'ZonasiBadge menampilkan label Sangat Dekat, Cukup Dekat, dan Jarak Jauh dengan ambang 800 m & 1.500 m',
      (WidgetTester tester) async {
        expect(PpdbConstants.getLabelZonasi(500), 'Sangat Dekat');
        expect(PpdbConstants.getLabelZonasi(800), 'Sangat Dekat');
        expect(PpdbConstants.getLabelZonasi(801), 'Cukup Dekat');
        expect(PpdbConstants.getLabelZonasi(1500), 'Cukup Dekat');
        expect(PpdbConstants.getLabelZonasi(1501), 'Jarak Jauh');

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(
              body: Column(
                children: <Widget>[
                  ZonasiBadge(jarakMeter: 450),
                  ZonasiBadge(jarakMeter: 1100),
                  ZonasiBadge(jarakMeter: 2400),
                ],
              ),
            ),
          ),
        );

        expect(find.textContaining('Sangat Dekat'), findsOneWidget);
        expect(find.textContaining('Cukup Dekat'), findsOneWidget);
        expect(find.textContaining('Jarak Jauh'), findsOneWidget);
      },
    );
  });

  group('Batch 9B — AppUserModel photoUrl & Fitur Ganti Foto Profil', () {
    test('AppUserModel menyimpan, mem-parsing, dan copyWith photoUrl secara backward-compatible', () {
      const String sampleAvatar =
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/avatars/u1.jpg';

      // Default kosong & backward-compatible saat map lama tanpa key photoUrl
      final AppUserModel legacyUser = AppUserModel.fromMap(
        <String, dynamic>{
          'uid': 'uid_legacy',
          'nama': 'Ahmad Fauzi',
          'email': 'ahmad@example.com',
          'role': AppUserModel.roleSiswa,
          'bookmarks': <String>['sch_sman2_bdl'],
          'createdAt': DateTime(2026, 1, 10),
        },
      );
      expect(legacyUser.photoUrl, '');
      expect(legacyUser.hasPhoto, isFalse);

      // copyWith & toMap menyimpan photoUrl
      final AppUserModel withPhoto = legacyUser.copyWith(
        photoUrl: '  $sampleAvatar  ',
      );
      expect(withPhoto.photoUrl, sampleAvatar);
      expect(withPhoto.hasPhoto, isTrue);
      expect(withPhoto, isNot(equals(legacyUser)));

      final Map<String, dynamic> serialized = withPhoto.toMap();
      expect(serialized['photoUrl'], sampleAvatar);

      final AppUserModel parsed = AppUserModel.fromMap(serialized);
      expect(parsed.photoUrl, sampleAvatar);
      expect(parsed.hasPhoto, isTrue);
      expect(parsed, equals(withPhoto));

      // Hapus foto via copyWith('')
      final AppUserModel cleared = parsed.copyWith(photoUrl: '');
      expect(cleared.photoUrl, '');
      expect(cleared.hasPhoto, isFalse);

      // firestore.rules mengizinkan update photoUrl oleh pemilik akun terdaftar
      final String rules = File('firestore.rules').readAsStringSync();
      expect(rules, contains('photoUrl'));
      expect(rules, contains('isValidOptionalPhotoUrl'));
    });

    test('AuthProvider.updateProfilePhoto bekerja untuk semua role terdaftar & menolak Tamu', () async {
      const String avatarUrl =
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/avatars/test.jpg';

      for (final String role in AppUserModel.registrableRoles) {
        final AuthService service = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'uid_$role',
            nama: 'User $role',
            email: '$role@example.com',
            role: role,
            createdAt: DateTime(2026, 2, 1),
          ),
        );
        final AuthProvider provider = AuthProvider(authService: service);

        final bool updated = await provider.updateProfilePhoto(avatarUrl);
        expect(updated, isTrue, reason: 'Role $role harus bisa ganti foto');
        expect(provider.currentUser?.photoUrl, avatarUrl);

        final bool removed = await provider.updateProfilePhoto('');
        expect(removed, isTrue, reason: 'Role $role harus bisa hapus foto');
        expect(provider.currentUser?.photoUrl, '');

        provider.dispose();
        service.dispose();
      }

      // Tamu ditolak
      final AuthService guestService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: AppUserModel.guest(uid: 'uid_guest_9b'),
      );
      final AuthProvider guestProvider =
          AuthProvider(authService: guestService);
      final bool guestUpdated =
          await guestProvider.updateProfilePhoto(avatarUrl);
      expect(guestUpdated, isFalse);
      expect(guestProvider.errorMessage, contains('akun terdaftar'));
      guestProvider.dispose();
      guestService.dispose();
    });

    testWidgets(
      'showChangeProfilePhotoSheet mengompres foto (75 / 600px), mengunggah ke ayo_sekolah/avatars, & mendukung hapus foto',
      (WidgetTester tester) async {
        const String uploadedUrl =
            'https://res.cloudinary.com/x4dvinpt/image/upload/v1/ayo_sekolah/avatars/new_avatar.jpg';
        String? uploadedFolder;

        final MockClient mockHttp = MockClient((http.Request request) async {
          final String body = request.body;
          if (body.contains(CloudinaryConstants.avatarsFolder)) {
            uploadedFolder = CloudinaryConstants.avatarsFolder;
          }
          return http.Response(
            jsonEncode(<String, dynamic>{'secure_url': uploadedUrl}),
            200,
          );
        });

        final _FakeConnectivityService connectivityService =
            _FakeConnectivityService(online: true);
        final ConnectivityProvider connectivityProvider = ConnectivityProvider(
          connectivityService: connectivityService,
        );
        await connectivityProvider.initialize();

        final CloudinaryService cloudinaryService = CloudinaryService(
          httpClient: mockHttp,
          connectivityService: connectivityService,
        );
        final _FakeImagePicker fakePicker = _FakeImagePicker(
          fileToReturn: XFile.fromData(
            Uint8List.fromList(<int>[1, 2, 3, 4]),
            name: 'avatar.jpg',
          ),
        );

        final AuthService authService = AuthService(
          forceLocalFallback: true,
          initialLocalUser: AppUserModel(
            uid: 'uid_avatar_flow',
            nama: 'Rudi Hartono',
            email: 'rudi@example.com',
            role: AppUserModel.roleOrangTua,
            createdAt: DateTime(2026, 3, 1),
          ),
        );
        final AuthProvider authProvider =
            AuthProvider(authService: authService);

        addTearDown(() async {
          mockHttp.close();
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
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: Builder(
                  builder: (BuildContext context) {
                    return ElevatedButton(
                      key: const Key('open_photo_sheet_btn'),
                      onPressed: () => showChangeProfilePhotoSheet(
                        context,
                        cloudinaryService: cloudinaryService,
                        imagePicker: fakePicker,
                      ),
                      child: const Text('Buka'),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        // 1. Offline -> blokir dengan showOfflineWarning
        connectivityService.setOnline(false);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('open_photo_sheet_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('offline_warning_snackbar')), findsOneWidget);
        expect(find.byKey(const Key('profile_photo_picker_sheet')), findsNothing);

        // 2. Online -> pilih dari Galeri (belum ada foto -> opsi Hapus tidak muncul)
        connectivityService.setOnline(true);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('open_photo_sheet_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('profile_photo_picker_sheet')), findsOneWidget);
        expect(find.byKey(const Key('profile_photo_remove_option')), findsNothing);

        await tester.tap(find.byKey(const Key('profile_photo_gallery_option')));
        await tester.pumpAndSettle();

        expect(fakePicker.lastSource, ImageSource.gallery);
        expect(fakePicker.lastImageQuality, 75);
        expect(fakePicker.lastMaxWidth, 600);
        expect(uploadedFolder, 'ayo_sekolah/avatars');
        expect(authProvider.currentUser?.photoUrl, uploadedUrl);
        expect(
          find.byKey(const Key('profile_photo_success_snackbar')),
          findsOneWidget,
        );

        // 3. Setelah punya foto -> opsi Hapus Foto Profil muncul & berfungsi
        await tester.tap(find.byKey(const Key('open_photo_sheet_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('profile_photo_remove_option')), findsOneWidget);
        await tester.tap(find.byKey(const Key('profile_photo_remove_option')));
        await tester.pumpAndSettle();

        expect(authProvider.currentUser?.photoUrl, '');
        expect(
          find.byKey(const Key('profile_photo_removed_snackbar')),
          findsOneWidget,
        );
      },
    );
  });

  group('Batch 9B — PremiumIconBadge, ProfileScreen & SettingsScreen (Light & Dark Mode)', () {
    Future<void> verifyNoOverflowInModes(
      WidgetTester tester,
      Widget child, {
      required VoidCallback verifyContent,
    }) async {
      await tester.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      for (final ThemeMode mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: mode,
            themeAnimationDuration: Duration.zero,
            home: child,
          ),
        );
        await tester.pumpAndSettle();
        verifyContent();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Ditemukan error/overflow pada mode $mode',
        );
      }
    }

    testWidgets('PremiumIconBadge & UserAvatarWidget render rapi pada Light & Dark Mode', (WidgetTester tester) async {
      await verifyNoOverflowInModes(
        tester,
        const Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: <Widget>[
                UserAvatarWidget(
                  nama: 'Muhammad Fahrudin',
                  radius: 34,
                  showEditBadge: true,
                ),
                SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: <Widget>[
                    PremiumIconBadge.emerald(icon: Icons.settings_rounded),
                    PremiumIconBadge.sky(icon: Icons.photo_camera_rounded),
                    PremiumIconBadge.indigo(icon: Icons.badge_rounded),
                    PremiumIconBadge.amber(icon: Icons.lock_reset_rounded),
                    PremiumIconBadge.teal(icon: Icons.cleaning_services_rounded),
                    PremiumIconBadge.blue(icon: Icons.help_rounded),
                    PremiumIconBadge.orange(icon: Icons.gavel_rounded),
                    PremiumIconBadge.violet(icon: Icons.code_rounded),
                    PremiumIconBadge.rose(icon: Icons.logout_rounded),
                  ],
                ),
              ],
            ),
          ),
        ),
        verifyContent: () {
          expect(find.byType(PremiumIconBadge), findsNWidgets(9));
          expect(find.text('MF'), findsOneWidget);
          expect(find.byKey(const Key('user_avatar_edit_badge')), findsOneWidget);
        },
      );
    });

    testWidgets('ProfileScreen baru (Admin) render tanpa overflow pada Light & Dark Mode 360dp', (WidgetTester tester) async {
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: AppUserModel(
          uid: 'uid_admin_9b',
          nama: 'Operator Lampung',
          email: 'operator@lampung.sch.id',
          role: AppUserModel.roleAdmin,
          bookmarks: const <String>['sch_sman2_bdl'],
          createdAt: DateTime(2026, 4, 1),
        ),
      );
      final AuthProvider authProvider = AuthProvider(authService: authService);
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: FirestoreService(forceLocalFallback: true),
        locationService: const _DisabledLocationService(),
      );
      await schoolProvider.loadSchools();
      addTearDown(() {
        schoolProvider.dispose();
        authProvider.dispose();
        authService.dispose();
      });

      await verifyNoOverflowInModes(
        tester,
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<SchoolProvider>.value(value: schoolProvider),
          ],
          child: const ProfileScreen(enableNetworkTiles: false),
        ),
        verifyContent: () {
          expect(find.byKey(const Key('profile_header_card')), findsOneWidget);
          expect(find.byKey(const Key('profile_user_avatar')), findsOneWidget);
          expect(find.text('Panel Admin & Operator'), findsOneWidget);
          expect(find.text('Pengaturan Aplikasi'), findsOneWidget);
          expect(find.text('Tema, peta, akun'), findsOneWidget);
          expect(find.text('Sekolah Disimpan'), findsOneWidget);
          expect(find.byType(PremiumIconBadge), findsAtLeastNWidgets(3));
        },
      );
    });

    testWidgets('SettingsScreen baru render tanpa overflow pada Light & Dark Mode 360dp & menuju DeveloperAboutScreen', (WidgetTester tester) async {
      final SettingsProvider settingsProvider = SettingsProvider();
      await settingsProvider.initialize();
      final _FakeConnectivityService connectivityService =
          _FakeConnectivityService(online: true);
      final ConnectivityProvider connectivityProvider = ConnectivityProvider(
        connectivityService: connectivityService,
      );
      await connectivityProvider.initialize();
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: AppUserModel(
          uid: 'uid_siswa_9b',
          nama: 'Nadia Putri',
          email: 'nadia@lampung.id',
          role: AppUserModel.roleSiswa,
          createdAt: DateTime(2026, 4, 1),
        ),
      );
      final AuthProvider authProvider = AuthProvider(authService: authService);

      addTearDown(() async {
        settingsProvider.dispose();
        authProvider.dispose();
        authService.dispose();
        connectivityProvider.dispose();
        await connectivityService.dispose();
      });

      await verifyNoOverflowInModes(
        tester,
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(
              value: settingsProvider,
            ),
            ChangeNotifierProvider<ConnectivityProvider>.value(
              value: connectivityProvider,
            ),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: const SettingsScreen(),
        ),
        verifyContent: () {
          expect(find.byKey(const Key('settings_screen')), findsOneWidget);
          expect(find.text('Tampilan & Peta'), findsOneWidget);
          expect(find.text('Terang'), findsOneWidget);
          expect(find.text('Gelap'), findsOneWidget);
          expect(find.text('Sistem'), findsOneWidget);
          expect(find.byType(PremiumIconBadge), findsAtLeastNWidgets(2));
        },
      );

      // Scroll ke Tentang Pengembang & buka DeveloperAboutScreen
      final Finder aboutTile =
          find.byKey(const Key('settings_developer_about_tile'));
      await tester.scrollUntilVisible(
        aboutTile,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Tentang Pengembang'), findsOneWidget);
      await tester.tap(aboutTile);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('developer_about_screen')), findsOneWidget);
    });
  });

  group('Batch 9B — DeveloperAboutScreen (Muhammad Fahrudin)', () {
    testWidgets(
      'menampilkan identitas lengkap Muhammad Fahrudin, 2413025036, PTI, UNILA, Kotabumi, teknologi & link GitHub pada Light/Dark Mode',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(360, 780));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        Uri? launchedUri;

        for (final ThemeMode mode in <ThemeMode>[ThemeMode.light, ThemeMode.dark]) {
          launchedUri = null;
          await tester.pumpWidget(
            MaterialApp(
              key: ValueKey<ThemeMode>(mode),
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              themeAnimationDuration: Duration.zero,
              home: DeveloperAboutScreen(
                onLaunchUrl: (Uri uri) async {
                  launchedUri = uri;
                  return true;
                },
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Hero Card Identitas Aplikasi
          expect(
            find.byKey(const Key('developer_about_hero_card')),
            findsOneWidget,
          );
          expect(find.byType(AppLogoWidget), findsOneWidget);
          expect(find.text('Ayo Sekolah'), findsOneWidget);
          expect(find.text('v2.2.1'), findsOneWidget);

          // Profil Pengembang lengkap
          expect(find.text('Muhammad Fahrudin'), findsOneWidget);
          expect(find.text('M. Fahrudin'), findsOneWidget);
          expect(
            find.text('Pengembang Aplikasi (Mobile Developer)'),
            findsOneWidget,
          );
          expect(find.text('2413025036'), findsOneWidget);
          expect(
            find.textContaining('Pendidikan Teknologi Informasi'),
            findsOneWidget,
          );
          expect(find.textContaining('Angkatan 2024'), findsOneWidget);
          expect(
            find.textContaining('Universitas Lampung'),
            findsOneWidget,
          );
          expect(
            find.textContaining('Kotabumi, Lampung Utara'),
            findsOneWidget,
          );

          // Scroll ke tombol GitHub & chip teknologi
          final Finder techCard =
              find.byKey(const Key('developer_about_tech_card'));
          await tester.scrollUntilVisible(
            techCard,
            240,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();

          expect(find.text('github.com/fahrudinnn26'), findsOneWidget);
          expect(find.text('Flutter'), findsOneWidget);
          expect(find.text('Firebase'), findsOneWidget);
          expect(find.text('Cloudinary'), findsOneWidget);
          expect(find.text('OpenStreetMap'), findsOneWidget);

          await tester.tap(
            find.byKey(const Key('developer_about_github_button')),
          );
          await tester.pumpAndSettle();
          expect(
            launchedUri.toString(),
            'https://github.com/fahrudinnn26',
          );
        }
      },
    );
  });
}
