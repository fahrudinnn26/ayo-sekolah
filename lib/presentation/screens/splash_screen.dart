import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/onboarding_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_logo_widget.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Durasi total splash screen (animasi masuk + jeda singkat).
const Duration kSplashDuration = Duration(milliseconds: 1200);

/// Splash screen animasi: latar gradien Deep Emerald, logo resmi dengan
/// `FadeTransition` + `ScaleTransition`, judul, dan subjudul.
///
/// Setelah [kSplashDuration] otomatis bertransisi ke [OnboardingScreen]
/// (jika belum pernah dilihat) atau langsung ke layar yang dibangun oleh
/// [nextBuilder] (`AuthGate`). Memakai `AnimationController` (bukan `Timer`)
/// sehingga tidak meninggalkan *pending timer* pada widget test.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.nextBuilder});

  /// Pembangun layar tujuan utama setelah splash/onboarding (`AuthGate`).
  final WidgetBuilder nextBuilder;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<double> _textFade;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: kSplashDuration);
    _fade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
    );
    _scale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutBack),
      ),
    );
    _textFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.35, 0.8, curve: Curves.easeOut),
    );
    _controller.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) {
        _goNext();
      }
    });
    _controller.forward();
  }

  void _goNext() {
    if (!mounted) return;
    final bool hasSeenOnboarding =
        context.read<SettingsProvider>().hasSeenOnboarding;
    final Widget next = hasSeenOnboarding
        ? widget.nextBuilder(context)
        : OnboardingScreen(nextBuilder: widget.nextBuilder);
    Navigator.of(context).pushReplacement(fadeRoute<void>(next));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      key: const Key('splash_screen'),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFF065F46), Color(0xFF047857)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  FadeTransition(
                    opacity: _fade,
                    child: ScaleTransition(
                      scale: _scale,
                      child: const AppLogoWidget(size: 112),
                    ),
                  ),
                  const SizedBox(height: 28),
                  FadeTransition(
                    opacity: _textFade,
                    child: Column(
                      children: <Widget>[
                        Text(
                          'Ayo Sekolah',
                          textAlign: TextAlign.center,
                          style: textTheme.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Radar Zonasi & Simulasi PPDB Provinsi Lampung',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyMedium?.copyWith(
                            color: const Color(0xFFD1FAE5),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Rute transisi fade halus (dipakai splash & onboarding).
Route<T> fadeRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 350),
    reverseTransitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
    ) =>
        page,
    transitionsBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child,
    ) =>
        FadeTransition(opacity: animation, child: child),
  );
}
