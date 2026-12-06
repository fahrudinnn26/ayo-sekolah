import 'dart:math' as math;

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/presentation/widgets/premium_icon_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Data satu langkah pada tur sorot interaktif ([InteractiveTutorialOverlay]).
class TutorialStepData {
  const TutorialStepData({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    this.targetKey,
    this.tabIndex,
    this.tabLabel,
    this.highlightPadding = const EdgeInsets.all(6),
    this.highlightRadius = 14,
  });

  /// Pengenal singkat langkah (berguna untuk key/pengujian).
  final String id;

  /// Judul ringkas ramah orang awam.
  final String title;

  /// Penjelasan 1–2 kalimat pendek tanpa jargon teknis.
  final String description;

  /// Ikon tematik pada kartu penjelasan.
  final IconData icon;

  /// `GlobalKey` widget nyata di layar yang akan disorot lubang *spotlight*.
  /// Jika `null` atau belum terukur, kartu penjelasan tampil terpusat rapi.
  final GlobalKey? targetKey;

  /// Indeks tab navigasi utama (`0` Beranda, `1` Bandingkan, `2` Simulasi,
  /// `3` Profil) yang otomatis diaktifkan saat langkah ini ditampilkan.
  final int? tabIndex;

  /// Label singkat tab aktif untuk ditampilkan pada badge langkah (opsional).
  final String? tabLabel;

  /// Ruang tambahan di sekeliling kotak target yang disorot.
  final EdgeInsets highlightPadding;

  /// Radius sudut membulat lubang *spotlight*.
  final double highlightRadius;
}

/// Membentuk 6 langkah tur sorot interaktif lintas 4 tab aplikasi **Ayo Sekolah**.
List<TutorialStepData> buildDefaultAppTutorialSteps({
  GlobalKey? searchFilterKey,
  GlobalKey? viewModeToggleKey,
  GlobalKey? firstSchoolCardKey,
  GlobalKey? compareTabKey,
  GlobalKey? sandboxTabKey,
  GlobalKey? profileTabKey,
}) {
  return <TutorialStepData>[
    TutorialStepData(
      id: 'search_region',
      title: 'Cari & Filter 15 Kab/Kota',
      description:
          'Ketik nama sekolah, pilih jenjang, atau ganti wilayah kabupaten di sini untuk mencari sekolah tujuanmu.',
      icon: Icons.search_rounded,
      targetKey: searchFilterKey,
      tabIndex: 0,
      tabLabel: 'Tab Beranda',
      highlightPadding: const EdgeInsets.all(6),
      highlightRadius: 16,
    ),
    TutorialStepData(
      id: 'map_toggle',
      title: 'Peta & Radius Jarak',
      description:
          'Ketuk tombol Peta untuk melihat lokasi sekolah di sekitarmu lengkap dengan lingkaran jarak 800 m dan 1,5 km.',
      icon: Icons.map_rounded,
      targetKey: viewModeToggleKey,
      tabIndex: 0,
      tabLabel: 'Tab Beranda',
      highlightPadding: const EdgeInsets.all(5),
      highlightRadius: 14,
    ),
    TutorialStepData(
      id: 'quick_peek',
      title: 'Tekan Tahan untuk Menu Cepat',
      description:
          'Tekan tahan kartu sekolah mana saja untuk melihat pratinjau cepat, rute Maps, atau langsung bandingkan.',
      icon: Icons.touch_app_rounded,
      targetKey: firstSchoolCardKey,
      tabIndex: 0,
      tabLabel: 'Tab Beranda',
      highlightPadding: const EdgeInsets.all(4),
      highlightRadius: 18,
    ),
    TutorialStepData(
      id: 'compare_tab',
      title: 'Bandingkan & Cek Peluang',
      description:
          'Pilih hingga 2 sekolah lalu masukkan nilai rapormu untuk melihat skor kecocokan di jalur Zonasi, Prestasi, Afirmasi, dan Mutasi.',
      icon: Icons.compare_arrows_rounded,
      targetKey: compareTabKey,
      tabIndex: 1,
      tabLabel: 'Tab Bandingkan',
      highlightPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      highlightRadius: 16,
    ),
    TutorialStepData(
      id: 'sandbox_tab',
      title: 'Latihan Daftar & Cek Berkas',
      description:
          'Buat simulasi pendaftaran, centang kelengkapan berkas, dan pantau catatan verifikasi dari operator sekolah.',
      icon: Icons.assignment_turned_in_rounded,
      targetKey: sandboxTabKey,
      tabIndex: 2,
      tabLabel: 'Tab Simulasi',
      highlightPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      highlightRadius: 16,
    ),
    TutorialStepData(
      id: 'profile_tab',
      title: 'Profil, Level Lencana & Pengaturan',
      description:
          'Lengkapi data akademik atau daftar anak dan simpan titik rumah di sini agar semuanya terisi otomatis. Kamu juga bisa naik level dan atur tema gelap!',
      icon: Icons.person_rounded,
      targetKey: profileTabKey,
      tabIndex: 3,
      tabLabel: 'Tab Profil',
      highlightPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      highlightRadius: 16,
    ),
  ];
}

