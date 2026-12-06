import 'dart:math' as math;

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Jenis sapaan selamat datang yang ditampilkan oleh [WelcomeGreetingBanner].
enum WelcomeGreetingKind {
  /// Skenario 2: akun lama baru saja login ulang lewat form Masuk.
  returningLogin,

  /// Skenario 3: aplikasi baru dibuka dengan sesi akun aktif / mode Tamu.
  appLaunch,
}

/// Konten teks & ikon terstruktur untuk [WelcomeGreetingBanner].
class WelcomeGreetingContent {
  const WelcomeGreetingContent({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColors,
    required this.showGuideButton,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> accentColors;
  final bool showGuideButton;
}

/// Menentukan awalan sapaan ramah Bahasa Indonesia berdasarkan jam lokal [now].
///
/// - `04:00–10:59` -> `Selamat pagi`
/// - `11:00–14:59` -> `Selamat siang`
/// - `15:00–17:59` -> `Selamat sore`
/// - `18:00–03:59` -> `Selamat malam`
String resolveTimeGreetingPrefix(DateTime now) {
  final int hour = now.hour;
  if (hour >= 4 && hour < 11) {
    return 'Selamat pagi';
  }
  if (hour >= 11 && hour < 15) {
    return 'Selamat siang';
  }
  if (hour >= 15 && hour < 18) {
    return 'Selamat sore';
  }
  return 'Selamat malam';
}

/// Membentuk konten [WelcomeGreetingContent] sesuai skenario masuk dan jam lokal.
WelcomeGreetingContent buildWelcomeGreetingContent({
  required WelcomeGreetingKind kind,
  required String userName,
  required bool isGuest,
  DateTime? now,
}) {
  final String trimmedName = userName.trim();
  final String displayName = trimmedName.isNotEmpty ? trimmedName : 'Sahabat';

  if (kind == WelcomeGreetingKind.returningLogin && !isGuest) {
    return WelcomeGreetingContent(
      title: 'Halo, selamat datang kembali, $displayName!',
      subtitle: 'Senang melihatmu lagi di Ayo Sekolah.',
      icon: Icons.waving_hand_rounded,
      accentColors: const <Color>[Color(0xFF059669), Color(0xFF0D9488)],
      showGuideButton: true,
    );
  }

  if (isGuest) {
    return const WelcomeGreetingContent(
      title: 'Selamat datang di Ayo Sekolah!',
      subtitle: 'Yuk, temukan sekolah terbaik untukmu hari ini.',
      icon: Icons.waving_hand_rounded,
      accentColors: <Color>[Color(0xFF065F46), Color(0xFF10B981)],
      showGuideButton: false,
    );
  }

  final DateTime reference = now ?? DateTime.now();
  final String prefix = resolveTimeGreetingPrefix(reference);
  final int hour = reference.hour;

  final IconData icon;
  final List<Color> colors;
  if (hour >= 4 && hour < 11) {
    icon = Icons.wb_sunny_rounded;
    colors = const <Color>[Color(0xFFD97706), Color(0xFFF59E0B)];
  } else if (hour >= 11 && hour < 15) {
    icon = Icons.light_mode_rounded;
    colors = const <Color>[Color(0xFF0284C7), Color(0xFF0EA5E9)];
  } else if (hour >= 15 && hour < 18) {
    icon = Icons.wb_twilight_rounded;
    colors = const <Color>[Color(0xFFEA580C), Color(0xFFF59E0B)];
  } else {
    icon = Icons.nights_stay_rounded;
    colors = const <Color>[Color(0xFF4338CA), Color(0xFF6366F1)];
  }

  return WelcomeGreetingContent(
    title: '$prefix, $displayName!',
    subtitle: 'Yuk, temukan sekolah terbaik untukmu hari ini.',
    icon: icon,
    accentColors: colors,
    showGuideButton: false,
  );
}

/// Menyisipkan [WelcomeGreetingBanner] pada [Overlay] terdekat di area atas
/// layar dan mengembalikan [OverlayEntry] agar pemanggil dapat membatalkannya
/// secara aman saat widget di-*dispose*.
OverlayEntry? insertWelcomeGreetingOverlay(
  BuildContext context, {
  required WelcomeGreetingContent content,
  VoidCallback? onOpenGuide,
  VoidCallback? onRemoved,
  Duration displayDuration = const Duration(milliseconds: 3800),
  bool autoDismiss = true,
}) {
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
    builder: (BuildContext _) {
      return WelcomeGreetingBanner(
        content: content,
        displayDuration: displayDuration,
        autoDismiss: autoDismiss,
        onOpenGuide: onOpenGuide,
        onDismissed: removeEntry,
      );
    },
  );

  overlayState.insert(entry!);
  return entry;
}

/// *Floating pill card* sapaan selamat datang yang ramah dan tidak mengganggu
/// di area atas layar.
///
/// Seluruh animasi masuk/keluar (*slide + fade*) serta hitung mundur otomatis
/// (~3,8 detik) menggunakan [AnimationController] terbatas **tanpa `Timer`**,
/// sehingga bersih dan tidak pernah meninggalkan *pending timer* di `flutter test`
/// baik saat ditutup manual, dibiarkan selesai, maupun saat widget di-*dispose*.
class WelcomeGreetingBanner extends StatefulWidget {
  const WelcomeGreetingBanner({
    super.key,
    required this.content,
    this.onOpenGuide,
    this.onDismissed,
    this.displayDuration = const Duration(milliseconds: 3800),
    this.slideDuration = const Duration(milliseconds: 280),
    this.autoDismiss = true,
  });

