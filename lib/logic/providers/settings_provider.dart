import 'package:ayo_sekolah/core/constants/map_tile_constants.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// State provider (`ChangeNotifier`) untuk preferensi aplikasi Ayo Sekolah
/// berbasis `shared_preferences`, dengan fallback in-memory yang aman ketika
/// plugin tidak tersedia (misalnya pada lingkungan unit/widget test).
class SettingsProvider extends ChangeNotifier {
  SettingsProvider({
    SharedPreferences? preferences,
    ThemeMode initialThemeMode = ThemeMode.system,
    MapLayerType initialDefaultMapLayer = MapTileConstants.defaultLayer,
    bool initialHasSeenOnboarding = false,
    Iterable<String> initialSeenTutorialUids = const <String>[],
  })  : _prefs = preferences,
        _themeMode = initialThemeMode,
        _defaultMapLayer = initialDefaultMapLayer,
        _hasSeenOnboarding = initialHasSeenOnboarding,
        _seenTutorialUids = initialSeenTutorialUids
            .map((String uid) => uid.trim())
            .where((String uid) => uid.isNotEmpty)
            .toSet() {
    if (_prefs != null) {
      _readFromPreferences(_prefs!);
      _isLoaded = true;
    }
  }

  /// Kunci penyimpanan `ThemeMode` di `SharedPreferences`.
  static const String themeModeStorageKey = 'ayo_sekolah_theme_mode';

  /// Kunci penyimpanan `MapLayerType` default di `SharedPreferences`.
  static const String defaultMapLayerStorageKey =
      'ayo_sekolah_default_map_layer';

  /// Kunci penyimpanan status onboarding (untuk digunakan pada Batch 8B).
  static const String hasSeenOnboardingStorageKey =
      'ayo_sekolah_has_seen_onboarding';

  /// Kunci penyimpanan daftar UID akun yang sudah melihat tutorial interaktif.
  static const String seenTutorialUidsStorageKey = 'seen_app_tutorial_uids';

  SharedPreferences? _prefs;
  ThemeMode _themeMode;
  MapLayerType _defaultMapLayer;
  bool _hasSeenOnboarding;
  Set<String> _seenTutorialUids;
  bool _requestReplayTutorial = false;
  bool _isLoaded = false;
  bool _isUsingInMemoryFallback = false;
  bool _isDisposed = false;

  // Guard agar pemuatan async awal tidak menimpa perubahan terbaru dari user.
  bool _themeModeDirty = false;
  bool _defaultMapLayerDirty = false;
  bool _hasSeenOnboardingDirty = false;
  final Set<String> _dirtyAddedTutorialUids = <String>{};
  final Set<String> _dirtyRemovedTutorialUids = <String>{};

  /// Mode tema aktif aplikasi (`ThemeMode.system`, `light`, atau `dark`).
  ThemeMode get themeMode => _themeMode;

  /// Tampilan layer peta bawaan aplikasi (`osm`, `street`, atau `satellite`).
  MapLayerType get defaultMapLayer => _defaultMapLayer;

  /// Menandakan apakah pengguna sudah melihat layar onboarding (Batch 8B).
  bool get hasSeenOnboarding => _hasSeenOnboarding;

  /// Daftar UID akun (read-only) yang telah menyelesaikan/melewati tutorial.
  Set<String> get seenTutorialUids =>
      Set<String>.unmodifiable(_seenTutorialUids);

  /// Flag satu kali pakai agar `MainNavigationScreen` langsung kembali ke
  /// Beranda dan memutar ulang tur sorot interaktif.
  bool get requestReplayTutorial => _requestReplayTutorial;

  /// Bernilai `true` setelah inisialisasi awal selesai dijalankan.
  bool get isLoaded => _isLoaded;

  /// Bernilai `true` jika berjalan pada mode fallback in-memory (tanpa disk).
  bool get isUsingInMemoryFallback => _isUsingInMemoryFallback;

  /// Label ringkas Bahasa Indonesia untuk [themeMode] aktif.
  String get themeModeLabel => labelForThemeMode(_themeMode);

