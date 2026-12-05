import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/cloudinary_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/services/cloudinary_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/user_avatar_widget.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Kualitas kompresi foto profil sebelum diunggah ke Cloudinary (0–100).
const int kProfilePhotoImageQuality = 75;

/// Lebar maksimum foto profil (px) agar ukuran unggahan ringan & cepat.
const double kProfilePhotoMaxWidth = 600;

enum _ProfilePhotoAction { gallery, camera, remove }

bool _isOnline(BuildContext context) {
  try {
    return context.read<ConnectivityProvider>().isOnline;
  } on ProviderNotFoundException {
    return true;
  }
}

CloudinaryService _resolveCloudinaryService(
  BuildContext context,
  CloudinaryService? injected,
) {
  if (injected != null) return injected;
  try {
    return context.read<CloudinaryService>();
  } on ProviderNotFoundException {
    ConnectivityService? connectivityService;
    try {
      connectivityService = context.read<ConnectivityService>();
    } on ProviderNotFoundException {
      connectivityService = null;
    }
    return CloudinaryService(connectivityService: connectivityService);
  }
}

void _showPhotoSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  Key? snackBarKey,
}) {
  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      key: snackBarKey,
      content: Text(message),
      backgroundColor: isError
          ? AppTheme.adaptiveError(context)
          : AppTheme.statusAman,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Membuka modal bottom sheet reusable untuk mengganti atau menghapus foto
/// profil akun terdaftar melalui Cloudinary (`ayo_sekolah/avatars`).
///
/// - Jika pengguna berstatus **Tamu**, menampilkan dialog ramah ajakan masuk.
/// - Jika perangkat **offline**, memanggil [showOfflineWarning].
/// - Mengompres gambar (`imageQuality: 75`, `maxWidth: 600`), mengunggah via
///   [CloudinaryService], lalu menyimpan URL lewat
///   `AuthProvider.updateProfilePhoto(...)` disertai dialog loading & snackbar.
///
/// Mengembalikan `true` apabila foto profil berhasil diperbarui atau dihapus.
Future<bool> showChangeProfilePhotoSheet(
  BuildContext context, {
  CloudinaryService? cloudinaryService,
  ImagePicker? imagePicker,
}) async {
  AuthProvider? authProvider;
  try {
    authProvider = context.read<AuthProvider>();
  } on ProviderNotFoundException {
    authProvider = null;
  }

  final AppUserModel? currentUser = authProvider?.currentUser;
  if (authProvider == null || currentUser == null || currentUser.isGuest) {
    await showGuestAccountRequiredDialog(
      context,
      featureName: 'Ganti Foto Profil',
      description:
          'Ganti foto profil memerlukan akun terdaftar. Masuk atau daftar '
          'akun terlebih dahulu untuk memasang foto profil Anda.',
    );
    return false;
  }

  final AuthProvider activeAuth = authProvider;
  if (activeAuth.isLoading) return false;

  if (!_isOnline(context)) {
    await showOfflineWarning(context, actionName: 'Ganti Foto Profil');
    return false;
  }

  final _ProfilePhotoAction? action =
      await showModalBottomSheet<_ProfilePhotoAction>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (BuildContext sheetContext) {
      final ThemeData theme = Theme.of(sheetContext);
      final ColorScheme colorScheme = theme.colorScheme;
      final bool isDark = AppTheme.isDark(sheetContext);
      final Color errorColor = AppTheme.adaptiveError(sheetContext);

      return SafeArea(
        top: false,
        child: Padding(
          key: const Key('profile_photo_picker_sheet'),
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  UserAvatarWidget(
                    nama: currentUser.nama,
                    photoUrl: currentUser.photoUrl,
                    radius: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Ganti Foto Profil',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Pilih foto dari galeri atau kamera',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _PhotoOptionTile(
                key: const Key('profile_photo_gallery_option'),
                icon: Icons.photo_library_rounded,
                title: 'Pilih dari Galeri',
                subtitle: 'Ambil foto yang tersimpan di HP',
                gradientColors: isDark
                    ? const <Color>[Color(0xFF047857), Color(0xFF10B981)]
                    : const <Color>[Color(0xFF065F46), Color(0xFF10B981)],
                onTap: () => Navigator.of(sheetContext)
                    .pop(_ProfilePhotoAction.gallery),
              ),
              const SizedBox(height: 10),
              _PhotoOptionTile(
                key: const Key('profile_photo_camera_option'),
                icon: Icons.photo_camera_rounded,
                title: 'Ambil dari Kamera',
                subtitle: 'Foto langsung menggunakan kamera',
                gradientColors: const <Color>[
                  Color(0xFF0284C7),
                  Color(0xFF0EA5E9),
                ],
                onTap: () =>
                    Navigator.of(sheetContext).pop(_ProfilePhotoAction.camera),
              ),
              if (currentUser.hasPhoto) ...<Widget>[
                const SizedBox(height: 10),
                _PhotoOptionTile(
                  key: const Key('profile_photo_remove_option'),
                  icon: Icons.delete_outline_rounded,
                  title: 'Hapus Foto Profil',
                  subtitle: 'Kembali ke inisial nama',
                  titleColor: errorColor,
                  borderColor: errorColor.withValues(alpha: 0.35),
                  gradientColors: const <Color>[
                    Color(0xFFDC2626),
                    Color(0xFFEF4444),
                  ],
                  onTap: () => Navigator.of(sheetContext)
                      .pop(_ProfilePhotoAction.remove),
                ),
              ],
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(sheetContext).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: colorScheme.onSurfaceVariant,
                ),
                child: const Text('Batal'),
              ),
            ],
          ),
        ),
      );
    },
  );

  if (action == null || !context.mounted) return false;

  if (!_isOnline(context)) {
    await showOfflineWarning(
      context,
      actionName: action == _ProfilePhotoAction.remove
          ? 'Hapus Foto Profil'
          : 'Ganti Foto Profil',
    );
    return false;
  }

  if (action == _ProfilePhotoAction.remove) {
    final bool removed = await _runWithLoadingDialog<bool>(
      context,
      label: 'Menghapus foto profil...',
      task: () => activeAuth.updateProfilePhoto(''),
    );
    if (!context.mounted) return false;
    if (removed) {
      HapticFeedback.lightImpact();
      _showPhotoSnackBar(
        context,
        'Foto profil berhasil dihapus.',
        snackBarKey: const Key('profile_photo_removed_snackbar'),
      );
      return true;
    }
    _showPhotoSnackBar(
      context,
      activeAuth.errorMessage ?? 'Gagal menghapus foto profil.',
      isError: true,
    );
    return false;
  }

  final ImageSource source = action == _ProfilePhotoAction.camera
      ? ImageSource.camera
      : ImageSource.gallery;
  final ImagePicker picker = imagePicker ?? ImagePicker();

  XFile? pickedFile;
  try {
    pickedFile = await picker.pickImage(
      source: source,
      imageQuality: kProfilePhotoImageQuality,
      maxWidth: kProfilePhotoMaxWidth,
    );
  } on PlatformException catch (error) {
    if (!context.mounted) return false;
    final String message = source == ImageSource.camera
        ? 'Gagal membuka kamera. Pastikan izin kamera sudah aktif.'
        : 'Gagal membuka galeri foto (${error.code}).';
    _showPhotoSnackBar(context, message, isError: true);
    return false;
  } catch (_) {
    if (!context.mounted) return false;
    _showPhotoSnackBar(
      context,
      'Gagal memilih foto. Silakan coba lagi.',
      isError: true,
    );
    return false;
  }

  if (pickedFile == null || !context.mounted) return false;

  if (!_isOnline(context)) {
    await showOfflineWarning(context, actionName: 'Unggah Foto Profil');
    return false;
  }

  final CloudinaryService service =
      _resolveCloudinaryService(context, cloudinaryService);
  final XFile fileToUpload = pickedFile;

  final ({bool success, String? errorMessage, bool isOffline}) outcome =
      await _runWithLoadingDialog<
          ({bool success, String? errorMessage, bool isOffline})>(
    context,
    label: 'Mengunggah foto profil...',
    task: () async {
      try {
        final String secureUrl = await service.uploadImage(
          fileToUpload,
          folder: CloudinaryConstants.avatarsFolder,
          uploadPreset: CloudinaryConstants.uploadPreset,
        );
        final bool saved = await activeAuth.updateProfilePhoto(secureUrl);
        if (saved) {
          return (success: true, errorMessage: null, isOffline: false);
        }
        return (
          success: false,
          errorMessage:
              activeAuth.errorMessage ?? 'Gagal menyimpan foto profil.',
          isOffline: false,
        );
      } on CloudinaryUploadException catch (error) {
        return (
          success: false,
          errorMessage: error.message,
          isOffline: error.isOffline,
        );
      } catch (_) {
        return (
          success: false,
          errorMessage: 'Gagal mengunggah foto profil. Silakan coba lagi.',
          isOffline: false,
        );
      }
    },
  );

  if (!context.mounted) return false;

  if (outcome.success) {
    HapticFeedback.lightImpact();
    _showPhotoSnackBar(
      context,
      'Foto profil berhasil diperbarui.',
      snackBarKey: const Key('profile_photo_success_snackbar'),
    );
    return true;
  }

  if (outcome.isOffline) {
    await showOfflineWarning(
      context,
      actionName: 'Unggah Foto Profil',
      message: outcome.errorMessage,
    );
  } else if (outcome.errorMessage != null) {
    _showPhotoSnackBar(context, outcome.errorMessage!, isError: true);
  }
  return false;
}

