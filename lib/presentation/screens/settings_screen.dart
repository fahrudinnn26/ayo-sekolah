import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/map_tile_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/onboarding_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_logo_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/profile_photo_helper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Label versi resmi yang ditampilkan pada bagian Informasi di [SettingsScreen].
const String kSettingsAppVersionLabel =
    'Versi 2.1.0 (Rilis Final UAS • Provinsi Lampung)';

/// Daftar 5 pertanyaan umum (FAQ) untuk Pusat Bantuan pada [SettingsScreen].
const List<({String question, String answer})> kSettingsFaqItems =
    <({String question, String answer})>[
  (
    question: 'Bagaimana cara menghitung jarak sekolah terdekat?',
    answer:
        'Ayo Sekolah mengukur jarak garis lurus dari lokasi Anda '
        '(GPS atau pilihan wilayah manual) ke titik sekolah. '
        'Jarak ≤ 800 m bertanda Sangat Dekat, 801–1.500 m Cukup Dekat, '
        'dan > 1.500 m Jarak Jauh.',
  ),
  (
    question: 'Apa beda Peta Jalan, Peta Bersih, dan Satelit?',
    answer:
        'Ketiganya gratis. Peta Jalan menampilkan nama jalan dan tempat umum '
        'lengkap; Peta Bersih lebih simpel dan mudah dibaca; Satelit '
        'menampilkan foto udara untuk melihat kondisi gedung dan sekitar.',
  ),
  (
    question: 'Bagaimana fitur Cek Peluang Masuk bekerja?',
    answer:
        'Aplikasi menilai 4 jalur PPDB sekaligus (Zonasi, Prestasi, Afirmasi, '
        'dan Mutasi) berdasarkan jarak rumah, nilai rapor terhadap passing '
        'grade, kartu KIP/PKH/DTKS, dan surat pindah tugas orang tua.',
  ),
  (
    question: 'Apakah Simulasi Daftar langsung mendaftarkan anak ke sekolah?',
    answer:
        'Tidak. Simulasi Daftar hanya ruang latihan mandiri untuk menyimpan '
        'draf data siswa dan cek kelengkapan berkas. Pendaftaran resmi tetap '
        'dilakukan di portal PPDB pemerintah atau langsung di sekolah.',
  ),
  (
    question: 'Fitur apa yang tetap bisa dipakai tanpa internet?',
    answer:
        'Saat tidak ada internet, daftar sekolah yang sudah dimuat, '
        'perbandingan sekolah, dan Cek Peluang Masuk tetap bisa dibuka. '
        'Peta, masuk akun, ubah profil, simpan favorit, dan simpan simulasi '
        'membutuhkan koneksi internet.',
  ),
];

