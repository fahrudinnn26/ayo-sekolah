import 'dart:math' as math;

import 'package:ayo_sekolah/core/utils/user_level_helper.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/presentation/widgets/profile_photo_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/user_avatar_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/user_level_badge.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Warna latar hitam elegan untuk pratinjau foto profil layar penuh.
const Color kProfilePhotoViewerBackground = Color(0xFF090D16);

/// Membentuk tag `Hero` unik untuk transisi foto profil dari `ProfileScreen`
/// menuju [ProfilePhotoViewerScreen].
String profileAvatarHeroTag(String uid) {
  final String normalized = uid.trim();
  return 'profile_avatar_hero_${normalized.isEmpty ? 'guest' : normalized}';
}

/// Membuka [ProfilePhotoViewerScreen] dengan transisi *fade* halus agar
/// animasi `Hero` avatar meluncur mulus di atas latar gelap.
Future<void> openProfilePhotoViewer(
  BuildContext context, {
  required String nama,
  required String photoUrl,
  required bool isGuest,
  String? heroTag,
  UserLevelInfo? levelInfo,
  List<Color>? avatarGradient,
  Future<void> Function(BuildContext viewerContext)? onChangePhoto,
}) {
  return Navigator.of(context).push<void>(
    PageRouteBuilder<void>(
      opaque: true,
      barrierColor: kProfilePhotoViewerBackground,
      transitionDuration: const Duration(milliseconds: 240),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (
        BuildContext _,
        Animation<double> _,
        Animation<double> _,
      ) {
        return ProfilePhotoViewerScreen(
          nama: nama,
          photoUrl: photoUrl,
          isGuest: isGuest,
          heroTag: heroTag,
          levelInfo: levelInfo,
          avatarGradient: avatarGradient,
          onChangePhoto: onChangePhoto,
        );
      },
      transitionsBuilder: (
        BuildContext _,
        Animation<double> animation,
        Animation<double> _,
        Widget child,
      ) {
        return FadeTransition(
          opacity: CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
          child: child,
        );
      },
    ),
  );
}

/// Layar pratinjau foto profil layar penuh dengan latar hitam elegan
/// (`#090D16`), animasi [Hero], [InteractiveViewer] (cubit zoom `1.0x`–`4.0x`
/// serta *double-tap* untuk zoom cepat), tampilan avatar inisial besar
/// berbingkai level saat foto kosong, dan tombol **"Ubah Foto"** di `AppBar`
/// khusus akun terdaftar.
class ProfilePhotoViewerScreen extends StatefulWidget {
  const ProfilePhotoViewerScreen({
    super.key,
    required this.nama,
    this.photoUrl = '',
    this.isGuest = false,
    this.heroTag,
    this.levelInfo,
    this.avatarGradient,
    this.onChangePhoto,
  });

  final String nama;
  final String photoUrl;
  final bool isGuest;
  final String? heroTag;
  final UserLevelInfo? levelInfo;
  final List<Color>? avatarGradient;

  /// Callback opsional pengganti [showChangeProfilePhotoSheet] untuk pengujian.
  final Future<void> Function(BuildContext viewerContext)? onChangePhoto;

  @override
  State<ProfilePhotoViewerScreen> createState() =>
      _ProfilePhotoViewerScreenState();
}

