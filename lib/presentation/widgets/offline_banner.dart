import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Teks peringatan global yang ditampilkan pada [OfflineBanner] saat offline.
const String kOfflineBannerMessage =
    'Tidak ada koneksi internet • Peta, login, dan sinkronisasi Cloud membutuhkan internet';

/// Banner peringatan global di bagian atas layar ketika aplikasi sedang
/// offline (`ConnectivityProvider.isOnline == false`).
///
/// Dilengkapi tombol kecil **"Cek Ulang"** untuk memicu verifikasi internet
/// secara manual.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({
    super.key,
    this.onRetry,
  });

  /// Callback opsional ketika tombol **"Cek Ulang"** ditekan.
  /// Jika `null`, otomatis memanggil `ConnectivityProvider.checkConnection()`.
  final Future<bool> Function()? onRetry;

  Future<void> _handleRetry(BuildContext context) async {
    final bool isNowOnline = onRetry != null
        ? await onRetry!()
        : await context.read<ConnectivityProvider>().checkConnection();

    if (!context.mounted) return;
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          isNowOnline
              ? 'Koneksi internet kembali terhubung.'
              : 'Masih belum ada koneksi internet. Periksa Wi-Fi atau data seluler Anda.',
        ),
        backgroundColor:
            isNowOnline ? AppTheme.statusAman : AppTheme.statusBerisiko,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isOnline = context.select<ConnectivityProvider, bool>(
      (ConnectivityProvider provider) => provider.isOnline,
    );
    final bool isChecking = context.select<ConnectivityProvider, bool>(
      (ConnectivityProvider provider) => provider.isChecking,
    );

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeInOut,
      alignment: Alignment.topCenter,
      child: isOnline
          ? const SizedBox.shrink()
          : Semantics(
              liveRegion: true,
              label: kOfflineBannerMessage,
              child: Material(
                key: const Key('offline_banner'),
                color: AppTheme.statusBerisiko,
                elevation: 2,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.wifi_off_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            kOfflineBannerMessage,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              height: 1.35,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton(
                          key: const Key('offline_banner_retry_button'),
                          onPressed:
                              isChecking ? null : () => _handleRetry(context),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            disabledForegroundColor: Colors.white70,
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.16),
                            minimumSize: const Size(0, 32),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.45),
                              ),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: isChecking
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text('Cek Ulang'),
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

/// Menampilkan peringatan offline yang dapat dipakai ulang ketika pengguna
/// mencoba menjalankan aksi yang mewajibkan koneksi internet aktif (seperti
/// peta, login, unggah foto, atau sinkronisasi Cloud).
///
/// Secara default menampilkan `SnackBar` mengambang yang ringkas. Setel
/// [useDialog] ke `true` untuk menampilkan `AlertDialog` konfirmasi lengkap
/// dengan tombol **"Cek Ulang"**.
Future<void> showOfflineWarning(
  BuildContext context, {
  String? actionName,
  String? message,
  bool useDialog = false,
  VoidCallback? onRetry,
}) {
  final String trimmedAction = actionName?.trim() ?? '';
  final String resolvedMessage = message?.trim().isNotEmpty == true
      ? message!.trim()
      : (trimmedAction.isNotEmpty
          ? 'Tidak ada koneksi internet. Aksi "$trimmedAction" membutuhkan koneksi internet aktif.'
          : 'Tidak ada koneksi internet. Fitur ini membutuhkan koneksi internet aktif.');

  ConnectivityProvider? provider;
  try {
    provider = context.read<ConnectivityProvider>();
  } on ProviderNotFoundException {
    provider = null;
  }

  void triggerRetry() {
    if (onRetry != null) {
      onRetry();
    } else if (provider != null) {
      provider.checkConnection();
    }
  }

  if (useDialog) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          key: const Key('offline_warning_dialog'),
          icon: const Icon(
            Icons.wifi_off_rounded,
            color: AppTheme.statusBerisiko,
            size: 32,
          ),
          title: const Text('Tidak Ada Koneksi Internet'),
          content: Text(
            '$resolvedMessage\n\nSilakan aktifkan Wi-Fi atau data seluler, lalu coba lagi.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Tutup'),
            ),
            if (onRetry != null || provider != null)
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(dialogContext).pop();
                  triggerRetry();
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Cek Ulang'),
              ),
          ],
        );
      },
    );
  }

  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger != null) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        key: const Key('offline_warning_snackbar'),
        backgroundColor: AppTheme.statusBerisiko,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 4),
        content: Row(
          children: <Widget>[
            const Icon(
              Icons.wifi_off_rounded,
              color: Colors.white,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                resolvedMessage,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ],
        ),
        action: (onRetry != null || provider != null)
            ? SnackBarAction(
                label: 'Cek Ulang',
                textColor: Colors.white,
                onPressed: triggerRetry,
              )
            : null,
      ),
    );
  }

  return Future<void>.value();
}