/// Halaman **Pengaturan Aplikasi** (`SettingsScreen`) dengan 4 kelompok utama:
/// 1. **Tampilan & Peta** (Tema Aplikasi & Tampilan Peta Default).
/// 2. **Akun & Keamanan** (Ubah Nama Profil & Reset Kata Sandi — khusus non-Tamu).
/// 3. **Penyimpanan & Data** (Bersihkan Cache Foto).
/// 4. **Bantuan & Informasi** (Pusat Bantuan FAQ, Disclaimer PPDB, Versi).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.onClearCache,
  });

  /// Callback opsional pengganti pembersihan cache disk (untuk pengujian).
  final Future<void> Function()? onClearCache;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isClearingCache = false;

  void _openOnboardingReplay() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext _) => const OnboardingScreen(isReplay: true),
      ),
    );
  }

  bool _hasConnectivityProvider(BuildContext context) {
    try {
      context.read<ConnectivityProvider>();
      return true;
    } on ProviderNotFoundException {
      return false;
    }
  }

  bool _readIsOnline(BuildContext context) {
    try {
      return context.read<ConnectivityProvider>().isOnline;
    } on ProviderNotFoundException {
      return true;
    }
  }

  AppUserModel? _watchCurrentUser(BuildContext context) {
    try {
      return context.select<AuthProvider, AppUserModel?>(
        (AuthProvider provider) => provider.currentUser,
      );
    } on ProviderNotFoundException {
      return null;
    }
  }

  bool _watchAuthLoading(BuildContext context) {
    try {
      return context.select<AuthProvider, bool>(
        (AuthProvider provider) => provider.isLoading,
      );
    } on ProviderNotFoundException {
      return false;
    }
  }

  void _showSnackBar(
    String message, {
    bool isError = false,
    Key? snackBarKey,
  }) {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        key: snackBarKey,
        content: Text(message),
        backgroundColor: isError ? AppTheme.adaptiveError(context) : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleEditDisplayName(AppUserModel user) async {
    if (!_readIsOnline(context)) {
      await showOfflineWarning(context, actionName: 'Ubah Nama Profil');
      return;
    }

    final String? submittedName = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        return _EditDisplayNameDialog(initialName: user.nama);
      },
    );

    if (!mounted || submittedName == null) return;
    if (submittedName == user.nama.trim()) {
      _showSnackBar('Nama profil tidak berubah.');
      return;
    }

    if (!_readIsOnline(context)) {
      await showOfflineWarning(context, actionName: 'Ubah Nama Profil');
      return;
    }

    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool success = await authProvider.updateDisplayName(submittedName);
    if (!mounted) return;

    if (success) {
      _showSnackBar(
        'Nama profil berhasil diperbarui menjadi "$submittedName".',
        snackBarKey: const Key('settings_edit_name_success_snackbar'),
      );
    } else {
      _showSnackBar(
        authProvider.errorMessage ?? 'Gagal memperbarui nama profil.',
        isError: true,
      );
    }
  }

  Future<void> _handleResetPassword(AppUserModel user) async {
    if (!_readIsOnline(context)) {
      await showOfflineWarning(context, actionName: 'Reset Kata Sandi');
      return;
    }

    final String email = user.email.trim();
    if (email.isEmpty) {
      _showSnackBar(
        'Email akun tidak ditemukan untuk pengiriman reset kata sandi.',
        isError: true,
      );
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        final ThemeData theme = Theme.of(dialogContext);
        return AlertDialog(
          key: const Key('settings_reset_password_dialog'),
          icon: Icon(
            Icons.lock_reset_rounded,
            color: theme.colorScheme.primary,
            size: 30,
          ),
          title: const Text('Kirim Tautan Reset Sandi?'),
          content: Text(
            'Kami akan mengirimkan tautan untuk mengubah atau mereset kata '
            'sandi ke alamat email "$email". Periksa kotak masuk atau folder '
            'spam Anda setelah mengirim.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton.icon(
              key: const Key('settings_reset_password_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              icon: const Icon(Icons.send_rounded, size: 17),
              label: const Text('Kirim Tautan'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;
    if (!_readIsOnline(context)) {
      await showOfflineWarning(context, actionName: 'Reset Kata Sandi');
      return;
    }

    final AuthProvider authProvider = context.read<AuthProvider>();
    final bool success = await authProvider.sendPasswordResetEmail(email);
    if (!mounted) return;

    if (success) {
      _showSnackBar(
        'Tautan reset kata sandi telah dikirim ke $email.',
        snackBarKey: const Key('settings_reset_password_success_snackbar'),
      );
    } else {
      _showSnackBar(
        authProvider.errorMessage ?? 'Gagal mengirim tautan reset kata sandi.',
        isError: true,
      );
    }
  }

  Future<void> _handleClearImageCache() async {
    if (_isClearingCache) return;
    setState(() => _isClearingCache = true);

    try {
      if (widget.onClearCache != null) {
        await widget.onClearCache!();
      } else {
        try {
          await DefaultCacheManager().emptyCache();
        } on MissingPluginException {
          // Aman dilewati saat dijalankan pada lingkungan pengujian headless.
        } catch (error) {
          debugPrint('Pembersihan cache disk dilewati: $error');
        }
      }
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();

      if (!mounted) return;
      _showSnackBar(
        'Cache foto berhasil dibersihkan.',
        snackBarKey: const Key('settings_clear_cache_snackbar'),
      );
    } finally {
      if (mounted) {
        setState(() => _isClearingCache = false);
      }
    }
  }

  Future<void> _showFaqSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (BuildContext sheetContext) {
        final ThemeData theme = Theme.of(sheetContext);
        final ColorScheme colorScheme = theme.colorScheme;

        return DraggableScrollableSheet(
          key: const Key('settings_faq_sheet'),
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (BuildContext context, ScrollController scrollController) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 12),
                  child: Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.help_outline_rounded,
                          size: 20,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Pusat Bantuan (FAQ)',
                              style: theme.textTheme.titleLarge,
                            ),
                            Text(
                              '5 pertanyaan umum seputar Ayo Sekolah',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                Expanded(
                  child: ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: kSettingsFaqItems.length,
                    separatorBuilder: (BuildContext context, int index) =>
                        const SizedBox(height: 8),
                    itemBuilder: (BuildContext context, int index) {
                      final ({String question, String answer}) item =
                          kSettingsFaqItems[index];
                      return Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: ExpansionTile(
                          key: Key('settings_faq_item_$index'),
                          tilePadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 4,
                          ),
                          childrenPadding:
                              const EdgeInsets.fromLTRB(14, 0, 14, 14),
                          leading: CircleAvatar(
                            radius: 14,
                            backgroundColor: colorScheme.primaryContainer,
                            child: Text(
                              '${index + 1}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          title: Text(
                            item.question,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              height: 1.3,
                            ),
                          ),
                          children: <Widget>[
                            const Divider(height: 12),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                item.answer,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurface,
                                  height: 1.48,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showDisclaimerDialog() async {
    await showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) {
        final ThemeData theme = Theme.of(dialogContext);
        return AlertDialog(
          key: const Key('settings_disclaimer_dialog'),
          icon: Icon(
            Icons.gavel_rounded,
            color: AppTheme.adaptiveWaspada(dialogContext),
            size: 28,
          ),
          title: const Text('Disclaimer Simulasi'),
          content: Text(
            'Ayo Sekolah adalah aplikasi panduan dan latihan mandiri untuk '
            'membantu orang tua serta calon siswa di Provinsi Lampung.\n\n'
            'Seluruh hitungan jarak, perkiraan peluang masuk, dan draf '
            'simulasi bersifat perkiraan awal, bukan hasil seleksi resmi. '
            'Pastikan selalu mengecek jadwal, kuota, dan mendaftar melalui '
            'portal resmi Dinas Pendidikan atau panitia sekolah.',
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.48),
          ),
          actions: <Widget>[
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Saya Mengerti'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final SettingsProvider settings = context.watch<SettingsProvider>();
    final AppUserModel? currentUser = _watchCurrentUser(context);
    final bool isRegisteredUser = currentUser != null && !currentUser.isGuest;
    final bool isAuthBusy = _watchAuthLoading(context);
    final bool hasConnectivity = _hasConnectivityProvider(context);

    return Scaffold(
      key: const Key('settings_screen'),
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text('Pengaturan'),
            Text(
              'Tema, Peta, Akun & Bantuan',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: Colors.white70,
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: <Widget>[
          if (hasConnectivity) const OfflineBanner(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: <Widget>[
                // =============================================================
                // 1. TAMPILAN & PETA
                // =============================================================
                const _SettingsSectionHeader(
                  key: Key('settings_section_appearance'),
                  icon: Icons.palette_outlined,
                  title: 'Tampilan & Peta',
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.contrast_rounded,
                              size: 18,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tema Aplikasi',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              settings.themeModeLabel,
                              key: const Key('settings_active_theme_label'),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _ThemeOptionChip(
                                key: const Key('settings_theme_light'),
                                icon: Icons.light_mode_rounded,
                                label: 'Terang',
                                isSelected:
                                    settings.themeMode == ThemeMode.light,
                                onTap: () =>
                                    settings.setThemeMode(ThemeMode.light),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _ThemeOptionChip(
                                key: const Key('settings_theme_dark'),
                                icon: Icons.dark_mode_rounded,
                                label: 'Gelap',
                                isSelected:
                                    settings.themeMode == ThemeMode.dark,
                                onTap: () =>
                                    settings.setThemeMode(ThemeMode.dark),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _ThemeOptionChip(
                                key: const Key('settings_theme_system'),
                                icon: Icons.brightness_auto_rounded,
                                label: 'Ikuti Sistem',
                                isSelected:
                                    settings.themeMode == ThemeMode.system,
                                onTap: () =>
                                    settings.setThemeMode(ThemeMode.system),
                              ),
                            ),
                          ],
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Divider(),
                        ),
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.layers_rounded,
                              size: 18,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tampilan Peta Default',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              settings.defaultMapLayer.label,
                              key: const Key('settings_active_map_layer_label'),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ...MapLayerType.values.map((MapLayerType layer) {
                          final bool isSelected =
                              settings.defaultMapLayer == layer;
                          final String tileTitle = layer == MapLayerType.osm
                              ? 'Peta Jalan OSM'
                              : layer.label;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: _MapLayerOptionTile(
                              key: Key(
                                'settings_map_layer_${layer.storageKey}',
                              ),
                              layer: layer,
                              title: tileTitle,
                              isSelected: isSelected,
                              onTap: () => settings.setDefaultMapLayer(layer),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ),

                // =============================================================
                // 2. AKUN & KEAMANAN (khusus pengguna terdaftar / non-Tamu)
                // =============================================================
                if (isRegisteredUser) ...<Widget>[
                  const SizedBox(height: 22),
                  const _SettingsSectionHeader(
                    key: Key('settings_section_account'),
                    icon: Icons.security_rounded,
                    title: 'Akun & Keamanan',
                  ),
                  const SizedBox(height: 8),
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: <Widget>[
                        ListTile(
                          key: const Key('settings_change_photo_tile'),
                          enabled: !isAuthBusy,
                          leading: _TileIconBadge(
                            icon: Icons.photo_camera_outlined,
                            color: AppTheme.adaptiveInfo(context),
                            background: AppTheme.adaptiveInfoBg(context),
                          ),
                          title: const Text(
                            'Ganti Foto Profil',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            currentUser.hasPhoto
                                ? 'Ubah atau hapus foto profil'
                                : 'Pasang foto dari galeri atau kamera',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => showChangeProfilePhotoSheet(context),
                        ),
                        const Divider(indent: 62, endIndent: 16),
                        ListTile(
                          key: const Key('settings_edit_name_tile'),
                          enabled: !isAuthBusy,
                          leading: _TileIconBadge(
                            icon: Icons.edit_outlined,
                            color: colorScheme.primary,
                            background: colorScheme.primaryContainer,
                          ),
                          title: const Text(
                            'Ubah Nama Profil',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            currentUser.nama,
                            key: const Key('settings_current_name_subtitle'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _handleEditDisplayName(currentUser),
                        ),
                        const Divider(indent: 62, endIndent: 16),
                        ListTile(
                          key: const Key('settings_reset_password_tile'),
                          enabled: !isAuthBusy,
                          leading: _TileIconBadge(
                            icon: Icons.lock_reset_rounded,
                            color: AppTheme.adaptiveWaspada(context),
                            background: AppTheme.adaptiveWaspadaBg(context),
                          ),
                          title: const Text(
                            'Ubah / Reset Kata Sandi',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            'Kirim tautan reset ke ${currentUser.email}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _handleResetPassword(currentUser),
                        ),
                      ],
                    ),
                  ),
                ],

                // =============================================================
                // 3. PENYIMPANAN & DATA
                // =============================================================
                const SizedBox(height: 22),
                const _SettingsSectionHeader(
                  key: Key('settings_section_storage'),
                  icon: Icons.storage_rounded,
                  title: 'Penyimpanan & Data',
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    key: const Key('settings_clear_cache_tile'),
                    enabled: !_isClearingCache,
                    leading: _TileIconBadge(
                      icon: Icons.cleaning_services_outlined,
                      color: AppTheme.adaptiveSecondaryText(context),
                      background: AppTheme.adaptiveSecondaryContainer(context),
                    ),
                    title: const Text(
                      'Bersihkan Cache Foto',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Hapus sementara foto gedung & fasilitas yang tersimpan',
                    ),
                    trailing: _isClearingCache
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.primary,
                            ),
                          )
                        : const Icon(Icons.chevron_right_rounded),
                    onTap: _handleClearImageCache,
                  ),
                ),

                // =============================================================
                // 4. BANTUAN & INFORMASI
                // =============================================================
                const SizedBox(height: 22),
                const _SettingsSectionHeader(
                  key: Key('settings_section_info'),
                  icon: Icons.info_outline_rounded,
                  title: 'Bantuan & Informasi',
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: <Widget>[
                      ListTile(
                        key: const Key('settings_faq_tile'),
                        leading: _TileIconBadge(
                          icon: Icons.help_outline_rounded,
                          color: AppTheme.adaptiveInfo(context),
                          background: AppTheme.adaptiveInfoBg(context),
                        ),
                        title: const Text(
                          'Pusat Bantuan (FAQ)',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Sekolah terdekat, peluang masuk & simulasi',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _showFaqSheet,
                      ),
                      const Divider(indent: 62, endIndent: 16),
                      ListTile(
                        key: const Key('settings_onboarding_tile'),
                        leading: _TileIconBadge(
                          icon: Icons.slideshow_rounded,
                          color: colorScheme.primary,
                          background: colorScheme.primaryContainer,
                        ),
                        title: const Text(
                          'Lihat Panduan Awal (Onboarding)',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Buka ulang 3 slide pengenalan aplikasi',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _openOnboardingReplay,
                      ),
                      const Divider(indent: 62, endIndent: 16),
                      ListTile(
                        key: const Key('settings_disclaimer_tile'),
                        leading: _TileIconBadge(
                          icon: Icons.gavel_rounded,
                          color: AppTheme.adaptiveWaspada(context),
                          background: AppTheme.adaptiveWaspadaBg(context),
                        ),
                        title: const Text(
                          'Disclaimer PPDB',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Ketentuan simulasi mandiri & verifikasi resmi',
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: _showDisclaimerDialog,
                      ),
                      const Divider(indent: 62, endIndent: 16),
                      ListTile(
                        key: const Key('settings_version_tile'),
                        leading: const AppLogoWidget(
                          size: 40,
                          showShadow: false,
                        ),
                        title: const Text(
                          'Versi Aplikasi',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(kSettingsAppVersionLabel),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSectionHeader extends StatelessWidget {
  const _SettingsSectionHeader({
    super.key,
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Icon(icon, size: 18, color: colorScheme.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
      ],
    );
  }
}

class _TileIconBadge extends StatelessWidget {
  const _TileIconBadge({
    required this.icon,
    required this.color,
    required this.background,
  });

  final IconData icon;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Icon(icon, size: 20, color: color),
    );
  }
}

class _ThemeOptionChip extends StatelessWidget {
  const _ThemeOptionChip({
    super.key,
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Tema $label',
      child: Material(
        color: isSelected
            ? colorScheme.primaryContainer
            : AppTheme.adaptiveSubtleSurface(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color:
                isSelected ? colorScheme.primary : colorScheme.outlineVariant,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: 56,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    icon,
                    size: 19,
                    color: isSelected
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight:
                          isSelected ? FontWeight.w700 : FontWeight.w600,
                      color: isSelected
                          ? colorScheme.onPrimaryContainer
                          : colorScheme.onSurface,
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

class _MapLayerOptionTile extends StatelessWidget {
  const _MapLayerOptionTile({
    super.key,
    required this.layer,
    required this.title,
    required this.isSelected,
    required this.onTap,
  });

  final MapLayerType layer;
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Layer peta $title',
      child: Material(
        color: isSelected
            ? colorScheme.primaryContainer.withValues(alpha: 0.55)
            : AppTheme.adaptiveSubtleSurface(context),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color:
                isSelected ? colorScheme.primary : colorScheme.outlineVariant,
            width: isSelected ? 1.4 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppTheme.minTouchTargetSize,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: <Widget>[
                  Icon(
                    layer.icon,
                    size: 20,
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                isSelected ? FontWeight.w700 : FontWeight.w600,
                            color: colorScheme.onSurface,
                          ),
                        ),
                        Text(
                          layer.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: isSelected
                        ? colorScheme.primary
                        : colorScheme.outline,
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

/// Dialog edit nama profil yang mengelola siklus hidup `TextEditingController`
/// sendiri agar aman dari error `used after being disposed` saat animasi tutup.
class _EditDisplayNameDialog extends StatefulWidget {
  const _EditDisplayNameDialog({required this.initialName});

  final String initialName;

  @override
  State<_EditDisplayNameDialog> createState() => _EditDisplayNameDialogState();
}

class _EditDisplayNameDialogState extends State<_EditDisplayNameDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() ?? false) {
      Navigator.of(context).pop(_nameController.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return AlertDialog(
      key: const Key('settings_edit_name_dialog'),
      icon: Icon(
        Icons.badge_outlined,
        color: theme.colorScheme.primary,
        size: 28,
      ),
      title: const Text('Ubah Nama Profil'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          key: const Key('settings_edit_name_field'),
          controller: _nameController,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Nama Lengkap',
            hintText: 'Masukkan nama profil baru',
            prefixIcon: Icon(Icons.person_outline_rounded),
          ),
          validator: (String? value) {
            final String trimmed = value?.trim() ?? '';
            if (trimmed.isEmpty) {
              return 'Nama profil tidak boleh kosong.';
            }
            if (trimmed.length < 2) {
              return 'Nama profil minimal 2 karakter.';
            }
            return null;
          },
          onFieldSubmitted: (_) => _submit(),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          key: const Key('settings_edit_name_save_button'),
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