Future<T> _runWithLoadingDialog<T>(
  BuildContext context, {
  required String label,
  required Future<T> Function() task,
}) async {
  final NavigatorState rootNavigator = Navigator.of(
    context,
    rootNavigator: true,
  );
  bool dialogOpen = true;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (BuildContext dialogContext) {
      final ThemeData theme = Theme.of(dialogContext);
      return PopScope(
        canPop: false,
        child: AlertDialog(
          key: const Key('profile_photo_loading_dialog'),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 22,
            vertical: 20,
          ),
          content: Row(
            children: <Widget>[
              SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 2.6,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  ).whenComplete(() => dialogOpen = false);

  try {
    return await task();
  } finally {
    if (dialogOpen && rootNavigator.mounted && rootNavigator.canPop()) {
      rootNavigator.pop();
    }
  }
}

class _PhotoOptionTile extends StatelessWidget {
  const _PhotoOptionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradientColors,
    required this.onTap,
    this.titleColor,
    this.borderColor,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> gradientColors;
  final VoidCallback onTap;
  final Color? titleColor;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    return Material(
      color: AppTheme.adaptiveSubtleSurface(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor ?? colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: gradientColors,
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: gradientColors.first.withValues(alpha: 0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 20, color: Colors.white),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: titleColor ?? colorScheme.onSurface,
          ),
        ),
        subtitle: Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Icon(
          Icons.chevron_right_rounded,
          color: titleColor ?? colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
