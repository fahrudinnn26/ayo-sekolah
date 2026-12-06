import 'dart:async';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/map_tile_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/seed/lampung_schools_data.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/map_location_picker_screen.dart';
import 'package:ayo_sekolah/presentation/screens/profile_screen.dart';
import 'package:ayo_sekolah/presentation/screens/settings_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_map_widget.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeConnectivityService extends ConnectivityService {
  _FakeConnectivityService({required this.onlineValue});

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
          ? <ConnectivityResult>[ConnectivityResult.wifi]
          : <ConnectivityResult>[ConnectivityResult.none],
    );
  }

  Future<void> dispose() => _controller.close();
}

void main() {
  setUp(() {
    GoogleFonts.config.allowRuntimeFetching = false;
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('Batch 8A — Konstanta Tile Peta Bebas API Key & Tema Deep Emerald', () {
    test('MapLayerType menyediakan 3 layer gratis tanpa Carto & urutan koordinat tepat', () {
      expect(MapLayerType.values.length, 3);

      expect(MapLayerType.osm.label, 'Peta Jalan');
      expect(
        MapLayerType.osm.urlTemplate,
        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
      );
      expect(MapLayerType.osm.attribution, '© OpenStreetMap contributors');
      expect(MapLayerType.osm.urlTemplate, isNot(contains('{s}')));

      expect(MapLayerType.street.label, 'Peta Bersih');
      expect(
        MapLayerType.street.urlTemplate,
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
      );
      expect(MapLayerType.street.attribution, '© Esri, HERE, Garmin');

      expect(MapLayerType.satellite.label, 'Satelit');
      expect(
        MapLayerType.satellite.urlTemplate,
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
      );
      expect(MapLayerType.satellite.attribution, '© Esri, Maxar, Earthstar');

      for (final MapLayerType layer in MapLayerType.values) {
        expect(layer.urlTemplate, isNot(contains('cartocdn')));
        expect(MapLayerType.fromStorageKey(layer.storageKey), layer);
      }
      expect(MapLayerType.fromStorageKey('tidak_dikenal'), MapLayerType.osm);
      expect(
        MapTileConstants.userAgentPackageName,
        'com.ayosekolah.ayo_sekolah',
      );
    });

    test('AppTheme menyediakan Light & Dark Theme Deep Emerald & Slate dengan Plus Jakarta Sans', () {
      final ThemeData light = AppTheme.lightTheme;
      final ThemeData dark = AppTheme.darkTheme;

      expect(light.brightness, Brightness.light);
      expect(light.colorScheme.primary, const Color(0xFF065F46));
      expect(light.colorScheme.secondary, const Color(0xFF10B981));
      expect(light.colorScheme.tertiary, const Color(0xFFF59E0B));
      expect(light.colorScheme.error, const Color(0xFFDC2626));
      expect(light.scaffoldBackgroundColor, const Color(0xFFF7F8FA));
      expect(light.cardColor, const Color(0xFFFFFFFF));
      expect(light.textTheme.bodyMedium?.fontFamily, isNotNull);

      expect(dark.brightness, Brightness.dark);
      expect(dark.colorScheme.primary, const Color(0xFF10B981));
      expect(dark.colorScheme.secondary, const Color(0xFF34D399));
      expect(dark.colorScheme.tertiary, const Color(0xFFFBBF24));
      expect(dark.colorScheme.error, const Color(0xFFF87171));
      expect(dark.scaffoldBackgroundColor, const Color(0xFF0A0E17));
      expect(dark.cardColor, const Color(0xFF131A26));
      expect(dark.colorScheme.outlineVariant, const Color(0xFF232E42));
      expect(dark.textTheme.bodyMedium?.fontFamily, isNotNull);
    });
  });

  group('Batch 8A — SettingsProvider (ThemeMode, MapLayerType, Onboarding)', () {
    test('default awal valid dan menyimpan serta memuat ulang perubahan via SharedPreferences', () async {
      final SettingsProvider provider = SettingsProvider();
      addTearDown(provider.dispose);
      await provider.initialize();

      expect(provider.isLoaded, isTrue);
      expect(provider.themeMode, ThemeMode.system);
      expect(provider.defaultMapLayer, MapLayerType.osm);
      expect(provider.hasSeenOnboarding, isFalse);

      await provider.setThemeMode(ThemeMode.dark);
      expect(provider.themeMode, ThemeMode.dark);
      expect(provider.themeModeLabel, 'Gelap');

      await provider.setThemeMode(ThemeMode.light);
      expect(provider.themeMode, ThemeMode.light);
      expect(provider.themeModeLabel, 'Terang');

      await provider.setThemeMode(ThemeMode.dark);
      await provider.setDefaultMapLayer(MapLayerType.satellite);
      await provider.setHasSeenOnboarding(true);

      // Verifikasi persistensi saat instance baru dimuat ulang
      final SettingsProvider reloaded = SettingsProvider();
      addTearDown(reloaded.dispose);
      await reloaded.initialize();

      expect(reloaded.themeMode, ThemeMode.dark);
      expect(reloaded.defaultMapLayer, MapLayerType.satellite);
      expect(reloaded.hasSeenOnboarding, isTrue);

      await reloaded.setThemeMode(ThemeMode.system);
      await reloaded.setDefaultMapLayer(MapLayerType.street);
      expect(reloaded.themeMode, ThemeMode.system);
      expect(reloaded.defaultMapLayer, MapLayerType.street);
    });
  });

  group('Batch 8A — SettingsScreen (4 Bagian, Tema, Peta, Akun, Cache, FAQ)', () {
    testWidgets('merender 4 bagian lengkap untuk user terdaftar, ganti tema/peta, ubah nama, reset sandi, cache, FAQ, & disclaimer', (WidgetTester tester) async {
      final SettingsProvider settingsProvider = SettingsProvider();
      await settingsProvider.initialize();
      final _FakeConnectivityService connectivityService =
          _FakeConnectivityService(onlineValue: true);
      final ConnectivityProvider connectivityProvider = ConnectivityProvider(
        connectivityService: connectivityService,
      );
      await connectivityProvider.initialize();

      final AppUserModel registeredUser = AppUserModel(
        uid: 'uid_parent_8a',
        nama: 'Budi Orang Tua',
        email: 'budi@ayosekolah.id',
        role: AppUserModel.roleOrangTua,
        bookmarks: const <String>[],
        createdAt: DateTime(2026, 5, 1),
      );
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: registeredUser,
      );
      final AuthProvider authProvider = AuthProvider(authService: authService);
      bool cacheClearedCalled = false;

      addTearDown(() async {
        settingsProvider.dispose();
        authProvider.dispose();
        authService.dispose();
        connectivityProvider.dispose();
        await connectivityService.dispose();
      });

      await tester.pumpWidget(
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
          child: Consumer<SettingsProvider>(
            builder: (
              BuildContext context,
              SettingsProvider activeSettings,
              Widget? _,
            ) {
              return MaterialApp(
                theme: AppTheme.lightTheme,
                darkTheme: AppTheme.darkTheme,
                themeMode: activeSettings.themeMode,
                home: SettingsScreen(
                  onClearCache: () async {
                    cacheClearedCalled = true;
                  },
                ),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verifikasi seluruh 4 header bagian tampil
      expect(
        find.byKey(const Key('settings_section_appearance')),
        findsOneWidget,
      );
      expect(find.text('Tampilan & Peta'), findsOneWidget);
      expect(find.byKey(const Key('settings_section_account')), findsOneWidget);
      expect(find.text('Akun'), findsOneWidget);

      // Ubah tema ke Gelap -> Theme brightness langsung berubah real-time
      await tester.tap(find.byKey(const Key('settings_theme_dark')));
      await tester.pumpAndSettle();
      expect(settingsProvider.themeMode, ThemeMode.dark);
      expect(
        Theme.of(tester.element(find.byKey(const Key('settings_screen'))))
            .brightness,
        Brightness.dark,
      );

      // Ubah tema ke Terang -> brightness berubah ke light
      await tester.tap(find.byKey(const Key('settings_theme_light')));
      await tester.pumpAndSettle();
      expect(settingsProvider.themeMode, ThemeMode.light);
      expect(
        Theme.of(tester.element(find.byKey(const Key('settings_screen'))))
            .brightness,
        Brightness.light,
      );

      // Ubah tema kembali ke Ikuti Sistem
      await tester.tap(find.byKey(const Key('settings_theme_system')));
      await tester.pumpAndSettle();
      expect(settingsProvider.themeMode, ThemeMode.system);

      // Ubah tampilan peta default: Peta Bersih -> Satelit
      await tester.tap(find.byKey(const Key('settings_map_layer_street')));
      await tester.pumpAndSettle();
      expect(settingsProvider.defaultMapLayer, MapLayerType.street);

      await tester.tap(find.byKey(const Key('settings_map_layer_satellite')));
      await tester.pumpAndSettle();
      expect(settingsProvider.defaultMapLayer, MapLayerType.satellite);

      // Scroll ke Akun & Keamanan -> uji Ubah Nama Profil (validasi kosong + sukses)
      final Finder editNameTile =
          find.byKey(const Key('settings_edit_name_tile'));
      await tester.scrollUntilVisible(
        editNameTile,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(editNameTile);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings_edit_name_dialog')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('settings_edit_name_field')),
        '   ',
      );
      await tester.tap(find.byKey(const Key('settings_edit_name_save_button')));
      await tester.pumpAndSettle();
      expect(find.text('Nama profil tidak boleh kosong.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('settings_edit_name_field')),
        'Budi Santoso',
      );
      await tester.tap(find.byKey(const Key('settings_edit_name_save_button')));
      await tester.pumpAndSettle();
      expect(authProvider.currentUser?.nama, 'Budi Santoso');
      expect(find.text('Budi Santoso'), findsOneWidget);

      // Uji Reset Kata Sandi
      final Finder resetPwdTile =
          find.byKey(const Key('settings_reset_password_tile'));
      await tester.ensureVisible(resetPwdTile);
      await tester.tap(resetPwdTile);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('settings_reset_password_dialog')),
        findsOneWidget,
      );
      await tester.tap(
        find.byKey(const Key('settings_reset_password_confirm_button')),
      );
      await tester.pumpAndSettle();
      expect(
        authService.localSentPasswordResetEmails,
        contains('budi@ayosekolah.id'),
      );

      // Uji proteksi offline saat ubah nama
      connectivityService.setOnline(false);
      await tester.pumpAndSettle();
      await tester.ensureVisible(editNameTile);
      await tester.pumpAndSettle();
      await tester.tap(editNameTile);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_edit_name_dialog')), findsNothing);
      expect(find.byKey(const Key('offline_warning_snackbar')), findsOneWidget);
      connectivityService.setOnline(true);
      await tester.pumpAndSettle();

      // Scroll ke Penyimpanan & Data + Bantuan & Informasi
      final Finder versionTile = find.byKey(const Key('settings_version_tile'));
      await tester.scrollUntilVisible(
        versionTile,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings_section_storage')), findsOneWidget);
      expect(find.text('Penyimpanan'), findsOneWidget);
      expect(find.byKey(const Key('settings_section_info')), findsOneWidget);
      expect(find.text('Bantuan & Informasi'), findsOneWidget);
      expect(find.text(kSettingsAppVersionLabel), findsOneWidget);

      // Tombol Bersihkan Cache Foto
      final Finder clearCacheTile =
          find.byKey(const Key('settings_clear_cache_tile'));
      await tester.ensureVisible(clearCacheTile);
      await tester.pumpAndSettle();
      await tester.tap(clearCacheTile);
      await tester.pumpAndSettle();
      expect(cacheClearedCalled, isTrue);
      expect(
        find.byKey(const Key('settings_clear_cache_snackbar')),
        findsOneWidget,
      );

      // Tombol Pusat Bantuan (FAQ) membuka 5 accordion
      final Finder faqTile = find.byKey(const Key('settings_faq_tile'));
      await tester.ensureVisible(faqTile);
      await tester.pumpAndSettle();
      await tester.tap(faqTile);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_faq_sheet')), findsOneWidget);
      expect(kSettingsFaqItems.length, 5);
      expect(find.byKey(const Key('settings_faq_item_0')), findsOneWidget);
      await tester.tap(find.byKey(const Key('settings_faq_item_0')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sangat Dekat'), findsOneWidget);
      Navigator.of(tester.element(find.byKey(const Key('settings_faq_sheet'))))
          .pop();
      await tester.pumpAndSettle();

      // Tombol Disclaimer PPDB
      final Finder disclaimerTile =
          find.byKey(const Key('settings_disclaimer_tile'));
      await tester.ensureVisible(disclaimerTile);
      await tester.pumpAndSettle();
      await tester.tap(disclaimerTile);
      await tester.pumpAndSettle();
      expect(
        find.byKey(const Key('settings_disclaimer_dialog')),
        findsOneWidget,
      );
      await tester.tap(find.text('Saya Mengerti'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_disclaimer_dialog')), findsNothing);
    });

    testWidgets('menyembunyikan bagian Akun & Keamanan pada mode Tamu', (WidgetTester tester) async {
      final SettingsProvider settingsProvider = SettingsProvider();
      await settingsProvider.initialize();
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: AppUserModel.guest(uid: 'guest_8a'),
      );
      final AuthProvider authProvider = AuthProvider(authService: authService);

      addTearDown(() {
        settingsProvider.dispose();
        authProvider.dispose();
        authService.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(
              value: settingsProvider,
            ),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('settings_section_appearance')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('settings_section_account')), findsNothing);
      final Finder infoHeader = find.byKey(const Key('settings_section_info'));
      await tester.scrollUntilVisible(
        infoHeader,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_section_storage')), findsOneWidget);
      expect(infoHeader, findsOneWidget);
      expect(find.byKey(const Key('settings_section_account')), findsNothing);
    });

    testWidgets('ProfileScreen menyediakan ikon gerigi AppBar & tile Pengaturan Aplikasi menuju SettingsScreen', (WidgetTester tester) async {
      final SettingsProvider settingsProvider = SettingsProvider();
      await settingsProvider.initialize();
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: AppUserModel(
          uid: 'uid_profile_8a',
          nama: 'Siti Rahma',
          email: 'siti@ayosekolah.id',
          role: AppUserModel.roleSiswa,
          bookmarks: const <String>[],
          createdAt: DateTime(2026, 5, 1),
        ),
      );
      final AuthProvider authProvider = AuthProvider(authService: authService);
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: FirestoreService(forceLocalFallback: true),
      );
      addTearDown(() {
        settingsProvider.dispose();
        authProvider.dispose();
        authService.dispose();
        schoolProvider.dispose();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<SettingsProvider>.value(
              value: settingsProvider,
            ),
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

      // 1. Buka via ikon gerigi di AppBar
      await tester.tap(find.byKey(const Key('profile_settings_appbar_button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_screen')), findsOneWidget);

      // Kembali ke ProfileScreen
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('profile_screen')), findsOneWidget);

      // 2. Buka via kartu/tile Pengaturan Aplikasi
      final Finder menuTile =
          find.byKey(const Key('profile_settings_menu_tile'));
      await tester.scrollUntilVisible(
        menuTile,
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(menuTile);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('settings_screen')), findsOneWidget);
    });
  });

  group('Batch 8A — Switcher Mode Peta (OSM / Bersih / Satelit)', () {
    testWidgets('ZonasiMapWidget mendukung perpindahan layer & sinkron dengan SettingsProvider.defaultMapLayer (enableNetworkTiles=false)', (WidgetTester tester) async {
      final SettingsProvider settingsProvider = SettingsProvider();
      await settingsProvider.initialize();
      addTearDown(settingsProvider.dispose);

      final List<MapLayerType> changedLayers = <MapLayerType>[];
      final List<SchoolModel> sample = lampungSchoolsData.take(2).toList();

      await tester.pumpWidget(
        ChangeNotifierProvider<SettingsProvider>.value(
          value: settingsProvider,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: ZonasiMapWidget(
                userLat: -5.4292,
                userLng: 105.2610,
                schools: sample,
                enableNetworkTiles: false,
                onLayerChanged: changedLayers.add,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tidak memount TileLayer saat enableNetworkTiles=false
      expect(find.byType(TileLayer), findsNothing);

      // Default OSM
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(find.byKey(const Key('zonasi_map_layer_button')), findsOneWidget);

      // Ganti ke Peta Bersih (street)
      await tester.tap(find.byKey(const Key('zonasi_map_layer_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('map_layer_option_street')));
      await tester.pumpAndSettle();
      expect(find.text('© Esri, HERE, Garmin'), findsOneWidget);
      expect(changedLayers.last, MapLayerType.street);

      // Ganti ke Satelit (satellite)
      await tester.tap(find.byKey(const Key('zonasi_map_layer_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('map_layer_option_satellite')));
      await tester.pumpAndSettle();
      expect(find.text('© Esri, Maxar, Earthstar'), findsOneWidget);
      expect(changedLayers.last, MapLayerType.satellite);

      // Ganti kembali ke Peta Jalan (OSM)
      await tester.tap(find.byKey(const Key('zonasi_map_layer_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('map_layer_option_osm')));
      await tester.pumpAndSettle();
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
      expect(changedLayers.last, MapLayerType.osm);

      // Perubahan defaultMapLayer pada SettingsProvider langsung diikuti
      await settingsProvider.setDefaultMapLayer(MapLayerType.satellite);
      await tester.pumpAndSettle();
      expect(find.text('© Esri, Maxar, Earthstar'), findsOneWidget);
    });

    testWidgets('MapLocationPickerScreen mendukung switcher layer peta tanpa HTTP (enableNetworkTiles=false)', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: const MapLocationPickerScreen(enableNetworkTiles: false),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TileLayer), findsNothing);
      expect(find.text('© OpenStreetMap contributors'), findsOneWidget);

      await tester.tap(find.byKey(const Key('map_picker_layer_button')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('map_picker_layer_option_satellite')),
      );
      await tester.pumpAndSettle();
      expect(find.text('© Esri, Maxar, Earthstar'), findsOneWidget);
    });
  });
}
