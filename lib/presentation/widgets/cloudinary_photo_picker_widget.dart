import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/cloudinary_constants.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/cloudinary_service.dart';
import 'package:ayo_sekolah/data/services/connectivity_service.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Widget reusable untuk memilih dan mengunggah foto dokumentasi sekolah /
/// fasilitas ke **Cloudinary** (`x4dvinpt` / `ayo_sekolah_upload`).
///
/// Fitur utama:
/// - Pilihan sumber **Galeri** atau **Kamera** melalui `image_picker` dengan
///   kompresi ringan (`imageQuality: 75`, `maxWidth: 1280`).
/// - Pratinjau foto saat ini menggunakan [SchoolPhotoView].
/// - Indikator loading saat proses unggah berlangsung.
/// - Lencana status otomatis apabila foto terverifikasi berasal dari
///   Cloudinary (`res.cloudinary.com/x4dvinpt`).
/// - Proteksi cek offline melalui [ConnectivityProvider.isOnline] dan
///   [showOfflineWarning].
/// - Opsi input / edit URL foto langsung secara manual sebagai fallback
///   untuk kemudahan pengujian.
class CloudinaryPhotoPickerWidget extends StatefulWidget {
  const CloudinaryPhotoPickerWidget({
    super.key,
    required this.imageUrl,
    required this.onImageUrlChanged,
    this.label = 'Dokumentasi Foto',
    this.helperText,
    this.errorText,
    this.isRequired = false,
    this.previewHeight = 180,
    this.folder = CloudinaryConstants.folder,
    this.uploadButtonLabel = 'Unggah Foto',
    this.fallbackLabel = 'Belum ada foto dokumentasi',
    this.allowManualUrlInput = true,
    this.enableClear = true,
    this.cloudinaryService,
    this.imagePicker,
  });

  /// URL foto yang sedang aktif (kosong jika belum dipilih).
  final String imageUrl;

  /// Dipanggil setiap kali URL foto berubah (hasil upload Cloudinary, input
  /// manual URL, atau dihapus).
  final ValueChanged<String> onImageUrlChanged;

  /// Judul bagian foto.
  final String label;

  /// Teks bantuan opsional di bawah judul.
  final String? helperText;

  /// Pesan validasi error dari form pemanggil (misal saat wajib diisi).
  final String? errorText;

  /// Menampilkan tanda wajib (`*`) pada judul.
  final bool isRequired;

  /// Tinggi area pratinjau foto.
  final double previewHeight;

  /// Nama folder tujuan pada Cloudinary (default: `ayo_sekolah`).
  final String folder;

  /// Label tombol utama unggah foto.
  final String uploadButtonLabel;

  /// Label fallback ketika pratinjau belum memiliki foto.
  final String fallbackLabel;

  /// Menampilkan opsi input/edit URL foto langsung (fallback/pengujian).
  final bool allowManualUrlInput;

  /// Menampilkan tombol hapus foto ketika [imageUrl] terisi.
  final bool enableClear;

  /// Layanan Cloudinary opsional untuk injeksi dependensi / pengujian.
  final CloudinaryService? cloudinaryService;

  /// Instance `ImagePicker` opsional untuk pengujian.
  final ImagePicker? imagePicker;

  /// Kualitas kompresi gambar (0–100) agar ukuran unggahan ringan.
  static const int defaultImageQuality = 75;

  /// Lebar maksimum gambar (px) saat diambil dari galeri / kamera.
  static const double defaultMaxWidth = 1280;

  @override
  State<CloudinaryPhotoPickerWidget> createState() =>
      _CloudinaryPhotoPickerWidgetState();
}

