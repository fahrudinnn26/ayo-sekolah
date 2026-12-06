import 'package:material_ui/material_ui.dart';

/// Transisi halaman geser horizontal mulus yang mengikuti
/// `ThemeData.pageTransitionsTheme` (`CupertinoPageTransitionsBuilder`)
/// untuk navigasi ke `SchoolDetailScreen`, `SettingsScreen`, dan layar turunan.
class AppPageRoute<T> extends MaterialPageRoute<T> {
  AppPageRoute({required super.builder, super.settings});
}

/// Membentuk tag Hero unik untuk foto gedung sekolah agar tidak pernah terjadi
/// duplikasi tag antar tab/daftar (`heroContext` mis. `'home'`).
String schoolHeroTag(String idSchool, String heroContext) =>
    'school_hero_${idSchool}_$heroContext';