/// Menampilkan [InteractiveTutorialOverlay] langsung pada [Overlay] terdekat
/// dan mengembalikan [OverlayEntry] agar pemanggil dapat membersihkannya bila
/// layar di-*dispose* lebih awal.
OverlayEntry? insertInteractiveTutorialOverlay(
  BuildContext context, {
  required List<TutorialStepData> steps,
  ValueChanged<int>? onSelectTab,
  VoidCallback? onComplete,
  VoidCallback? onSkip,
  VoidCallback? onRemoved,
}) {
  if (steps.isEmpty) return null;
  final OverlayState? overlayState = Overlay.maybeOf(context, rootOverlay: true);
  if (overlayState == null) return null;

  OverlayEntry? entry;
  bool removed = false;

  void removeEntry() {
    if (removed) return;
    removed = true;
    if (entry != null && entry!.mounted) {
      entry!.remove();
    }
    entry = null;
    onRemoved?.call();
  }

  entry = OverlayEntry(
    builder: (BuildContext overlayContext) {
      return InteractiveTutorialOverlay(
        steps: steps,
        onSelectTab: onSelectTab,
        onComplete: onComplete,
        onSkip: onSkip,
        onDismissed: removeEntry,
      );
    },
  );

  overlayState.insert(entry!);
  return entry;
}

/// Overlay tur sorot interaktif kustom yang ringan dan bebas dependensi pihak
/// ketiga.
///
/// Menggunakan [CustomPainter] lubang sorot (*spotlight cutout*) dengan
/// animasi transisi lembut (`AnimationController` terbatas sehingga aman untuk
/// `flutter test` tanpa *pending timer*). Jika target [GlobalKey] belum
/// terukur atau berada di luar layar sempit, kartu panduan otomatis jatuh ke
/// posisi terpusat yang rapi.
class InteractiveTutorialOverlay extends StatefulWidget {
  const InteractiveTutorialOverlay({
    super.key,
    required this.steps,
    this.onSelectTab,
    this.onComplete,
    this.onSkip,
    this.onDismissed,
    this.fadeDuration = const Duration(milliseconds: 200),
    this.transitionDuration = const Duration(milliseconds: 240),
  });

  /// Daftar langkah tur yang akan ditampilkan berurutan.
  final List<TutorialStepData> steps;

  /// Callback opsional untuk otomatis memindahkan tab aktif sesuai
  /// [TutorialStepData.tabIndex] pada langkah yang sedang dijelaskan.
  final ValueChanged<int>? onSelectTab;

  /// Dipanggil saat pengguna menekan tombol **Mulai Jelajah** di langkah akhir.
  final VoidCallback? onComplete;