  /// Mengembalikan label Bahasa Indonesia untuk [mode].
  static String labelForThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Terang';
      case ThemeMode.dark:
        return 'Gelap';
      case ThemeMode.system:
        return 'Ikuti Sistem';
    }
  }

  /// Mengonversi [ThemeMode] ke string penyimpanan.
  static String serializeThemeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  /// Mengonversi string penyimpanan ke [ThemeMode] (default `ThemeMode.system`).
  static ThemeMode parseThemeMode(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  /// Memuat preferensi tersimpan dari `SharedPreferences` secara aman.
  ///
  /// Apabila `SharedPreferences` gagal diinisialisasi (misal pada test tanpa
  /// mock channel), provider tetap aktif menggunakan state in-memory.
  Future<void> initialize() async {
    try {
      final SharedPreferences prefs =
          _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      _isUsingInMemoryFallback = false;
      _readFromPreferences(prefs);
    } catch (error) {
      _isUsingInMemoryFallback = true;
      debugPrint(
        'SettingsProvider berjalan pada mode in-memory fallback: $error',
      );
    } finally {
      _isLoaded = true;
      _notifySafely();
    }
  }

  void _readFromPreferences(SharedPreferences prefs) {
    if (!_themeModeDirty) {
      final String? storedTheme = prefs.getString(themeModeStorageKey);
      if (storedTheme != null) {
        _themeMode = parseThemeMode(storedTheme);
      }
    }
    if (!_defaultMapLayerDirty) {
      final String? storedLayer = prefs.getString(defaultMapLayerStorageKey);
      if (storedLayer != null) {
        _defaultMapLayer = MapLayerType.fromStorageKey(storedLayer);
      }
    }
    if (!_hasSeenOnboardingDirty) {
      final bool? storedOnboarding = prefs.getBool(hasSeenOnboardingStorageKey);
      if (storedOnboarding != null) {
        _hasSeenOnboarding = storedOnboarding;
      }
    }
    final List<String>? storedTutorialUids =
        prefs.getStringList(seenTutorialUidsStorageKey);
    if (storedTutorialUids != null) {
      _seenTutorialUids = <String>{
        ...storedTutorialUids
            .map((String uid) => uid.trim())
            .where((String uid) => uid.isNotEmpty),
        ..._dirtyAddedTutorialUids,
      }..removeAll(_dirtyRemovedTutorialUids);
    }
  }

  Future<SharedPreferences?> _ensurePrefsSafely() async {
    if (_prefs != null) return _prefs;
    if (_isUsingInMemoryFallback) return null;
    try {
      _prefs = await SharedPreferences.getInstance();
      return _prefs;
    } catch (_) {
      _isUsingInMemoryFallback = true;
      return null;
    }
  }

  /// Mengubah dan menyimpan [ThemeMode] aplikasi secara real-time.
  Future<void> setThemeMode(ThemeMode mode) async {
    _themeModeDirty = true;
    final bool changed = _themeMode != mode;
    _themeMode = mode;
    if (changed) {
      _notifySafely();
    }

    final SharedPreferences? prefs = await _ensurePrefsSafely();
    if (prefs == null) return;
    try {
      await prefs.setString(themeModeStorageKey, serializeThemeMode(mode));
    } catch (error) {
      debugPrint('Gagal menyimpan preferensi themeMode: $error');
    }
  }

  /// Mengubah dan menyimpan tampilan layer peta default ([MapLayerType]).
  Future<void> setDefaultMapLayer(MapLayerType layer) async {
    _defaultMapLayerDirty = true;
    final bool changed = _defaultMapLayer != layer;
    _defaultMapLayer = layer;
    if (changed) {
      _notifySafely();
    }

    final SharedPreferences? prefs = await _ensurePrefsSafely();
    if (prefs == null) return;
    try {
      await prefs.setString(defaultMapLayerStorageKey, layer.storageKey);
    } catch (error) {
      debugPrint('Gagal menyimpan preferensi defaultMapLayer: $error');
    }
  }

  /// Mengubah dan menyimpan status apakah pengguna telah melihat onboarding.
  Future<void> setHasSeenOnboarding(bool seen) async {
    _hasSeenOnboardingDirty = true;
    final bool changed = _hasSeenOnboarding != seen;
    _hasSeenOnboarding = seen;
    if (changed) {
      _notifySafely();
    }

    final SharedPreferences? prefs = await _ensurePrefsSafely();
    if (prefs == null) return;
    try {
      await prefs.setBool(hasSeenOnboardingStorageKey, seen);
    } catch (error) {
      debugPrint('Gagal menyimpan preferensi hasSeenOnboarding: $error');
    }
  }

  /// Menandai onboarding sudah dilihat (`hasSeenOnboarding = true`).
  Future<void> completeOnboarding() => setHasSeenOnboarding(true);

  /// Mengembalikan `true` jika akun dengan [uid] sudah pernah melihat atau
  /// melewati tutorial interaktif aplikasi; `false` jika baru pertama masuk.
  bool hasSeenTutorialForUser(String uid) {
    final String normalized = uid.trim();
    if (normalized.isEmpty) return true;
    return _seenTutorialUids.contains(normalized);
  }

  /// Menandai akun [uid] telah menyelesaikan atau melewati tutorial interaktif
  /// sehingga login berikutnya pada akun yang sama tidak menampilkannya lagi.
  Future<void> markTutorialSeenForUser(String uid) async {
    final String normalized = uid.trim();
    if (normalized.isEmpty) return;

    _dirtyRemovedTutorialUids.remove(normalized);
    _dirtyAddedTutorialUids.add(normalized);
    final bool changed = _seenTutorialUids.add(normalized);
    if (changed) {
      _notifySafely();
    }

    await _persistSeenTutorialUids();
  }

  /// Mereset status tutorial akun [uid] agar dapat tampil ulang otomatis saat
  /// diperlukan.
  Future<void> resetTutorialForUser(String uid) async {
    final String normalized = uid.trim();
    if (normalized.isEmpty) return;

    _dirtyAddedTutorialUids.remove(normalized);
    _dirtyRemovedTutorialUids.add(normalized);
    final bool changed = _seenTutorialUids.remove(normalized);
    if (changed) {
      _notifySafely();
    }

    await _persistSeenTutorialUids();
  }

  /// Memicu pemutaran ulang tutorial interaktif lintas 4 tab (6 langkah)
  /// secara instan (misal dari tombol **Ulangi Tutorial Aplikasi** di
  /// Profil/Pengaturan).
  void triggerReplayTutorial() {
    _requestReplayTutorial = true;
    _notifySafely();
  }

  /// Mengonsumsi flag [requestReplayTutorial] setelah tur mulai diputar.
  void consumeReplayTutorialRequest({bool notify = true}) {
    if (!_requestReplayTutorial) return;
    _requestReplayTutorial = false;
    if (notify) {
      _notifySafely();
    }
  }

  Future<void> _persistSeenTutorialUids() async {
    final SharedPreferences? prefs = await _ensurePrefsSafely();
    if (prefs == null) return;
    try {
      final List<String> serialized = _seenTutorialUids.toList()..sort();
      await prefs.setStringList(seenTutorialUidsStorageKey, serialized);
    } catch (error) {
      debugPrint('Gagal menyimpan status tutorial per akun: $error');
    }
  }

  void _notifySafely() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