  final WelcomeGreetingContent content;

  /// Callback opsional saat tombol mungil **"Panduan"** diketuk (Skenario 2).
  final VoidCallback? onOpenGuide;

  /// Dipanggil setelah banner selesai menutup agar [OverlayEntry] dihapus.
  final VoidCallback? onDismissed;

  /// Lama tampil otomatis sebelum menutup halus (default `3,8 detik`).
  final Duration displayDuration;

  /// Durasi animasi *slide + fade* masuk/keluar.
  final Duration slideDuration;

  /// Jika `true`, banner otomatis menghilang setelah [displayDuration].
  final bool autoDismiss;

  @override
  State<WelcomeGreetingBanner> createState() => _WelcomeGreetingBannerState();
}

class _WelcomeGreetingBannerState extends State<WelcomeGreetingBanner>
    with TickerProviderStateMixin {
  late final AnimationController _slideController;
  late final AnimationController _holdController;
  late final Animation<double> _opacityAnim;
  late final Animation<Offset> _offsetAnim;

  double _dragOffsetY = 0.0;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _slideController = AnimationController(
      vsync: this,
      duration: widget.slideDuration,
      reverseDuration: const Duration(milliseconds: 210),
    );
    _opacityAnim = CurvedAnimation(
      parent: _slideController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _offsetAnim = Tween<Offset>(
      begin: const Offset(0, -1.15),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _slideController,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    _holdController = AnimationController(
      vsync: this,
      duration: widget.displayDuration,
    )..addStatusListener((AnimationStatus status) {
        if (status == AnimationStatus.completed && mounted && !_isDismissing) {
          _dismiss();
        }
      });

    _slideController.forward();
    if (widget.autoDismiss) {
      _holdController.forward();
    }
  }

  @override
  void dispose() {
    _holdController.dispose();
    _slideController.dispose();
    super.dispose();
  }

  Future<void> _dismiss({VoidCallback? afterDismiss}) async {
    if (_isDismissing) return;
    _isDismissing = true;
    _holdController.stop();

    try {
      await _slideController.reverse();
    } catch (_) {
      // Aman bila controller sudah di-dispose sebelum animasi selesai.
    }

    if (mounted) {
      widget.onDismissed?.call();
      afterDismiss?.call();
    }
  }

  void _handleOpenGuide() {
    HapticFeedback.selectionClick();
    final VoidCallback? callback = widget.onOpenGuide;
    _dismiss(afterDismiss: callback);
  }

  void _handleCloseTap() {
    HapticFeedback.selectionClick();
    _dismiss();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);
    final Size screenSize = MediaQuery.sizeOf(context);
    final double maxWidth =
        math.min(432.0, math.max(260.0, screenSize.width - 28.0));

    final Color bgColor = isDark
        ? const Color(0xFF131D2E).withValues(alpha: 0.96)
        : Colors.white.withValues(alpha: 0.97);
    final Color borderColor = isDark
        ? colorScheme.primary.withValues(alpha: 0.36)
        : colorScheme.primary.withValues(alpha: 0.22);

    final bool showGuide =
        widget.content.showGuideButton && widget.onOpenGuide != null;

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
            child: SlideTransition(
              position: _offsetAnim,
              child: FadeTransition(
                opacity: _opacityAnim,
                child: Transform.translate(
                  offset: Offset(0, _dragOffsetY),
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onVerticalDragUpdate: (DragUpdateDetails details) {
                      if (_isDismissing) return;
                      final double next =
                          (_dragOffsetY + details.delta.dy).clamp(-72.0, 12.0);
                      setState(() => _dragOffsetY = next);
                    },
                    onVerticalDragEnd: (DragEndDetails details) {
                      if (_isDismissing) return;
                      final double velocity =
                          details.primaryVelocity ?? 0.0;
                      if (_dragOffsetY <= -22.0 || velocity <= -180.0) {
                        _dismiss();
                      } else if (_dragOffsetY != 0.0) {
                        setState(() => _dragOffsetY = 0.0);
                      }
                    },
                    child: Semantics(
                      liveRegion: true,
                      label:
                          '${widget.content.title} ${widget.content.subtitle}',
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: maxWidth),
                        child: Material(
                          key: const Key('welcome_greeting_banner'),
                          color: Colors.transparent,
                          child: Container(
                            decoration: BoxDecoration(
                              color: bgColor,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: borderColor, width: 1.1),
                              boxShadow: const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x2B020617),
                                  blurRadius: 20,
                                  offset: Offset(0, 8),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    10,
                                    8,
                                    10,
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: <Widget>[
                                      Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: widget.content.accentColors,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        alignment: Alignment.center,
                                        child: Icon(
                                          widget.content.icon,
                                          size: 19,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            Text(
                                              widget.content.title,
                                              key: const Key(
                                                'welcome_greeting_title',
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.labelLarge
                                                  ?.copyWith(
                                                fontSize: 13.2,
                                                fontWeight: FontWeight.w800,
                                                color: colorScheme.onSurface,
                                                height: 1.22,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              widget.content.subtitle,
                                              key: const Key(
                                                'welcome_greeting_subtitle',
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                fontSize: 11.6,
                                                color: colorScheme
                                                    .onSurfaceVariant,
                                                height: 1.28,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (showGuide) ...<Widget>[
                                        const SizedBox(width: 6),
                                        TextButton(
                                          key: const Key(
                                            'welcome_greeting_guide_button',
                                          ),
                                          onPressed: _handleOpenGuide,
                                          style: TextButton.styleFrom(
                                            backgroundColor:
                                                colorScheme.primaryContainer,
                                            foregroundColor:
                                                colorScheme.onPrimaryContainer,
                                            minimumSize: const Size(0, 34),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6,
                                            ),
                                            tapTargetSize: MaterialTapTargetSize
                                                .shrinkWrap,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          child: const Text('Panduan'),
                                        ),
                                      ],
                                      IconButton(
                                        key: const Key(
                                          'welcome_greeting_close_button',
                                        ),
                                        tooltip: 'Tutup sapaan',
                                        onPressed: _handleCloseTap,
                                        visualDensity: VisualDensity.compact,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        padding: const EdgeInsets.all(4),
                                        icon: Icon(
                                          Icons.close_rounded,
                                          size: 16,
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (widget.autoDismiss)
                                  AnimatedBuilder(
                                    animation: _holdController,
                                    builder: (BuildContext _, Widget? _) {
                                      final double remaining =
                                          (1.0 - _holdController.value)
                                              .clamp(0.0, 1.0);
                                      return Align(
                                        alignment: Alignment.centerLeft,
                                        child: FractionallySizedBox(
                                          widthFactor: remaining,
                                          child: Container(
                                            height: 2.4,
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                colors:
                                                    widget.content.accentColors,
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
