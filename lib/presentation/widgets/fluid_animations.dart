import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Fisika gulir kenyal dan lembut lintas platform untuk daftar utama agar
/// sensasi *scroll* & *pull-to-refresh* / *SliverAppBar stretch* terasa hidup.
const ScrollPhysics kFluidScrollPhysics = BouncingScrollPhysics(
  parent: AlwaysScrollableScrollPhysics(),
);

/// Efek tekan elastis lembut (`scale` `1.0 -> 0.975`, `100 ms` tekan dengan
/// `Curves.easeOutCubic` & `180 ms` lepas dengan `Curves.easeOutBack`) untuk
/// kartu sekolah dan tombol aksi utama.
///
/// Menggunakan [Listener] mentah (`HitTestBehavior.translucent`) sehingga tidak
/// mengganggu *gesture arena* milik `InkWell`, `FilledButton`, `IconButton`,
/// maupun guliran `ListView` di dalamnya.
class TactileScaleTap extends StatefulWidget {
  const TactileScaleTap({
    super.key,
    required this.child,
    this.pressedScale = 0.975,
    this.duration = const Duration(milliseconds: 100),
    this.releaseDuration = const Duration(milliseconds: 180),
    this.curve = Curves.easeOutCubic,
    this.releaseCurve = Curves.easeOutBack,
    this.enabled = true,
    this.enableHaptic = false,
    this.onTap,
  });

  final Widget child;

  /// Skala saat ditekan (default `0.975`).
  final double pressedScale;

  /// Durasi transisi saat jari menekan (default `100 ms`).
  final Duration duration;

  /// Durasi transisi saat jari dilepas (default `180 ms`).
  final Duration releaseDuration;

  /// Kurva animasi saat ditekan (default [Curves.easeOutCubic]).
  final Curve curve;

  /// Kurva animasi elastis saat dilepas (default [Curves.easeOutBack]).
  final Curve releaseCurve;

  /// Jika `false`, efek skala dilewati.
  final bool enabled;

  /// Jika `true`, memicu getaran halus saat ditekan.
  final bool enableHaptic;

  /// Callback ketukan opsional bila [child] tidak memiliki handler sendiri.
  final VoidCallback? onTap;

  @override
  State<TactileScaleTap> createState() => _TactileScaleTapState();
}

class _TactileScaleTapState extends State<TactileScaleTap> {
  bool _isPressed = false;

  void _setPressed(bool next) {
    if (!mounted || _isPressed == next) return;
    setState(() => _isPressed = next);
  }

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final bool active = widget.enabled && !disableAnimations;

    Widget content = AnimatedScale(
      scale: active && _isPressed ? widget.pressedScale : 1.0,
      duration: !active
          ? Duration.zero
          : (_isPressed ? widget.duration : widget.releaseDuration),
      curve: _isPressed ? widget.curve : widget.releaseCurve,
      child: widget.child,
    );

    if (widget.onTap != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.enabled ? widget.onTap : null,
        child: content,
      );
    }

    if (!active) return content;

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (widget.enableHaptic) {
          HapticFeedback.selectionClick();
        }
        _setPressed(true);
      },
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: content,
    );
  }
}

/// Pembungkus [TweenAnimationBuilder] ringan (`550 ms`, [Curves.easeOutCubic])
/// untuk menganimasikan angka persentase skor kecocokan, kuota, rating, dan XP
/// secara halus dengan `FontFeature.tabularFigures()` agar digit tidak bergeser.
///
/// Tidak menggunakan `Timer` / `Future.delayed` sehingga 100% bebas *pending
/// timers* pada `flutter test`.
class FluidAnimatedNumber extends StatelessWidget {
  const FluidAnimatedNumber({
    super.key,
    required this.value,
    this.begin,
    this.duration = const Duration(milliseconds: 550),
    this.curve = Curves.easeOutCubic,
    this.formatter,
    this.prefix = '',
    this.suffix = '',
    this.fractionDigits = 0,
    this.style,
    this.textAlign,
    this.maxLines,
    this.overflow,
    this.textKey,
  });

  /// Nilai numerik target akhir.
  final double value;

  /// Nilai awal saat widget pertama kali muncul (default `0.0`).
  final double? begin;

  /// Durasi animasi angka (default `550 ms`).
  final Duration duration;

  /// Kurva easing animasi (default [Curves.easeOutCubic]).
  final Curve curve;

  /// Pemformat teks kustom opsional (menggantikan [prefix]/[suffix]/[fractionDigits]).
  final String Function(double value)? formatter;

  final String prefix;
  final String suffix;
  final int fractionDigits;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  /// `Key` opsional yang diteruskan langsung ke widget [Text] hasil render.
  final Key? textKey;

