import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Membaca status bookmark [schoolId] secara aman dari [AuthProvider] tanpa
/// melempar error apabila widget diuji secara terpisah tanpa `AuthProvider`.
bool watchIsSchoolBookmarked(BuildContext context, String schoolId) {
  try {
    return context.select<AuthProvider, bool>(
      (AuthProvider provider) => provider.isBookmarked(schoolId),
    );
  } on ProviderNotFoundException {
    return false;
  }
}

/// Menampilkan dialog ramah kepada pengguna **Tamu** yang menawarkan pindah
/// ke halaman Login / Daftar Akun.
Future<void> showGuestAccountRequiredDialog(
  BuildContext context, {
  required String featureName,
  required String description,
}) async {
  AuthProvider? authProvider;
  try {
    authProvider = context.read<AuthProvider>();
  } on ProviderNotFoundException {
    authProvider = null;
  }

  final bool? goToAuth = await showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) {
      return AlertDialog(
        key: const Key('guest_auth_prompt_dialog'),
        icon: const Icon(
          Icons.lock_person_outlined,
          color: AppTheme.primaryBlue,
          size: 32,
        ),
        title: Text('Masuk untuk $featureName'),
        content: Text(description),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Nanti Saja'),
          ),
          FilledButton.icon(
            key: const Key('guest_auth_prompt_login_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            icon: const Icon(Icons.login_rounded, size: 18),
            label: const Text('Masuk / Daftar'),
          ),
        ],
      );
    },
  );

  if (goToAuth != true || !context.mounted || authProvider == null) return;

  Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
  await authProvider.logout();
}

/// Menjalankan aksi toggle bookmark untuk [school] lengkap dengan proteksi
/// peran Tamu (dialog ramah) dan pengecekan status offline (`showOfflineWarning`).
Future<void> handleToggleSchoolBookmark(
  BuildContext context,
  SchoolModel school,
) async {
  AuthProvider? authProvider;
  try {
    authProvider = context.read<AuthProvider>();
  } on ProviderNotFoundException {
    authProvider = null;
  }

  if (authProvider == null ||
      authProvider.currentUser == null ||
      authProvider.isGuest) {
    await showGuestAccountRequiredDialog(
      context,
      featureName: 'Simpan Bookmark',
      description:
          'Anda sedang menggunakan Mode Tamu. Masuk atau daftar akun terlebih '
          'dahulu untuk menyimpan "${school.namaSekolah}" ke daftar Sekolah Impian.',
    );
    return;
  }

  bool isOnline = true;
  try {
    isOnline = context.read<ConnectivityProvider>().isOnline;
  } on ProviderNotFoundException {
    isOnline = true;
  }

  if (!isOnline) {
    await showOfflineWarning(
      context,
      actionName: 'Bookmark Sekolah',
    );
    return;
  }

  final bool wasBookmarked = authProvider.isBookmarked(school.idSchool);
  HapticFeedback.lightImpact();
  final bool success = await authProvider.toggleBookmark(school.idSchool);
  if (!context.mounted) return;

  final ScaffoldMessengerState? messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger.hideCurrentSnackBar();

  if (success) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          wasBookmarked
              ? '${school.namaSekolah} dihapus dari Sekolah Impian.'
              : '${school.namaSekolah} disimpan ke Sekolah Impian.',
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  } else if (authProvider.errorMessage != null) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(authProvider.errorMessage!),
        backgroundColor: AppTheme.statusBerisiko,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