  /// Dipanggil saat pengguna menekan tombol **Lewati**.
  final VoidCallback? onSkip;

  /// Dipanggil setelah animasi keluar selesai agar pemanggil menghapus overlay.
  final VoidCallback? onDismissed;

  /// Durasi animasi fade masuk/keluar overlay.
  final Duration fadeDuration;

  /// Durasi animasi perpindahan lubang *spotlight* & posisi kartu antar langkah.
  final Duration transitionDuration;

  @override
  State<InteractiveTutorialOverlay> createState() =>
      _InteractiveTutorialOverlayState();
}

class _InteractiveTutorialOverlayState extends State<InteractiveTutorialOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _fadeController;
  late final AnimationController _spotlightController;

  int _currentIndex = 0;
  bool _isDismissing = false;
  Rect? _fromRect;
  Rect? _targetRect;
  double _fromRadius = 14;
  double _targetRadius = 14;

  TutorialStepData get _activeStep => widget.steps[_currentIndex];
  bool get _isFirstStep => _currentIndex <= 0;
  bool get _isLastStep => _currentIndex >= widget.steps.length - 1;

  @override
  void initState() {
    super.initState();
    _fadeController = AnimationController(
      vsync: this,
      duration: widget.fadeDuration,
      reverseDuration: const Duration(milliseconds: 150),
    );
    _spotlightController = AnimationController(
      vsync: this,
      duration: widget.transitionDuration,
      value: 1.0,
    );

    _fadeController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.steps.isEmpty) return;
      final int? initialTab = _activeStep.tabIndex;
      if (initialTab != null && widget.onSelectTab != null) {
        widget.onSelectTab!(initialTab);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _measureActiveTarget(animate: false);
        });
        return;
      }
      _measureActiveTarget(animate: false);
    });
  }

  @override
  void didUpdateWidget(covariant InteractiveTutorialOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_currentIndex >= widget.steps.length && widget.steps.isNotEmpty) {
      _currentIndex = widget.steps.length - 1;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _measureActiveTarget(animate: false);
    });
  }

  @override
  void dispose() {
    _fadeController.dispose();
    _spotlightController.dispose();
    super.dispose();
  }

  Rect? _resolveStepRect(TutorialStepData step, Size screenSize) {
    final BuildContext? targetContext = step.targetKey?.currentContext;
    if (targetContext == null) return null;

    final RenderObject? targetObject = targetContext.findRenderObject();
    if (targetObject is! RenderBox ||
        !targetObject.attached ||
        !targetObject.hasSize) {
      return null;
    }

    final Size size = targetObject.size;
    if (size.width <= 0 || size.height <= 0) return null;

    final RenderObject? myRenderObject = context.findRenderObject();
    final Offset topLeft = targetObject.localToGlobal(
      Offset.zero,
      ancestor: myRenderObject is RenderBox && myRenderObject.attached
          ? myRenderObject
          : null,
    );

    if (!topLeft.dx.isFinite || !topLeft.dy.isFinite) return null;

    final Rect raw = topLeft & size;
    final Rect viewport = Offset.zero & screenSize;
    if (!raw.overlaps(viewport)) return null;

    final EdgeInsets pad = step.highlightPadding;
    final double left = (raw.left - pad.left).clamp(4.0, screenSize.width - 4);
    final double top = (raw.top - pad.top).clamp(4.0, screenSize.height - 4);
    final double right =
        (raw.right + pad.right).clamp(left + 8, screenSize.width - 4);
    final double bottom =
        (raw.bottom + pad.bottom).clamp(top + 8, screenSize.height - 4);

    final Rect padded = Rect.fromLTRB(left, top, right, bottom);
    if (padded.width < 12 || padded.height < 12) return null;
    return padded;
  }

  void _measureActiveTarget({required bool animate}) {
    if (!mounted || widget.steps.isEmpty) return;
    final Size screenSize = MediaQuery.sizeOf(context);
    final Rect? measured = _resolveStepRect(_activeStep, screenSize);
    final double nextRadius = _activeStep.highlightRadius;

    if (!animate) {
      setState(() {
        _fromRect = measured;
        _targetRect = measured;
        _fromRadius = nextRadius;
        _targetRadius = nextRadius;
      });
      _spotlightController.value = 1.0;
      return;
    }

    setState(() {
      _fromRect = _currentAnimatedRect() ?? measured;
      _targetRect = measured;
      _fromRadius = _targetRadius;
      _targetRadius = nextRadius;
    });
    _spotlightController.forward(from: 0.0);
  }

  Rect? _currentAnimatedRect() {
    if (_targetRect == null) return null;
    if (_fromRect == null) return _targetRect;
    final double t = Curves.easeOutCubic.transform(_spotlightController.value);
    return Rect.lerp(_fromRect, _targetRect, t);
  }

  void _goToStep(int nextIndex) {
    if (_isDismissing) return;
    if (nextIndex < 0 || nextIndex >= widget.steps.length) return;
    final int? previousTab = _activeStep.tabIndex;
    final int? nextTab = widget.steps[nextIndex].tabIndex;

    setState(() {
      _currentIndex = nextIndex;
    });

    if (nextTab != null && widget.onSelectTab != null) {
      widget.onSelectTab!(nextTab);
    }

    if (nextTab != previousTab && widget.onSelectTab != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _measureActiveTarget(animate: true);
      });
    } else {
      _measureActiveTarget(animate: true);
    }
  }

  void _handleNext() {
    if (_isDismissing) return;
    HapticFeedback.selectionClick();
    if (_isLastStep) {
      _dismiss(skipped: false);
      return;
    }
    _goToStep(_currentIndex + 1);
  }

  void _handlePrevious() {
    if (_isDismissing || _isFirstStep) return;
    HapticFeedback.selectionClick();
    _goToStep(_currentIndex - 1);
  }

  void _handleSkip() {
    if (_isDismissing) return;
    HapticFeedback.selectionClick();
    _dismiss(skipped: true);
  }

  Future<void> _dismiss({required bool skipped}) async {
    if (_isDismissing) return;
    _isDismissing = true;

    if (skipped) {
      widget.onSkip?.call();
    } else {
      widget.onComplete?.call();
    }

    try {
      await _fadeController.reverse();
    } catch (_) {
      // Aman bila controller sudah di-dispose sebelum animasi selesai.
    }
    if (mounted) {
      widget.onDismissed?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.steps.isEmpty) return const SizedBox.shrink();

    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);
    final MediaQueryData media = MediaQuery.of(context);
    final Size screenSize = media.size;
    final EdgeInsets safePadding = media.padding;

    final TutorialStepData step = _activeStep;
    final Rect? target = _targetRect;

    // Tentukan penempatan kartu panduan (bawah / atas / fallback terpusat).
    const double horizontalMargin = 16;
    const double gapFromHole = 14;
    const double minComfortSpace = 210;
    final double cardMaxWidth =
        math.min(400, math.max(240, screenSize.width - horizontalMargin * 2));
    final double cardLeft = ((screenSize.width - cardMaxWidth) / 2)
        .clamp(horizontalMargin, screenSize.width - horizontalMargin);

    final _TooltipPlacement placement;
    double? topPosition;
    double? bottomPosition;
    double availableHeight =
        screenSize.height - safePadding.top - safePadding.bottom - 32;

    if (target == null) {
      placement = _TooltipPlacement.centered;
    } else {
      final double spaceAbove = target.top - safePadding.top - gapFromHole - 12;
      final double spaceBelow =
          (screenSize.height - safePadding.bottom) - target.bottom - gapFromHole - 12;

      if (spaceBelow >= minComfortSpace && spaceBelow >= spaceAbove) {
        placement = _TooltipPlacement.below;
        topPosition = target.bottom + gapFromHole;
        availableHeight = math.max(150, spaceBelow);
      } else if (spaceAbove >= minComfortSpace) {
        placement = _TooltipPlacement.above;
        bottomPosition = (screenSize.height - target.top) + gapFromHole;
        availableHeight = math.max(150, spaceAbove);
      } else {
        placement = _TooltipPlacement.centered;
      }
    }

    final Widget tooltipCard = _TutorialTooltipCard(
      key: const Key('tutorial_tooltip_card'),
      step: step,
      stepIndex: _currentIndex,
      totalSteps: widget.steps.length,
      isFirstStep: _isFirstStep,
      isLastStep: _isLastStep,
      isDark: isDark,
      maxHeight: math.max(
        150,
        availableHeight - (placement == _TooltipPlacement.centered ? 0 : 10),
      ),
      onSkip: _handleSkip,
      onPrevious: _handlePrevious,
      onNext: _handleNext,
    );

    final Color scrimColor = isDark
        ? const Color(0xFF020617).withValues(alpha: 0.80)
        : const Color(0xFF0F172A).withValues(alpha: 0.72);
    final Color ringColor =
        isDark ? colorScheme.primary : const Color(0xFF34D399);

    return Semantics(
      namesRoute: true,
      label:
          'Tutorial aplikasi langkah ${_currentIndex + 1} dari ${widget.steps.length}: ${step.title}',
      child: FadeTransition(
        opacity: CurvedAnimation(
          parent: _fadeController,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        ),
        child: Material(
          key: const Key('interactive_tutorial_overlay'),
          type: MaterialType.transparency,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // 1. Lapisan gelap berlubang (spotlight cutout) yang menahan ketukan
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: AnimatedBuilder(
                  animation: _spotlightController,
                  builder: (BuildContext context, Widget? _) {
                    final double t = Curves.easeOutCubic
                        .transform(_spotlightController.value);
                    final Rect? hole = _currentAnimatedRect();
                    final double radius =
                        _fromRadius + (_targetRadius - _fromRadius) * t;
                    return CustomPaint(
                      key: const Key('tutorial_spotlight_painter'),
                      size: screenSize,
                      painter: _SpotlightScrimPainter(
                        holeRect: hole,
                        holeRadius: radius,
                        scrimColor: scrimColor,
                        ringColor: ringColor,
                      ),
                    );
                  },
                ),
              ),

              // 2. Kartu panduan beranimasi halus (atau fallback terpusat)
              if (placement == _TooltipPlacement.centered)
                Positioned.fill(
                  key: const Key('tutorial_centered_fallback'),
                  child: SafeArea(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: horizontalMargin,
                          vertical: 16,
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: cardMaxWidth),
                          child: tooltipCard,
                        ),
                      ),
                    ),
                  ),
                )
              else
                AnimatedPositioned(
                  duration: widget.transitionDuration,
                  curve: Curves.easeOutCubic,
                  left: cardLeft,
                  width: cardMaxWidth,
                  top: topPosition,
                  bottom: bottomPosition,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      if (placement == _TooltipPlacement.below &&
                          target != null)
                        _SpotlightPointerArrow(
                          pointUp: true,
                          targetCenterX: target.center.dx - cardLeft,
                          cardWidth: cardMaxWidth,
                          color: theme.cardColor,
                        ),
                      tooltipCard,
                      if (placement == _TooltipPlacement.above &&
                          target != null)
                        _SpotlightPointerArrow(
                          pointUp: false,
                          targetCenterX: target.center.dx - cardLeft,
                          cardWidth: cardMaxWidth,
                          color: theme.cardColor,
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _TooltipPlacement { above, below, centered }

class _SpotlightScrimPainter extends CustomPainter {
  const _SpotlightScrimPainter({
    required this.holeRect,
    required this.holeRadius,
    required this.scrimColor,
    required this.ringColor,
  });

  final Rect? holeRect;
  final double holeRadius;
  final Color scrimColor;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Path backgroundPath = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final Paint scrimPaint = Paint()
      ..color = scrimColor
      ..style = PaintingStyle.fill;

    final Rect? rect = holeRect;
    if (rect == null) {
      canvas.drawPath(backgroundPath, scrimPaint);
      return;
    }

    final RRect roundedHole = RRect.fromRectAndRadius(
      rect,
      Radius.circular(holeRadius),
    );
    final Path holePath = Path()..addRRect(roundedHole);
    final Path cutoutPath = Path.combine(
      PathOperation.difference,
      backgroundPath,
      holePath,
    );
    canvas.drawPath(cutoutPath, scrimPaint);

    // Pendar halus di sekeliling area sorotan
    final Paint glowPaint = Paint()
      ..color = ringColor.withValues(alpha: 0.34)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.0;
    canvas.drawRRect(roundedHole.inflate(1.5), glowPaint);

    final Paint ringPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawRRect(roundedHole, ringPaint);
  }

  @override
  bool shouldRepaint(covariant _SpotlightScrimPainter oldDelegate) {
    return oldDelegate.holeRect != holeRect ||
        oldDelegate.holeRadius != holeRadius ||
        oldDelegate.scrimColor != scrimColor ||
        oldDelegate.ringColor != ringColor;
  }
}

class _SpotlightPointerArrow extends StatelessWidget {
  const _SpotlightPointerArrow({
    required this.pointUp,
    required this.targetCenterX,
    required this.cardWidth,
    required this.color,
  });

  final bool pointUp;
  final double targetCenterX;
  final double cardWidth;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const double arrowWidth = 18;
    const double arrowHeight = 9;
    final double clampedLeft = (targetCenterX - arrowWidth / 2)
        .clamp(22.0, math.max(22.0, cardWidth - 22.0 - arrowWidth));

    return SizedBox(
      height: arrowHeight,
      child: Stack(
        children: <Widget>[
          Positioned(
            left: clampedLeft,
            top: 0,
            child: CustomPaint(
              size: const Size(arrowWidth, arrowHeight),
              painter: _TriangleArrowPainter(color: color, pointUp: pointUp),
            ),
          ),
        ],
      ),
    );
  }
}