  String _format(double current) {
    if (formatter != null) {
      return formatter!(current);
    }
    final String numeric = fractionDigits <= 0
        ? current.round().toString()
        : current.toStringAsFixed(fractionDigits);
    return '$prefix$numeric$suffix';
  }

  TextStyle _resolvedStyle() {
    final TextStyle base = style ?? const TextStyle();
    if (base.fontFeatures != null && base.fontFeatures!.isNotEmpty) {
      return base;
    }
    return base.copyWith(fontFeatures: AppTheme.tabularFigures);
  }

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final TextStyle effectiveStyle = _resolvedStyle();

    if (disableAnimations || duration <= Duration.zero) {
      return Text(
        _format(value),
        key: textKey,
        style: effectiveStyle,
        textAlign: textAlign,
        maxLines: maxLines,
        overflow: overflow,
      );
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: begin ?? 0.0, end: value),
      duration: duration,
      curve: curve,
      builder: (BuildContext context, double animatedValue, Widget? child) {
        return Text(
          _format(animatedValue),
          key: textKey,
          style: effectiveStyle,
          textAlign: textAlign,
          maxLines: maxLines,
          overflow: overflow,
        );
      },
    );
  }
}

/// *Progress bar* membulat halus dengan animasi pengisian lebar berbasis
/// [TweenAnimationBuilder] (`550 ms`, [Curves.easeOutCubic]) — mendukung warna
/// solid maupun [Gradient] serta menghormati `disableAnimations` tanpa `Timer`.
class FluidProgressBar extends StatelessWidget {
  const FluidProgressBar({
    super.key,
    required this.value,
    this.height = 7.0,
    this.color,
    this.gradient,
    this.backgroundColor,
    this.borderRadius,
    this.duration = const Duration(milliseconds: 550),
    this.curve = Curves.easeOutCubic,
    this.semanticsLabel,
    this.semanticsValue,
  });

  /// Nilai progres antara `0.0` dan `1.0`.
  final double value;

  /// Tinggi batang progres dalam piksel logis (default `7.0`).
  final double height;

  /// Warna batang progres (diabaikan bila [gradient] diisi).
  final Color? color;

  /// Gradien opsional batang progres (mis. kartu Level XP).
  final Gradient? gradient;

  /// Warna jalur latar belakang (default [AppTheme.adaptiveElevated]).
  final Color? backgroundColor;

  /// Radius sudut batang (default kapsul penuh `999`).
  final BorderRadius? borderRadius;

  /// Durasi animasi pengisian lebar (default `550 ms`).
  final Duration duration;

  /// Kurva easing animasi (default [Curves.easeOutCubic]).
  final Curve curve;

  final String? semanticsLabel;
  final String? semanticsValue;

  @override
  Widget build(BuildContext context) {
    final double clampedTarget = value.clamp(0.0, 1.0);
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final BorderRadius effectiveRadius =
        borderRadius ?? BorderRadius.circular(999);
    final Color effectiveBg =
        backgroundColor ?? AppTheme.adaptiveElevated(context);
    final Color effectiveColor =
        color ?? Theme.of(context).colorScheme.primary;

    Widget buildTrack(double factor) {
      final double safeFactor = factor.clamp(0.0, 1.0);
      return ClipRRect(
        borderRadius: effectiveRadius,
        child: Container(
          height: height,
          width: double.infinity,
          color: effectiveBg,
          alignment: Alignment.centerLeft,
          child: safeFactor > 0
              ? FractionallySizedBox(
                  widthFactor: safeFactor,
                  heightFactor: 1.0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: gradient == null ? effectiveColor : null,
                      gradient: gradient,
                      borderRadius: effectiveRadius,
                    ),
                  ),
                )
              : const SizedBox.shrink(),
        ),
      );
    }

    final Widget bar = (disableAnimations || duration <= Duration.zero)
        ? buildTrack(clampedTarget)
        : TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: clampedTarget),
            duration: duration,
            curve: curve,
            builder: (BuildContext context, double animated, Widget? child) {
              return buildTrack(animated);
            },
          );

    if (semanticsLabel == null && semanticsValue == null) {
      return bar;
    }

    return Semantics(
      label: semanticsLabel,
      value: semanticsValue ?? '${(clampedTarget * 100).round()}%',
      child: bar,
    );
  }
}

