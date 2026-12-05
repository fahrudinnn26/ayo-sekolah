import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/splash_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Data satu slide onboarding.
class OnboardingSlideData {
  const OnboardingSlideData({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

/// Tiga slide perdana onboarding Ayo Sekolah.
const List<OnboardingSlideData> kOnboardingSlides = <OnboardingSlideData>[
  OnboardingSlideData(
    icon: Icons.radar_rounded,
    title: 'Radar Zonasi Se-Lampung',
    description:
        'Jelajahi sekolah di 15 Kab/Kota Lampung lengkap dengan peta '
        'OpenStreetMap & satelit plus radius zonasi 800 m dan 1.500 m.',
  ),
  OnboardingSlideData(
    icon: Icons.alt_route_rounded,
    title: 'Smart Multi-Pathway Advisor',
    description:
        'Bandingkan sekolah secara objektif dan hitung peluang terbaik di '
        '4 jalur PPDB (Zonasi, Prestasi, Afirmasi, Mutasi).',
  ),
  OnboardingSlideData(
    icon: Icons.fact_check_rounded,
    title: 'Simulasi PPDB Sandbox',
    description:
        'Rencanakan dokumen, pantau tahapan pendaftaran, dan terima catatan '
        'verifikasi operator sekolah secara real-time.',
  ),
];

/// Layar onboarding 3 slide dengan `PageView`, indikator titik animasi,
/// tombol **Lewati** dan **Lanjut / Mulai Sekarang**.
///
/// - Mode awal ([isReplay] `false`): setelah selesai/dilewati menyimpan
///   `hasSeenOnboarding = true` lalu menuju layar dari [nextBuilder].
/// - Mode replay ([isReplay] `true`, dari Pengaturan): hanya menutup layar.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    this.nextBuilder,
    this.isReplay = false,
  });

  final WidgetBuilder? nextBuilder;
  final bool isReplay;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  bool _isFinishing = false;

  bool get _isLastPage => _currentPage == kOnboardingSlides.length - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (_isFinishing) return;
    _isFinishing = true;
    final NavigatorState navigator = Navigator.of(context);
    final SettingsProvider settings = context.read<SettingsProvider>();
    final WidgetBuilder? nextBuilder = widget.nextBuilder;

    if (widget.isReplay) {
      navigator.pop();
      return;
    }

    await settings.completeOnboarding();
    if (!mounted) return;
    if (nextBuilder != null) {
      navigator.pushReplacement(fadeRoute<void>(nextBuilder(context)));
    } else if (navigator.canPop()) {
      navigator.pop();
    }
  }

  void _next() {
    if (_isLastPage) {
      _finish();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return Scaffold(
      key: const Key('onboarding_screen'),
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 0),
                child: TextButton(
                  key: const Key('onboarding_skip_button'),
                  onPressed: _finish,
                  child: const Text('Lewati'),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                key: const Key('onboarding_page_view'),
                controller: _pageController,
                itemCount: kOnboardingSlides.length,
                onPageChanged: (int index) {
                  setState(() => _currentPage = index);
                },
                itemBuilder: (BuildContext context, int index) {
                  return _OnboardingSlide(
                    key: Key('onboarding_slide_$index'),
                    data: kOnboardingSlides[index],
                  );
                },
              ),
            ),
            Row(
              key: const Key('onboarding_indicator'),
              mainAxisAlignment: MainAxisAlignment.center,
              children: List<Widget>.generate(kOnboardingSlides.length, (int i) {
                final bool active = i == _currentPage;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  width: active ? 26 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: active
                        ? colorScheme.primary
                        : colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(8),
                  ),
                );
              }),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              child: SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  key: const Key('onboarding_next_button'),
                  onPressed: _next,
                  child: Text(_isLastPage ? 'Mulai Sekarang' : 'Lanjut'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingSlide extends StatelessWidget {
  const _OnboardingSlide({super.key, required this.data});

  final OnboardingSlideData data;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: MediaQuery.sizeOf(context).height * 0.5,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 148,
              height: 148,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[Color(0xFF065F46), Color(0xFF10B981)],
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Color(0x33065F46),
                    blurRadius: 24,
                    offset: Offset(0, 12),
                  ),
                ],
              ),
              child: Icon(data.icon, size: 72, color: Colors.white),
            ),
            const SizedBox(height: 36),
            Text(
              data.title,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              data.description,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
