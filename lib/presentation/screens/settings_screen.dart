import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/map_tile_constants.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/settings_provider.dart';
import 'package:ayo_sekolah/presentation/screens/developer_about_screen.dart';
import 'package:ayo_sekolah/presentation/screens/onboarding_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/app_logo_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/app_page_route.dart';
import 'package:ayo_sekolah/presentation/widgets/fluid_animations.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/premium_icon_badge.dart';
import 'package:ayo_sekolah/presentation/widgets/profile_photo_helper.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Label versi resmi yang ditampilkan pada footer [SettingsScreen],
/// [ProfileScreen], dan [DeveloperAboutScreen].
const String kSettingsAppVersionLabel =
    'Versi 2.3.1 (Rilis Final UAS • Provinsi Lampung)';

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

/// Halaman **Pengaturan Aplikasi** (`SettingsScreen`) dengan tata letak
/// **Grouped Settings Cards** modern berikon [PremiumIconBadge] tematik:
/// 1. **Tampilan & Peta** (Tema Aplikasi & Tampilan Peta Default).
/// 2. **Akun** (khusus akun terdaftar: Ganti Foto, Ubah Nama, Reset Sandi).
/// 3. **Penyimpanan** (Bersihkan Cache Foto).
/// 4. **Bantuan & Informasi** (FAQ, Panduan Awal, Disclaimer, Tentang Pengembang).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.onClearCache,
    this.onOpenDeveloperAbout,
    this.onReplayTutorial,
  });

  /// Callback opsional pengganti pembersihan cache disk (untuk pengujian).
  final Future<void> Function()? onClearCache;

  /// Callback opsional saat menu **Tentang Pengembang** diketuk.
  final VoidCallback? onOpenDeveloperAbout;

  /// Callback opsional saat menu **Ulangi Tutorial Aplikasi** diketuk.
  final VoidCallback? onReplayTutorial;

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

  void _handleReplayTutorial() {
    HapticFeedback.selectionClick();
    if (widget.onReplayTutorial != null) {
      widget.onReplayTutorial!();
      return;
    }
    final SettingsProvider settings = context.read<SettingsProvider>();
    final NavigatorState navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
    }
    settings.triggerReplayTutorial();
  }

  void _openDeveloperAbout() {
    if (widget.onOpenDeveloperAbout != null) {
      widget.onOpenDeveloperAbout!();
      return;
    }
    Navigator.of(context).push(
      AppPageRoute<void>(
        builder: (BuildContext _) => const DeveloperAboutScreen(),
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
      HapticFeedback.lightImpact();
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
        return AlertDialog(
          key: const Key('settings_reset_password_dialog'),
          icon: const Center(
            child: PremiumIconBadge.amber(
              icon: Icons.lock_reset_rounded,
              size: 46,
              borderRadius: 14,
              iconSize: 23,
            ),
          ),
          title: const Text('Kirim Tautan Reset Sandi?'),
          content: Text(
            'Kami akan mengirimkan tautan untuk mengubah kata sandi ke '
            '"$email". Periksa kotak masuk atau folder spam setelah mengirim.',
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
      HapticFeedback.lightImpact();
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
      HapticFeedback.lightImpact();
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
                      const PremiumIconBadge.blue(
                        icon: Icons.help_rounded,
                        size: 40,
                      ),
                      const SizedBox(width: 12),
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
          icon: const Center(
            child: PremiumIconBadge.orange(
              icon: Icons.gavel_rounded,
              size: 46,
              borderRadius: 14,
              iconSize: 23,
            ),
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
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: colorScheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        shape: Border(
          bottom: BorderSide(color: AppTheme.adaptiveBorder(context), width: 1),
        ),
        iconTheme: IconThemeData(color: colorScheme.onSurface),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'Pengaturan',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.45,
                color: colorScheme.onSurface,
              ),
            ),
            Text(
              'Tema, peta, akun & info',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: colorScheme.onSurfaceVariant,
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
              physics: kFluidScrollPhysics,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
              children: <Widget>[
                // =============================================================
                // 1. GRUP TAMPILAN & PETA
                // =============================================================
                StaggeredFadeSlide(
                  index: 0,
                  verticalOffset: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const _SettingsGroupLabel(
                        key: Key('settings_section_appearance'),
                        title: 'Tampilan & Peta',
                      ),
                      const SizedBox(height: 8),
                      _SettingsGroupCard(
                        children: <Widget>[
                          // Tema Aplikasi (Segmented Control Modern)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    const PremiumIconBadge.emerald(
                                      icon: Icons.palette_rounded,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Tema Aplikasi',
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                          Text(
                                            settings.themeModeLabel,
                                            key: const Key(
                                              'settings_active_theme_label',
                                            ),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: colorScheme.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                _ThemeSegmentedControl(
                                  activeMode: settings.themeMode,
                                  onSelected: (ThemeMode mode) {
                                    HapticFeedback.selectionClick();
                                    settings.setThemeMode(mode);
                                  },
                                ),
                              ],
                            ),
                          ),
                          const Divider(indent: 14, endIndent: 14),

                          // Tampilan Peta Default
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    const PremiumIconBadge.sky(
                                      icon: Icons.map_rounded,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Tampilan Peta Default',
                                            style: theme.textTheme.titleSmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 14.5,
                                            ),
                                          ),
                                          Text(
                                            settings.defaultMapLayer.label,
                                            key: const Key(
                                              'settings_active_map_layer_label',
                                            ),
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: colorScheme.primary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ...MapLayerType.values.asMap().entries.map(
                                  (MapEntry<int, MapLayerType> entry) {
                                    final MapLayerType layer = entry.value;
                                    final bool isSelected =
                                        settings.defaultMapLayer == layer;
                                    return Padding(
                                      padding: EdgeInsets.only(
                                        top: entry.key == 0 ? 0 : 8,
                                      ),
                                      child: _MapLayerOptionTile(
                                        key: Key(
                                          'settings_map_layer_${layer.storageKey}',
                                        ),
                                        layer: layer,
                                        isSelected: isSelected,
                                        onTap: () {
                                          HapticFeedback.selectionClick();
                                          settings.setDefaultMapLayer(layer);
                                        },
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // =============================================================
                // 2. GRUP AKUN (khusus akun terdaftar / non-Tamu)
                // =============================================================
                if (isRegisteredUser) ...<Widget>[
                  const SizedBox(height: 22),
                  StaggeredFadeSlide(
                    index: 1,
                    verticalOffset: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const _SettingsGroupLabel(
                          key: Key('settings_section_account'),
                          title: 'Akun',
                        ),
                        const SizedBox(height: 8),
                        _SettingsGroupCard(
                          children: <Widget>[
                            _SettingsMenuTile(
                              tileKey: const Key('settings_change_photo_tile'),
                              enabled: !isAuthBusy,
                              badge: const PremiumIconBadge.sky(
                                icon: Icons.photo_camera_rounded,
                              ),
                              title: 'Ganti Foto Profil',
                              subtitle: currentUser.hasPhoto
                                  ? 'Ubah atau hapus foto profil'
                                  : 'Pasang foto dari galeri atau kamera',
                              onTap: () => showChangeProfilePhotoSheet(context),
                            ),
                            const Divider(indent: 66, endIndent: 14),
                            _SettingsMenuTile(
                              tileKey: const Key('settings_edit_name_tile'),
                              subtitleKey:
                                  const Key('settings_current_name_subtitle'),
                              enabled: !isAuthBusy,
                              badge: const PremiumIconBadge.indigo(
                                icon: Icons.badge_rounded,
                              ),
                              title: 'Ubah Nama Profil',
                              subtitle: currentUser.nama,
                              onTap: () => _handleEditDisplayName(currentUser),
                            ),
                            const Divider(indent: 66, endIndent: 14),
                            _SettingsMenuTile(
                              tileKey:
                                  const Key('settings_reset_password_tile'),
                              enabled: !isAuthBusy,
                              badge: const PremiumIconBadge.amber(
                                icon: Icons.lock_reset_rounded,
                              ),
                              title: 'Reset Kata Sandi',
                              subtitle: 'Kirim tautan ke ${currentUser.email}',
                              onTap: () => _handleResetPassword(currentUser),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],

                // =============================================================
                // 3. GRUP PENYIMPANAN
                // =============================================================
                const SizedBox(height: 22),
                StaggeredFadeSlide(
                  index: isRegisteredUser ? 2 : 1,
                  verticalOffset: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const _SettingsGroupLabel(
                        key: Key('settings_section_storage'),
                        title: 'Penyimpanan',
                      ),
                      const SizedBox(height: 8),
                      _SettingsGroupCard(
                        children: <Widget>[
                          _SettingsMenuTile(
                            tileKey: const Key('settings_clear_cache_tile'),
                            enabled: !_isClearingCache,
                            badge: const PremiumIconBadge.teal(
                              icon: Icons.cleaning_services_rounded,
                            ),
                            title: 'Bersihkan Cache Foto',
                            subtitle: 'Hapus salinan foto sementara',
                            trailing: _isClearingCache
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: colorScheme.primary,
                                    ),
                                  )
                                : null,
                            onTap: _handleClearImageCache,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // =============================================================
                // 4. GRUP BANTUAN & INFORMASI
                // =============================================================
                const SizedBox(height: 22),
                StaggeredFadeSlide(
                  index: isRegisteredUser ? 3 : 2,
                  verticalOffset: 12,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      const _SettingsGroupLabel(
                        key: Key('settings_section_info'),
                        title: 'Bantuan & Informasi',
                      ),
                      const SizedBox(height: 8),
                      _SettingsGroupCard(
                        children: <Widget>[
                          _SettingsMenuTile(
                            tileKey: const Key('settings_faq_tile'),
                            badge: const PremiumIconBadge.blue(
                              icon: Icons.help_rounded,
                            ),
                            title: 'Pusat Bantuan (FAQ)',
                            subtitle: 'Sekolah terdekat, peluang & simulasi',
                            onTap: _showFaqSheet,
                          ),
                          const Divider(indent: 66, endIndent: 14),
                          _SettingsMenuTile(
                            tileKey: const Key('settings_replay_tutorial_tile'),
                            badge: const PremiumIconBadge.teal(
                              icon: Icons.tour_rounded,
                            ),
                            title: 'Ulangi Tutorial Aplikasi',
                            subtitle: 'Putar ulang tur lintas 4 tab (6 langkah)',
                            onTap: _handleReplayTutorial,
                          ),
                          const Divider(indent: 66, endIndent: 14),
                          _SettingsMenuTile(
                            tileKey: const Key('settings_onboarding_tile'),
                            badge: const PremiumIconBadge.indigo(
                              icon: Icons.slideshow_rounded,
                            ),
                            title: 'Lihat Panduan Awal',
                            subtitle: 'Putar ulang 3 slide pengenalan',
                            onTap: _openOnboardingReplay,
                          ),
                          const Divider(indent: 66, endIndent: 14),
                          _SettingsMenuTile(
                            tileKey: const Key('settings_disclaimer_tile'),
                            badge: const PremiumIconBadge.orange(
                              icon: Icons.gavel_rounded,
                            ),
                            title: 'Disclaimer Simulasi',
                            subtitle: 'Ketentuan latihan & daftar resmi',
                            onTap: _showDisclaimerDialog,
                          ),
                          const Divider(indent: 66, endIndent: 14),
                          _SettingsMenuTile(
                            tileKey:
                                const Key('settings_developer_about_tile'),
                            badge: const PremiumIconBadge.violet(
                              icon: Icons.code_rounded,
                            ),
                            title: 'Tentang Pengembang',
                            subtitle: 'Profil pembuat & info aplikasi',
                            onTap: _openDeveloperAbout,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // =============================================================
                // FOOTER VERSI RINGKAS
                // =============================================================
                const SizedBox(height: 26),
                Column(
                  key: const Key('settings_version_tile'),
                  children: <Widget>[
                    const AppLogoWidget(
                      size: 36,
                      borderRadiusFactor: 0.28,
                      showShadow: false,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Ayo Sekolah',
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      kSettingsAppVersionLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: AppTheme.adaptiveTextHint(context),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsGroupLabel extends StatelessWidget {
  const _SettingsGroupLabel({
    super.key,
    required this.title,
  });

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Text(
        title,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        border: Border.all(color: AppTheme.adaptiveBorder(context), width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}

class _SettingsMenuTile extends StatelessWidget {
  const _SettingsMenuTile({
    this.tileKey,
    this.subtitleKey,
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.enabled = true,
    this.trailing,
  });

  final Key? tileKey;
  final Key? subtitleKey;
  final Widget badge;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool enabled;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      key: tileKey,
      enabled: enabled,
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      leading: badge,
      title: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          fontSize: 14.5,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        key: subtitleKey,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12.5,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: trailing ??
          Icon(
            Icons.chevron_right_rounded,
            color: colorScheme.onSurfaceVariant,
          ),
    );
  }
}

/// *Segmented control* modern 3 pilihan tema: **Terang**, **Gelap**, **Sistem**.
class _ThemeSegmentedControl extends StatelessWidget {
  const _ThemeSegmentedControl({
    required this.activeMode,
    required this.onSelected,
  });

  final ThemeMode activeMode;
  final ValueChanged<ThemeMode> onSelected;

  static const List<({ThemeMode mode, Key key, IconData icon, String label})>
      _options = <({ThemeMode mode, Key key, IconData icon, String label})>[
    (
      mode: ThemeMode.light,
      key: Key('settings_theme_light'),
      icon: Icons.light_mode_rounded,
      label: 'Terang',
    ),
    (
      mode: ThemeMode.dark,
      key: Key('settings_theme_dark'),
      icon: Icons.dark_mode_rounded,
      label: 'Gelap',
    ),
    (
      mode: ThemeMode.system,
      key: Key('settings_theme_system'),
      icon: Icons.brightness_auto_rounded,
      label: 'Sistem',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);

    return Container(
      padding: const EdgeInsets.all(3.5),
      decoration: BoxDecoration(
        color: AppTheme.adaptiveElevated(context),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: _options.map((option) {
          final bool isSelected = activeMode == option.mode;
          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: 'Tema ${option.label}',
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: isSelected
                      ? (isDark ? colorScheme.primaryContainer : theme.cardColor)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: isSelected
                      ? Border.all(
                          color: colorScheme.primary.withValues(
                            alpha: isDark ? 0.55 : 0.28,
                          ),
                        )
                      : null,
                  boxShadow: isSelected && !isDark
                      ? const <BoxShadow>[
                          BoxShadow(
                            color: Color(0x140F172A),
                            blurRadius: 6,
                            offset: Offset(0, 1.5),
                          ),
                        ]
                      : null,
                ),
                child: Material(
                  type: MaterialType.transparency,
                  borderRadius: BorderRadius.circular(10),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: option.key,
                    onTap: () => onSelected(option.mode),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppTheme.minTouchTargetSize,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              option.icon,
                              size: 16,
                              color: isSelected
                                  ? (isDark
                                      ? colorScheme.onPrimaryContainer
                                      : colorScheme.primary)
                                  : colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                option.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: isSelected
                                      ? (isDark
                                          ? colorScheme.onPrimaryContainer
                                          : colorScheme.primary)
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _MapLayerOptionTile extends StatelessWidget {
  const _MapLayerOptionTile({
    super.key,
    required this.layer,
    required this.isSelected,
    required this.onTap,
  });

  final MapLayerType layer;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final bool isDark = AppTheme.isDark(context);
    return Semantics(
      button: true,
      selected: isSelected,
      label: 'Tampilan peta ${layer.label}',
      child: Material(
        color: isSelected
            ? colorScheme.primaryContainer.withValues(alpha: isDark ? 0.48 : 0.52)
            : AppTheme.adaptiveElevated(context)
                .withValues(alpha: isDark ? 0.55 : 0.52),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: isSelected
              ? BorderSide(
                  color: colorScheme.primary.withValues(alpha: 0.55),
                  width: 1.2,
                )
              : BorderSide.none,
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
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? colorScheme.primary.withValues(alpha: 0.16)
                          : AppTheme.adaptiveElevated(context),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      layer.icon,
                      size: 18,
                      color: isSelected
                          ? (isDark
                              ? colorScheme.onPrimaryContainer
                              : colorScheme.primary)
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          layer.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
                            fontSize: 11.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    isSelected
                        ? Icons.check_circle_rounded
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
    return AlertDialog(
      key: const Key('settings_edit_name_dialog'),
      icon: const Center(
        child: PremiumIconBadge.indigo(
          icon: Icons.badge_rounded,
          size: 46,
          borderRadius: 14,
          iconSize: 23,
        ),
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