class _ProfilePhotoViewerScreenState extends State<ProfilePhotoViewerScreen>
    with SingleTickerProviderStateMixin {
  static const double _minScale = 1.0;
  static const double _maxScale = 4.0;
  static const double _doubleTapScale = 2.6;

  final TransformationController _transformationController =
      TransformationController();
  late final AnimationController _zoomAnimController;
  Animation<Matrix4>? _zoomAnimation;
  Offset? _lastDoubleTapLocalPosition;
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _zoomAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        final Matrix4? animValue = _zoomAnimation?.value;
        if (animValue != null) {
          _transformationController.value = animValue;
        }
      });
    _transformationController.addListener(_syncZoomState);
  }

  @override
  void dispose() {
    _transformationController.removeListener(_syncZoomState);
    _zoomAnimController.dispose();
    _transformationController.dispose();
    super.dispose();
  }

  void _syncZoomState() {
    final double scale = _transformationController.value.getMaxScaleOnAxis();
    final bool zoomed = scale > 1.05;
    if (zoomed != _isZoomed && mounted) {
      setState(() => _isZoomed = zoomed);
    }
  }

  void _handleDoubleTap() {
    HapticFeedback.selectionClick();
    final Matrix4 current = _transformationController.value;
    final double currentScale = current.getMaxScaleOnAxis();

    final Matrix4 target;
    if (currentScale > 1.2) {
      target = Matrix4.identity();
    } else {
      final Offset tapPos = _lastDoubleTapLocalPosition ?? Offset.zero;
      final double dx = -tapPos.dx * (_doubleTapScale - 1.0);
      final double dy = -tapPos.dy * (_doubleTapScale - 1.0);
      target = Matrix4.identity()
        ..translateByDouble(dx, dy, 0.0, 1.0)
        ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1.0, 1.0);
    }

    _zoomAnimation = Matrix4Tween(begin: current, end: target).animate(
      CurvedAnimation(
        parent: _zoomAnimController,
        curve: Curves.easeOutCubic,
      ),
    );
    _zoomAnimController.forward(from: 0.0);
  }

  Future<void> _handleChangePhoto() async {
    HapticFeedback.selectionClick();
    if (widget.onChangePhoto != null) {
      await widget.onChangePhoto!(context);
      return;
    }
    await showChangeProfilePhotoSheet(context);
  }

  static bool _isValidHttpUrl(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return false;
    return uri.scheme == 'http' || uri.scheme == 'https';
  }

  AppUserModel? _watchCurrentUserSafely(BuildContext context) {
    try {
      return context.watch<AuthProvider>().currentUser;
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppUserModel? liveUser = _watchCurrentUserSafely(context);
    final String effectiveName =
        (liveUser?.nama.trim().isNotEmpty ?? false) ? liveUser!.nama : widget.nama;
    final String effectivePhotoUrl =
        liveUser != null ? liveUser.photoUrl.trim() : widget.photoUrl.trim();
    final bool effectiveIsGuest = liveUser?.isGuest ?? widget.isGuest;
    final bool hasPhoto = _isValidHttpUrl(effectivePhotoUrl);
    final UserLevelInfo? levelInfo =
        effectiveIsGuest ? null : widget.levelInfo;

    final Size screenSize = MediaQuery.sizeOf(context);
    final double minSide = math.min(screenSize.width, screenSize.height);
    final double largeAvatarRadius = (minSide * 0.30).clamp(86.0, 140.0);

    Widget buildInitialsAvatar() {
      return UserAvatarWidget(
        key: const Key('profile_photo_viewer_initials_avatar'),
        nama: effectiveName,
        photoUrl: '',
        radius: largeAvatarRadius,
        showEditBadge: false,
        levelInfo: levelInfo,
        ringWidth: 4.5,
        gradientColors: widget.avatarGradient,
        borderColor: kProfilePhotoViewerBackground,
        borderWidth: 3.0,
      );
    }

    Widget viewerContent = hasPhoto
        ? Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: CachedNetworkImage(
              key: const Key('profile_photo_viewer_network_image'),
              imageUrl: effectivePhotoUrl,
              fit: BoxFit.contain,
              fadeInDuration: const Duration(milliseconds: 180),
              errorListener: (_) {},
              placeholder: (BuildContext _, String _) => buildInitialsAvatar(),
              errorWidget: (BuildContext _, String _, Object _) =>
                  buildInitialsAvatar(),
            ),
          )
        : buildInitialsAvatar();

    if (widget.heroTag != null && widget.heroTag!.isNotEmpty) {
      viewerContent = Hero(
        tag: widget.heroTag!,
        child: Material(
          type: MaterialType.transparency,
          child: viewerContent,
        ),
      );
    }

    return Theme(
      data: ThemeData.dark(useMaterial3: true),
      child: Scaffold(
        key: const Key('profile_photo_viewer_screen'),
        backgroundColor: kProfilePhotoViewerBackground,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          foregroundColor: Colors.white,
          systemOverlayStyle: SystemUiOverlayStyle.light,
          titleSpacing: 4,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                effectiveName,
                key: const Key('profile_photo_viewer_name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  height: 1.2,
                ),
              ),
              if (levelInfo != null) ...<Widget>[
                const SizedBox(height: 3),
                UserLevelBadge(
                  key: const Key('profile_photo_viewer_level_badge'),
                  levelInfo: levelInfo,
                  compact: true,
                ),
              ] else if (effectiveIsGuest)
                const Text(
                  'Pengunjung Tamu',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white70,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
          actions: <Widget>[
            if (!effectiveIsGuest)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: IconButton(
                  key: const Key('profile_photo_viewer_edit_button'),
                  tooltip: 'Ubah Foto',
                  onPressed: _handleChangePhoto,
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.22),
                      ),
                    ),
                    child: const Icon(
                      Icons.photo_camera_rounded,
                      size: 19,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
          flexibleSpace: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    kProfilePhotoViewerBackground.withValues(alpha: 0.88),
                    kProfilePhotoViewerBackground.withValues(alpha: 0.42),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            GestureDetector(
              key: const Key('profile_photo_viewer_double_tap_area'),
              onDoubleTapDown: (TapDownDetails details) {
                _lastDoubleTapLocalPosition = details.localPosition;
              },
              onDoubleTap: _handleDoubleTap,
              child: InteractiveViewer(
                key: const Key('profile_photo_viewer_interactive'),
                transformationController: _transformationController,
                minScale: _minScale,
                maxScale: _maxScale,
                boundaryMargin: const EdgeInsets.all(80),
                clipBehavior: Clip.none,
                child: SizedBox.expand(
                  child: Center(child: viewerContent),
                ),
              ),
            ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 20 + MediaQuery.paddingOf(context).bottom,
              child: IgnorePointer(
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: Text(
                      _isZoomed
                          ? 'Ketuk 2× untuk kembali ke ukuran awal'
                          : 'Cubit atau ketuk 2× untuk perbesar',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
