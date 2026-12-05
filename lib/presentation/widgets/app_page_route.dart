import 'package:material_ui/material_ui.dart';

/// Transisi halaman halus (fade + sedikit geser ke atas, 220 ms) yang dipakai
/// untuk navigasi ke `SchoolDetailScreen` dan `SettingsScreen`.
class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({required WidgetBuilder builder, super.settings})
      : super(
          transitionDuration: const Duration(milliseconds: 220),
          reverseTransitionDuration: const Duration(milliseconds: 220),
          pageBuilder: (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
          ) =>
              builder(context),
          transitionsBuilder: (
            BuildContext context,
            Animation<double> animation,
            Animation<double> secondaryAnimation,
            Widget child,
          ) {
            final Animation<double> curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.04),
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        );
}

/// Membentuk tag Hero unik untuk foto gedung sekolah agar tidak pernah terjadi
/// duplikasi tag antar tab/daftar (`heroContext` mis. `'home'`).
String schoolHeroTag(String idSchool, String heroContext) =>
    'school_hero_${idSchool}_$heroContext';