class _TriangleArrowPainter extends CustomPainter {
  const _TriangleArrowPainter({
    required this.color,
    required this.pointUp,
  });

  final Color color;
  final bool pointUp;

  @override
  void paint(Canvas canvas, Size size) {
    final Path path = Path();
    if (pointUp) {
      path
        ..moveTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close();
    } else {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width / 2, size.height)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TriangleArrowPainter oldDelegate) {
    return oldDelegate.color != color || oldDelegate.pointUp != pointUp;
  }
}

class _TutorialTooltipCard extends StatelessWidget {
  const _TutorialTooltipCard({
    super.key,
    required this.step,
    required this.stepIndex,
    required this.totalSteps,
    required this.isFirstStep,
    required this.isLastStep,
    required this.isDark,
    required this.maxHeight,
    required this.onSkip,
    required this.onPrevious,
    required this.onNext,
  });

  final TutorialStepData step;
  final int stepIndex;
  final int totalSteps;
  final bool isFirstStep;
  final bool isLastStep;
  final bool isDark;
  final double maxHeight;
  final VoidCallback onSkip;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(AppTheme.radiusXl),
          border: Border.all(
            color: isDark
                ? colorScheme.primary.withValues(alpha: 0.42)
                : colorScheme.outlineVariant,
            width: 1.2,
          ),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x38020617),
              blurRadius: 24,
              offset: Offset(0, 10),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Baris atas: Ikon tematik + judul/langkah + badge 1/4
              Row(
                children: <Widget>[
                  PremiumIconBadge.emerald(
                    icon: step.icon,
                    size: 38,
                    borderRadius: 11,
                    iconSize: 19,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          step.tabLabel != null &&
                                  step.tabLabel!.trim().isNotEmpty
                              ? 'Panduan • ${step.tabLabel}'
                              : 'Panduan Singkat',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colorScheme.primary,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.2,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          step.title,
                          key: const Key('tutorial_step_title'),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: colorScheme.onSurface,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    key: const Key('tutorial_step_indicator'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${stepIndex + 1}/$totalSteps',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Isi penjelasan 1–2 kalimat ramah awam
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                layoutBuilder: (Widget? current, List<Widget> previous) =>
                    current ?? const SizedBox.shrink(),
                child: Align(
                  key: ValueKey<String>(step.id),
                  alignment: Alignment.centerLeft,
                  child: Text(
                    step.description,
                    key: const Key('tutorial_step_description'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      height: 1.48,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Baris indikator titik langkah + tombol Lewati ringkas
              Row(
                children: <Widget>[
                  Expanded(
                    child: Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: List<Widget>.generate(totalSteps, (int idx) {
                        final bool active = idx == stepIndex;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          width: active ? 22 : 7,
                          height: 6.5,
                          decoration: BoxDecoration(
                            color: active
                                ? colorScheme.primary
                                : colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        );
                      }),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    key: const Key('tutorial_skip_button'),
                    onPressed: onSkip,
                    style: TextButton.styleFrom(
                      foregroundColor: colorScheme.onSurfaceVariant,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    child: const Text('Lewati'),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Tombol aksi utama: Kembali (langkah 2..N) & Lanjut / Mulai Jelajah
              Row(
                children: <Widget>[
                  if (!isFirstStep) ...<Widget>[
                    Expanded(
                      flex: 4,
                      child: OutlinedButton(
                        key: const Key('tutorial_back_button'),
                        onPressed: onPrevious,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: colorScheme.onSurface,
                          side: BorderSide(color: colorScheme.outlineVariant),
                          minimumSize: const Size(0, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Kembali', maxLines: 1),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    flex: isFirstStep ? 1 : 6,
                    child: FilledButton(
                      key: const Key('tutorial_next_button'),
                      onPressed: onNext,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          isLastStep ? 'Mulai Jelajah' : 'Lanjut',
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Model satu poin langkah pada *bottom sheet* bantuan cepat `?`.
class QuickHelpStep {
  const QuickHelpStep({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;
}

/// Menampilkan *bottom sheet* bantuan ringkas 3 langkah dalam bahasa sehari-hari
/// untuk tombol ikon `?` (`Icons.help_outline_rounded`) di `AppBar`.
Future<void> showQuickHelpSheet(
  BuildContext context, {
  Key? sheetKey,
  required String title,
  required String subtitle,
  required Widget badge,
  required List<QuickHelpStep> steps,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (BuildContext sheetContext) {
      final ThemeData theme = Theme.of(sheetContext);
      final ColorScheme colorScheme = theme.colorScheme;

      return SingleChildScrollView(
        key: sheetKey,
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          24 + MediaQuery.paddingOf(sheetContext).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                badge,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 14),
            ...steps.asMap().entries.map((MapEntry<int, QuickHelpStep> entry) {
              final int index = entry.key;
              final QuickHelpStep item = entry.value;
              return Padding(
                padding: EdgeInsets.only(
                  bottom: index == steps.length - 1 ? 0 : 12,
                ),
                child: Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: AppTheme.adaptiveSubtleSurface(sheetContext),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: colorScheme.primary,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${index + 1}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: colorScheme.onPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.title,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.description,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('quick_help_close_button'),
                onPressed: () => Navigator.of(sheetContext).pop(),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(AppTheme.minTouchTargetSize),
                ),
                child: const Text('Mengerti'),
              ),
            ),
          ],
        ),
      );
    },
  );
}