/// Animasi masuk berurutan (*fade* + geser halus ke atas `14 px`) dengan jeda
/// singkat per item, dibatasi maksimal [maxAnimatedItems] item pertama
/// (default `6`) agar *scroll* cepat pada daftar panjang tetap instan.
///
/// Seluruh jeda diimplementasikan memakai [Interval] pada satu
/// [AnimationController] terbatas **tanpa `Timer` / `Future.delayed`**, sehingga
/// bersih dan bebas *pending timer* di `flutter test`.
class StaggeredFadeSlide extends StatefulWidget {
  const StaggeredFadeSlide({
    super.key,
    required this.index,
    required this.child,
    this.maxAnimatedItems = 6,
    this.verticalOffset = 14.0,
    this.duration = const Duration(milliseconds: 260),
    this.stepDelay = const Duration(milliseconds: 42),
    this.curve = Curves.easeOutCubic,
    this.enabled = true,
  });

  /// Urutan item dalam daftar/grup (berbasis 0).
  final int index;

  final Widget child;

  /// Jumlah maksimum item pertama yang dianimasikan (default `6`).
  /// Item dengan `index >= maxAnimatedItems` langsung tampil instan.
  final int maxAnimatedItems;

  /// Jarak geser vertikal awal dalam piksel logis (default `14.0`).
  final double verticalOffset;

  /// Durasi animasi aktif per item (default `260 ms`).
  final Duration duration;

  /// Jeda antar item berurutan (default `42 ms`).
  final Duration stepDelay;

  /// Kurva easing animasi (default [Curves.easeOutCubic]).
  final Curve curve;

  /// Jika `false`, widget langsung merender [child] tanpa animasi.
  final bool enabled;

  @override
  State<StaggeredFadeSlide> createState() => _StaggeredFadeSlideState();
}

class _StaggeredFadeSlideState extends State<StaggeredFadeSlide>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  Animation<double>? _curvedAnimation;

  bool get _shouldAnimate =>
      widget.enabled &&
      widget.index >= 0 &&
      widget.index < widget.maxAnimatedItems;

  @override
  void initState() {
    super.initState();
    if (_shouldAnimate) {
      final int delayMs = widget.index * widget.stepDelay.inMilliseconds;
      final int activeMs =
          widget.duration.inMilliseconds > 0 ? widget.duration.inMilliseconds : 1;
      final int totalMs = delayMs + activeMs;
      final double startFraction =
          totalMs > 0 ? (delayMs / totalMs).clamp(0.0, 0.92) : 0.0;

      final AnimationController controller = AnimationController(
        vsync: this,
        duration: Duration(milliseconds: totalMs),
      );
      _controller = controller;
      _curvedAnimation = CurvedAnimation(
        parent: controller,
        curve: Interval(startFraction, 1.0, curve: widget.curve),
      );
      controller.forward();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Animation<double>? animation = _curvedAnimation;
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (animation == null || disableAnimations || !widget.enabled) {
      return widget.child;
    }

    return AnimatedBuilder(
      animation: animation,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double t = animation.value.clamp(0.0, 1.0);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, widget.verticalOffset * (1.0 - t)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Pengganti `IndexedStack` yang mempertahankan state seluruh tab sambil
/// menghadirkan transisi *fade + subtle scale* (`200 ms`, `Curves.easeOutCubic`)
/// setiap kali tab aktif berubah.
///
/// Tidak membuat salinan widget ganda selama transisi sehingga aman untuk
/// `GlobalKey`, tag `Hero`, dan pengujian widget.
class FluidIndexedStack extends StatefulWidget {
  const FluidIndexedStack({
    super.key,
    required this.index,
    required this.children,
    this.duration = const Duration(milliseconds: 200),
    this.beginScale = 0.985,
    this.curve = Curves.easeOutCubic,
  });

  final int index;
  final List<Widget> children;
  final Duration duration;
  final double beginScale;
  final Curve curve;

  @override
  State<FluidIndexedStack> createState() => _FluidIndexedStackState();
}

class _FluidIndexedStackState extends State<FluidIndexedStack>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _curved;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: 1.0,
    );
    _curved = CurvedAnimation(parent: _controller, curve: widget.curve);
  }

  @override
  void didUpdateWidget(covariant FluidIndexedStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    if (oldWidget.curve != widget.curve) {
      _curved = CurvedAnimation(parent: _controller, curve: widget.curve);
    }
    if (oldWidget.index != widget.index) {
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool disableAnimations =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final Widget stack = IndexedStack(
      index: widget.index,
      children: widget.children,
    );
    if (disableAnimations) return stack;

    return AnimatedBuilder(
      animation: _curved,
      child: stack,
      builder: (BuildContext context, Widget? child) {
        final double t = _curved.value.clamp(0.0, 1.0);
        final double scale = widget.beginScale + (1.0 - widget.beginScale) * t;
        return Opacity(
          opacity: 0.15 + 0.85 * t,
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.center,
            child: child,
          ),
        );
      },
    );
  }
}