class _CloudinaryPhotoPickerWidgetState
    extends State<CloudinaryPhotoPickerWidget> {
  late final TextEditingController _manualUrlController;
  bool _isUploading = false;
  bool _showManualUrlEditor = false;
  String? _localError;

  @override
  void initState() {
    super.initState();
    _manualUrlController = TextEditingController(text: widget.imageUrl.trim());
  }

  @override
  void didUpdateWidget(covariant CloudinaryPhotoPickerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      final String trimmed = widget.imageUrl.trim();
      if (_manualUrlController.text.trim() != trimmed) {
        _manualUrlController.text = trimmed;
      }
      if (trimmed.isNotEmpty && _localError != null) {
        _localError = null;
      }
    }
  }

  @override
  void dispose() {
    _manualUrlController.dispose();
    super.dispose();
  }

  bool _isOnlineInContext() {
    try {
      return context.read<ConnectivityProvider>().isOnline;
    } on ProviderNotFoundException {
      return true;
    }
  }

  CloudinaryService _resolveCloudinaryService() {
    if (widget.cloudinaryService != null) {
      return widget.cloudinaryService!;
    }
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

  static bool _isValidHttpUrl(String raw) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final Uri? uri = Uri.tryParse(trimmed);
    if (uri == null || uri.host.isEmpty) return false;
    return uri.scheme == 'http' || uri.scheme == 'https';
  }

  Future<void> _openSourcePickerSheet() async {
    if (_isUploading) return;

    if (!_isOnlineInContext()) {
      await showOfflineWarning(
        context,
        actionName: 'Unggah Foto ke Cloudinary',
      );
      return;
    }

    final ImageSource? selectedSource = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Pilih Sumber Foto',
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Foto otomatis dikompresi ringan (maks. lebar 1280px) dan '
                  'diunggah ke Cloudinary (${CloudinaryConstants.cloudName}).',
                  style: Theme.of(sheetContext).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                ListTile(
                  key: const Key('cloudinary_pick_gallery_option'),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.photo_library_outlined,
                      color: AppTheme.primaryDark,
                    ),
                  ),
                  title: const Text(
                    'Pilih dari Galeri',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Ambil foto yang tersimpan di perangkat'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppTheme.dividerColor),
                  ),
                  onTap: () =>
                      Navigator.of(sheetContext).pop(ImageSource.gallery),
                ),
                const SizedBox(height: 10),
                ListTile(
                  key: const Key('cloudinary_pick_camera_option'),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.photo_camera_outlined,
                      color: AppTheme.secondaryDark,
                    ),
                  ),
                  title: const Text(
                    'Ambil dari Kamera',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text('Potret langsung gedung atau fasilitas'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: const BorderSide(color: AppTheme.dividerColor),
                  ),
                  onTap: () =>
                      Navigator.of(sheetContext).pop(ImageSource.camera),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selectedSource == null || !mounted) return;
    await _pickAndUpload(selectedSource);
  }

  Future<void> _pickAndUpload(ImageSource source) async {
    if (!_isOnlineInContext()) {
      await showOfflineWarning(
        context,
        actionName: 'Unggah Foto ke Cloudinary',
      );
      return;
    }

    final ImagePicker picker = widget.imagePicker ?? ImagePicker();
    XFile? pickedFile;
    try {
      pickedFile = await picker.pickImage(
        source: source,
        imageQuality: CloudinaryPhotoPickerWidget.defaultImageQuality,
        maxWidth: CloudinaryPhotoPickerWidget.defaultMaxWidth,
      );
    } on PlatformException catch (error) {
      if (!mounted) return;
      final String message = source == ImageSource.camera
          ? 'Gagal mengakses kamera. Pastikan izin kamera telah diaktifkan.'
          : 'Gagal mengakses galeri foto: ${error.message ?? error.code}';
      setState(() => _localError = message);
      _showSnackBar(message, isError: true);
      return;
    } catch (error) {
      if (!mounted) return;
      final String message = 'Gagal memilih foto dari perangkat: $error';
      setState(() => _localError = message);
      _showSnackBar(message, isError: true);
      return;
    }

    if (pickedFile == null || !mounted) return;

    if (!_isOnlineInContext()) {
      await showOfflineWarning(
        context,
        actionName: 'Unggah Foto ke Cloudinary',
      );
      return;
    }

    setState(() {
      _isUploading = true;
      _localError = null;
    });

    try {
      final CloudinaryService service = _resolveCloudinaryService();
      final String secureUrl = await service.uploadImage(
        pickedFile,
        folder: widget.folder,
        uploadPreset: CloudinaryConstants.uploadPreset,
      );

      if (!mounted) return;
      _manualUrlController.text = secureUrl;
      widget.onImageUrlChanged(secureUrl);
      _showSnackBar('Foto berhasil diunggah ke Cloudinary.');
    } on CloudinaryUploadException catch (error) {
      if (!mounted) return;
      setState(() => _localError = error.message);
      if (error.isOffline) {
        await showOfflineWarning(
          context,
          actionName: 'Unggah Foto ke Cloudinary',
          message: error.message,
        );
      } else {
        _showSnackBar(error.message, isError: true);
      }
    } catch (error) {
      if (!mounted) return;
      final String message = 'Gagal mengunggah foto ke Cloudinary: $error';
      setState(() => _localError = message);
      _showSnackBar(message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isUploading = false);
      }
    }
  }

  void _applyManualUrl() {
    final String candidate = _manualUrlController.text.trim();
    if (candidate.isEmpty) {
      setState(() => _localError = null);
      widget.onImageUrlChanged('');
      return;
    }
    if (!_isValidHttpUrl(candidate)) {
      setState(() {
        _localError =
            'URL foto tidak valid. Gunakan tautan diawali https:// atau http://.';
      });
      return;
    }
    setState(() {
      _localError = null;
      _showManualUrlEditor = false;
    });
    widget.onImageUrlChanged(candidate);
  }

  void _clearPhoto() {
    _manualUrlController.clear();
    setState(() => _localError = null);
    widget.onImageUrlChanged('');
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? AppTheme.statusBerisiko : AppTheme.statusAman,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String normalizedUrl = widget.imageUrl.trim();
    final bool hasPhoto = normalizedUrl.isNotEmpty;
    final bool isCloudinaryVerified =
        SchoolModel.isCloudinaryPhotoUrl(normalizedUrl);
    final String? effectiveError = _localError ?? widget.errorText;
    final bool hasError = effectiveError != null && effectiveError.isNotEmpty;

    final Color borderColor = hasError
        ? AppTheme.statusBerisiko
        : (isCloudinaryVerified
            ? AppTheme.statusAman.withValues(alpha: 0.55)
            : AppTheme.borderColor);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                  children: <InlineSpan>[
                    TextSpan(text: widget.label),
                    if (widget.isRequired)
                      const TextSpan(
                        text: ' *',
                        style: TextStyle(color: AppTheme.statusBerisiko),
                      ),
                  ],
                ),
              ),
            ),
            if (isCloudinaryVerified)
              Container(
                key: const Key('cloudinary_verified_badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.statusAmanBackground,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: AppTheme.statusAman.withValues(alpha: 0.4),
                  ),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.verified_rounded,
                      size: 13,
                      color: AppTheme.statusAman,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Terverifikasi Cloudinary',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.statusAman,
                      ),
                    ),
                  ],
                ),
              )
            else if (hasPhoto)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.statusInfoBackground,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.link_rounded,
                      size: 13,
                      color: AppTheme.statusInfo,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'URL Eksternal',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.statusInfo,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        if (widget.helperText != null &&
            widget.helperText!.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 3),
          Text(
            widget.helperText!,
            style: theme.textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 8),

        // Area pratinjau foto + overlay loading saat upload
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: borderColor,
              width: hasError ? 1.5 : 1.1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: widget.previewHeight,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                SchoolPhotoView(
                  imageUrl: normalizedUrl,
                  width: double.infinity,
                  height: widget.previewHeight,
                  fallbackLabel: widget.fallbackLabel,
                  fallbackIcon: hasPhoto
                      ? Icons.broken_image_outlined
                      : Icons.add_a_photo_outlined,
                ),
                if (hasPhoto && widget.enableClear && !_isUploading)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Material(
                      color: Colors.black.withValues(alpha: 0.62),
                      shape: const CircleBorder(),
                      child: InkWell(
                        key: const Key('cloudinary_clear_photo_button'),
                        customBorder: const CircleBorder(),
                        onTap: _clearPhoto,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (_isUploading)
                  Container(
                    key: const Key('cloudinary_uploading_overlay'),
                    color: Colors.black.withValues(alpha: 0.58),
                    alignment: Alignment.center,
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        CircularProgressIndicator(color: Colors.white),
                        SizedBox(height: 10),
                        Text(
                          'Mengunggah ke Cloudinary...',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Baris tombol aksi Unggah Foto & opsi URL Manual
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            FilledButton.icon(
              key: const Key('cloudinary_upload_button'),
              onPressed: _isUploading ? null : _openSourcePickerSheet,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, AppTheme.minTouchTargetSize),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
              icon: _isUploading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.cloud_upload_outlined, size: 18),
              label: Text(
                _isUploading ? 'Mengunggah...' : widget.uploadButtonLabel,
              ),
            ),
            if (widget.allowManualUrlInput)
              OutlinedButton.icon(
                key: const Key('cloudinary_toggle_manual_url_button'),
                onPressed: _isUploading
                    ? null
                    : () {
                        setState(() {
                          _showManualUrlEditor = !_showManualUrlEditor;
                        });
                      },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, AppTheme.minTouchTargetSize),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                icon: Icon(
                  _showManualUrlEditor
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.link_rounded,
                  size: 18,
                ),
                label: Text(
                  _showManualUrlEditor ? 'Tutup URL' : 'Input URL',
                ),
              ),
          ],
        ),

        // Input URL foto manual (opsional/fallback untuk pengujian)
        if (widget.allowManualUrlInput && _showManualUrlEditor) ...<Widget>[
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('cloudinary_manual_url_field'),
                  controller: _manualUrlController,
                  keyboardType: TextInputType.url,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _applyManualUrl(),
                  decoration: const InputDecoration(
                    labelText: 'URL Foto Langsung (Opsional)',
                    hintText: 'https://res.cloudinary.com/x4dvinpt/...',
                    isDense: true,
                    prefixIcon: Icon(Icons.link_rounded, size: 18),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: AppTheme.minTouchTargetSize,
                child: FilledButton(
                  key: const Key('cloudinary_apply_manual_url_button'),
                  onPressed: _applyManualUrl,
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  child: const Text('Pakai'),
                ),
              ),
            ],
          ),
        ],

        if (hasError) ...<Widget>[
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.error_outline_rounded,
                  size: 15,
                  color: AppTheme.statusBerisiko,
                ),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  effectiveError,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.statusBerisiko,
                  ),
                ),
              ),
            ],
          ),
        ] else ...<Widget>[
          const SizedBox(height: 4),
          const Text(
            'Cloud: ${CloudinaryConstants.cloudName} • Preset: ${CloudinaryConstants.uploadPreset}',
            style: TextStyle(
              fontSize: 11,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}
