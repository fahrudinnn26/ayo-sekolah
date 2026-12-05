import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/lampung_regions.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/haversine_calculator.dart';
import 'package:ayo_sekolah/data/models/registration_draft_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/services/external_launcher_service.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/photo_gallery_viewer.dart';
import 'package:ayo_sekolah/presentation/screens/tracking_sandbox_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:ayo_sekolah/presentation/widgets/zonasi_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Layar 2 — Detail Profil Sekolah.
///
/// Menampilkan profil lengkap sekolah (nama, jenjang, status, akreditasi,
/// jarak Haversine & `ZonasiBadge`, passing grade, alamat posko verifikasi),
/// rincian kuota per jalur PPDB, daftar fasilitas, serta tombol aksi utama
/// (Chat WA Panitia, Portal Resmi PPDB, dan Simulasi Daftar).
class SchoolDetailScreen extends StatefulWidget {
  const SchoolDetailScreen({
    super.key,
    required this.school,
    this.onStartSandboxSimulation,
    this.launcherService = const ExternalLauncherService(),
  });

  final SchoolModel school;

  /// Callback opsional untuk berpindah ke tab PPDB Sandbox setelah menutup
  /// halaman detail.
  final ValueChanged<SchoolModel>? onStartSandboxSimulation;

  final ExternalLauncherService launcherService;

  @override
  State<SchoolDetailScreen> createState() => _SchoolDetailScreenState();
}

class _SchoolDetailScreenState extends State<SchoolDetailScreen> {
  bool _isLaunchingWa = false;
  bool _isLaunchingPortal = false;

  Future<void> _handleOpenWhatsApp() async {
    if (_isLaunchingWa) return;

    final String templateMessage =
        widget.launcherService.buildSchoolCommitteeMessage(widget.school);
    final bool hasVerifiedWa =
        widget.launcherService.hasVerifiedWhatsAppNumber(widget.school);
    final bool hasOfficialLink =
        widget.school.websiteResmi.trim().isNotEmpty ||
            widget.school.urlPortalPpdb.trim().isNotEmpty;

    final String? action = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        final ThemeData theme = Theme.of(dialogContext);

        return AlertDialog(
          titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 0),
          title: Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppTheme.statusInfoBackground,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  size: 20,
                  color: AppTheme.statusInfo,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  hasVerifiedWa
                      ? 'Mode Pilot UTS'
                      : 'Konsultasi Panitia Sekolah',
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                tooltip: 'Tutup dialog',
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  hasVerifiedWa
                      ? 'Aplikasi menerapkan pengiriman aman tanpa nomor tujuan '
                          'otomatis selama tahap simulasi. WhatsApp akan dibuka '
                          'agar Anda dapat memilih kontak uji coba sendiri '
                          'dengan aman.'
                      : 'Nomor WhatsApp resmi panitia ${widget.school.namaSekolah} '
                          'belum terverifikasi oleh operator. Agar tidak salah '
                          'kirim ke orang lain, Anda dapat menyalin pesan, '
                          'membuka WhatsApp untuk memilih kontak sendiri, atau '
                          'membuka situs/portal resmi sekolah.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceBackground,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.dividerColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Template Pesan:',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: AppTheme.primaryDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        templateMessage,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: <Widget>[
            if (hasOfficialLink)
              TextButton.icon(
                key: const Key('wa_pilot_portal_button'),
                onPressed: () => Navigator.of(dialogContext).pop('open_portal'),
                icon: const Icon(Icons.public_rounded, size: 18),
                label: Text(
                  widget.school.websiteResmi.trim().isNotEmpty
                      ? 'Situs Resmi'
                      : 'Portal Resmi',
                ),
              ),
            OutlinedButton.icon(
              key: const Key('wa_pilot_copy_button'),
              onPressed: () => Navigator.of(dialogContext).pop('copy'),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Salin Pesan'),
            ),
            FilledButton.icon(
              key: const Key('wa_pilot_open_button'),
              onPressed: () => Navigator.of(dialogContext).pop('open_wa'),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.secondaryGreen,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.chat_rounded, size: 18),
              label: const Text('Buka WhatsApp'),
            ),
          ],
        );
      },
    );

    if (!mounted || action == null) return;

    if (action == 'copy') {
      await Clipboard.setData(ClipboardData(text: templateMessage));
      if (!mounted) return;
      _showSnackBar('Template pesan WhatsApp berhasil disalin ke clipboard.');
      return;
    }

    if (action == 'open_portal') {
      final ExternalLaunchResult result = await widget.launcherService
          .openSchoolWebsiteOrPortal(widget.school);
      if (!mounted) return;
      if (!result.success) {
        _showSnackBar(result.message, isError: true);
      }
      return;
    }

    if (action == 'open_wa') {
      setState(() => _isLaunchingWa = true);

      final ExternalLaunchResult result = await widget.launcherService
          .openSchoolCommitteePilotWhatsApp(
        widget.school,
        customMessage: templateMessage,
      );

      if (!mounted) return;
      setState(() => _isLaunchingWa = false);

      if (!result.success) {
        _showSnackBar(result.message, isError: true);
      }
    }
  }

  Future<void> _handleOpenPortal() async {
    if (_isLaunchingPortal) return;
    setState(() => _isLaunchingPortal = true);

    final ExternalLaunchResult result =
        await widget.launcherService.openSchoolPortal(widget.school);

    if (!mounted) return;
    setState(() => _isLaunchingPortal = false);

    if (!result.success) {
      _showSnackBar(result.message, isError: true);
    }
  }

  Future<void> _handleStartSandboxSimulation() async {
    if (widget.onStartSandboxSimulation != null) {
      Navigator.of(context).pop();
      widget.onStartSandboxSimulation!(widget.school);
      return;
    }

    final RegistrationDraftModel? savedDraft = await showSandboxDraftFormSheet(
      context,
      preselectedSchool: widget.school,
    );
    if (!mounted || savedDraft == null) return;

    _showSnackBar(
      'Draf simulasi untuk ${savedDraft.namaSekolah} berhasil disimpan di PPDB Sandbox.',
    );
  }

  void _handleToggleCompare(SchoolProvider provider) {
    final bool wasCompared = provider.isSchoolCompared(widget.school.idSchool);
    final bool changed = provider.toggleCompareSchool(widget.school);

    if (!changed) {
      _showSnackBar(
        'Maksimal 2 sekolah dapat dibandingkan sekaligus. '
        'Hapus salah satu pilihan terlebih dahulu.',
        isError: true,
      );
      return;
    }

    _showSnackBar(
      wasCompared
          ? '${widget.school.namaSekolah} dihapus dari daftar komparasi.'
          : '${widget.school.namaSekolah} ditambahkan ke daftar komparasi '
              '(${provider.comparedCount}/${SchoolProvider.maxCompareSchools}).',
    );
  }

  void _openGalleryViewer(
    List<FacilityDocModel> photos, {
    int initialIndex = 0,
  }) {
    if (photos.isEmpty) return;
    final bool isVerified = widget.school.isPhotoVerified ||
        SchoolModel.isCloudinaryPhotoUrl(widget.school.fotoUtama);

    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => PhotoGalleryViewer(
          photos: photos,
          initialIndex: initialIndex,
          schoolName: widget.school.namaSekolah,
          isSchoolPhotoVerified: isVerified,
        ),
      ),
    );
  }

  void _showSnackBar(String message, {bool isError = false}) {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.statusBerisiko : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final SchoolProvider schoolProvider = context.watch<SchoolProvider>();
    final SchoolModel school = widget.school;
    final double distanceMeters = schoolProvider.getDistanceMeters(school);
    final String formattedDistance =
        HaversineCalculator.formatJarak(distanceMeters);
    final bool isCompared = schoolProvider.isSchoolCompared(school.idSchool);
    final bool isBookmarked = watchIsSchoolBookmarked(context, school.idSchool);
    final bool isPhotoVerified = school.isPhotoVerified ||
        SchoolModel.isCloudinaryPhotoUrl(school.fotoUtama);
    final List<FacilityDocModel> galleryPhotos =
        PhotoGalleryViewer.buildSchoolGallery(school);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Profil Sekolah'),
        actions: <Widget>[
          IconButton(
            key: const Key('school_detail_bookmark_button'),
            onPressed: () => handleToggleSchoolBookmark(context, school),
            tooltip: isBookmarked
                ? 'Hapus dari bookmark'
                : 'Simpan ke Sekolah Impian',
            icon: Icon(
              isBookmarked
                  ? Icons.bookmark_rounded
                  : Icons.bookmark_border_rounded,
            ),
          ),
          IconButton(
            onPressed: () => _handleToggleCompare(schoolProvider),
            tooltip: isCompared
                ? 'Hapus dari daftar komparasi'
                : 'Tambahkan ke komparasi',
            icon: Icon(
              isCompared
                  ? Icons.compare_arrows_rounded
                  : Icons.add_chart_rounded,
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // 0. Hero Image Foto Utama Sekolah (ketuk untuk full-screen gallery)
            _SchoolHeroPhotoBanner(
              school: school,
              isPhotoVerified: isPhotoVerified,
              photoCount: galleryPhotos.length,
              onTap: galleryPhotos.isNotEmpty
                  ? () => _openGalleryViewer(galleryPhotos, initialIndex: 0)
                  : null,
            ),
            const SizedBox(height: 12),

            // 1. Kartu Header Profil Utama
            _ProfileHeaderCard(
              school: school,
              distanceMeters: distanceMeters,
              formattedDistance: formattedDistance,
              locationLabel: schoolProvider.locationLabel,
            ),
            const SizedBox(height: 12),

            // 2. Ringkasan Passing Grade & Total Kuota
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Expanded(
                    child: _HighlightMetricCard(
                      icon: Icons.school_outlined,
                      iconColor: AppTheme.tertiaryAccent,
                      iconBackground: const Color(0xFFDBEAFE),
                      label: 'Passing Grade',
                      value: school.passingGrade > 0
                          ? school.passingGrade.toStringAsFixed(1)
                          : 'Tidak Berlaku',
                      caption: school.passingGrade > 0
                          ? 'Acuan rata-rata nilai rapor'
                          : 'Jenjang ${school.jenjang} tanpa passing grade',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _HighlightMetricCard(
                      icon: Icons.groups_2_outlined,
                      iconColor: AppTheme.primaryBlue,
                      iconBackground: AppTheme.primaryContainer,
                      label: 'Total Daya Tampung',
                      value: '${school.totalKuota} Kursi',
                      caption: 'Akumulasi seluruh jalur PPDB',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 3. Alamat Posko Verifikasi
            _SectionTitle(
              title: 'Alamat Posko Verifikasi',
              subtitle: 'Lokasi pelayanan verifikasi berkas PPDB resmi sekolah',
              theme: theme,
            ),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.location_on_rounded,
                        color: AppTheme.primaryBlue,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            school.alamatPosko,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Koordinat: ${school.latitude.toStringAsFixed(4)}, '
                            '${school.longitude.toStringAsFixed(4)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // 4. Rincian Alokasi Kuota per Jalur (Grid 2x2 responsif)
            _SectionTitle(
              title: 'Alokasi Kuota per Jalur',
              subtitle:
                  'Distribusi kursi penerimaan untuk jalur Zonasi, Prestasi, Afirmasi, & Mutasi',
              theme: theme,
            ),
            const SizedBox(height: 8),
            _QuotaAllocationGrid(school: school),
            const SizedBox(height: 20),

            // 5. Galeri Dokumentasi Foto & Fasilitas Sekolah (horizontal carousel)
            _SectionTitle(
              title: 'Dokumentasi Foto & Fasilitas Sekolah',
              subtitle:
                  'Ketuk foto untuk membuka tampilan layar penuh & perbesar',
              theme: theme,
            ),
            const SizedBox(height: 8),
            _FacilityGalleryCarousel(
              key: const Key('school_detail_gallery_section'),
              facilities: school.galeriFasilitas,
              onTapFacility: (FacilityDocModel doc) {
                final int index = PhotoGalleryViewer.resolveInitialIndex(
                  galleryPhotos,
                  doc,
                );
                _openGalleryViewer(galleryPhotos, initialIndex: index);
              },
            ),
            const SizedBox(height: 20),

            // 6. Daftar Fasilitas Sekolah (Wrap / Chip — kompatibel matriks komparasi)
            _SectionTitle(
              title: 'Fasilitas Sekolah',
              subtitle: 'Sarana penunjang kegiatan belajar dan ekstrakurikuler',
              theme: theme,
            ),
            const SizedBox(height: 8),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: school.fasilitas.isEmpty
                    ? Text(
                        'Informasi fasilitas sekolah belum tersedia.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppTheme.textSecondary,
                        ),
                      )
                    : Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: school.fasilitas.map((String facility) {
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceBackground,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppTheme.dividerColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.check_circle_outline_rounded,
                                  size: 16,
                                  color: AppTheme.secondaryGreen,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    facility,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppTheme.textPrimary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
              ),
            ),
            const SizedBox(height: 24),

            // 6. Tombol Aksi Utama (tinggi minimal >= 48dp)
            _SectionTitle(
              title: 'Layanan & Aksi Cepat',
              subtitle:
                  'Hubungi panitia, kunjungi portal resmi, atau mulai simulasi pendaftaran',
              theme: theme,
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _handleStartSandboxSimulation,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
              ),
              icon: const Icon(Icons.assignment_turned_in_rounded),
              label: const Text('Simulasi Daftar di Sekolah Ini'),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _isLaunchingWa ? null : _handleOpenWhatsApp,
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.secondaryGreen,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(52),
              ),
              icon: _isLaunchingWa
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.chat_rounded),
              label: const Text('Chat WA Panitia'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _isLaunchingPortal ? null : _handleOpenPortal,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primaryBlue,
                minimumSize: const Size.fromHeight(52),
              ),
              icon: _isLaunchingPortal
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppTheme.primaryBlue,
                      ),
                    )
                  : const Icon(Icons.open_in_new_rounded),
              label: const Text('Buka Portal Resmi PPDB'),
            ),
            const SizedBox(height: 16),
            const Row(
              key: Key('detail_pilot_data_caption'),
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: AppTheme.textSecondary,
                ),
                SizedBox(width: 6),
                Flexible(
                  child: Text(
                    'Cakupan 15 Kab/Kota Provinsi Lampung • '
                    'Data dapat diperbarui real-time oleh Operator Sekolah',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppTheme.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  const _ProfileHeaderCard({
    required this.school,
    required this.distanceMeters,
    required this.formattedDistance,
    required this.locationLabel,
  });

  final SchoolModel school;
  final double distanceMeters;
  final String formattedDistance;
  final String locationLabel;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                _InfoTag(
                  label: school.jenjang,
                  backgroundColor: AppTheme.primaryContainer,
                  foregroundColor: AppTheme.primaryDark,
                  fontWeight: FontWeight.w700,
                ),
                _InfoTag(
                  label: school.status,
                  backgroundColor: AppTheme.secondaryContainer,
                  foregroundColor: AppTheme.secondaryDark,
                ),
                _InfoTag(
                  label: 'Akreditasi ${school.akreditasi}',
                  icon: Icons.verified_rounded,
                  backgroundColor: AppTheme.statusInfoBackground,
                  foregroundColor: AppTheme.statusInfo,
                ),
                _InfoTag(
                  label: LampungRegions.shortLabel(school.kabupaten),
                  icon: Icons.location_city_rounded,
                  backgroundColor: AppTheme.surfaceBackground,
                  foregroundColor: AppTheme.textSecondary,
                ),
                if (school.npsn.trim().isNotEmpty)
                  _InfoTag(
                    label: 'NPSN ${school.npsn}',
                    backgroundColor: AppTheme.surfaceBackground,
                    foregroundColor: AppTheme.textSecondary,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              school.namaSekolah,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            ZonasiBadge(jarakMeter: distanceMeters),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.surfaceBackground,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.dividerColor),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.straighten_rounded,
                    size: 18,
                    color: AppTheme.primaryBlue,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Jarak Garis Lurus (Haversine): $formattedDistance '
                          '(${distanceMeters.round()} meter)',
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Titik acuan aktif: $locationLabel',
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoTag extends StatelessWidget {
  const _InfoTag({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
    this.fontWeight = FontWeight.w600,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 14, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: fontWeight,
              color: foregroundColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _HighlightMetricCard extends StatelessWidget {
  const _HighlightMetricCard({
    required this.icon,
    required this.iconColor,
    required this.iconBackground,
    required this.label,
    required this.value,
    required this.caption,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBackground;
  final String label;
  final String value;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconBackground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(height: 10),
            Text(label, style: theme.textTheme.bodySmall),
            const SizedBox(height: 4),
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              caption,
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _QuotaAllocationGrid extends StatelessWidget {
  const _QuotaAllocationGrid({required this.school});

  final SchoolModel school;

  @override
  Widget build(BuildContext context) {
    const List<String> jalurList = PpdbConstants.daftarJalurPpdb;
    final int totalKuota = school.totalKuota;

    return Column(
      children: <Widget>[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _QuotaJalurCard(
                  jalur: jalurList[0],
                  kuota: school.kuota[jalurList[0]] ?? 0,
                  totalKuota: totalKuota,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuotaJalurCard(
                  jalur: jalurList[1],
                  kuota: school.kuota[jalurList[1]] ?? 0,
                  totalKuota: totalKuota,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _QuotaJalurCard(
                  jalur: jalurList[2],
                  kuota: school.kuota[jalurList[2]] ?? 0,
                  totalKuota: totalKuota,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _QuotaJalurCard(
                  jalur: jalurList[3],
                  kuota: school.kuota[jalurList[3]] ?? 0,
                  totalKuota: totalKuota,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _QuotaJalurCard extends StatelessWidget {
  const _QuotaJalurCard({
    required this.jalur,
    required this.kuota,
    required this.totalKuota,
  });

  final String jalur;
  final int kuota;
  final int totalKuota;

  IconData _iconForJalur(String namaJalur) {
    switch (namaJalur) {
      case PpdbConstants.jalurZonasi:
        return Icons.radar_rounded;
      case PpdbConstants.jalurPrestasi:
        return Icons.emoji_events_outlined;
      case PpdbConstants.jalurAfirmasi:
        return Icons.volunteer_activism_outlined;
      case PpdbConstants.jalurMutasi:
        return Icons.swap_horiz_rounded;
      default:
        return Icons.confirmation_number_outlined;
    }
  }

  Color _accentForJalur(String namaJalur) {
    switch (namaJalur) {
      case PpdbConstants.jalurZonasi:
        return AppTheme.primaryBlue;
      case PpdbConstants.jalurPrestasi:
        return AppTheme.tertiaryAccent;
      case PpdbConstants.jalurAfirmasi:
        return AppTheme.secondaryGreen;
      case PpdbConstants.jalurMutasi:
        return AppTheme.statusWaspada;
      default:
        return AppTheme.primaryBlue;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color accent = _accentForJalur(jalur);
    final double ratio =
        totalKuota > 0 ? (kuota / totalKuota).clamp(0.0, 1.0) : 0.0;
    final int percentage = (ratio * 100).round();
    final bool isAvailable = kuota > 0;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    _iconForJalur(jalur),
                    size: 18,
                    color: accent,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    jalur,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              isAvailable ? '$kuota kursi' : 'Tidak dibuka',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: isAvailable
                    ? AppTheme.textPrimary
                    : AppTheme.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              isAvailable ? '$percentage% dari total kuota' : '0% kuota',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                backgroundColor: AppTheme.dividerColor,
                valueColor: AlwaysStoppedAnimation<Color>(accent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SchoolHeroPhotoBanner extends StatelessWidget {
  const _SchoolHeroPhotoBanner({
    required this.school,
    required this.isPhotoVerified,
    required this.photoCount,
    this.onTap,
  });

  final SchoolModel school;
  final bool isPhotoVerified;
  final int photoCount;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('school_detail_hero_photo'),
        onTap: onTap,
        child: SizedBox(
          height: 204,
          width: double.infinity,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              SchoolPhotoView(
                imageUrl: school.fotoUtama,
                width: double.infinity,
                height: 204,
                fit: BoxFit.cover,
                fallbackLabel: school.namaSekolah,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      Colors.black.withValues(alpha: 0.12),
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.62),
                    ],
                    stops: const <double>[0.0, 0.45, 1.0],
                  ),
                ),
              ),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Row(
                  children: <Widget>[
                    Flexible(
                      child: Container(
                        key: const Key('school_detail_photo_status_badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isPhotoVerified
                              ? AppTheme.statusAman.withValues(alpha: 0.92)
                              : const Color(0xFF0F172A).withValues(alpha: 0.78),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              isPhotoVerified
                                  ? Icons.verified_rounded
                                  : Icons.photo_library_outlined,
                              size: 13,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                isPhotoVerified
                                    ? 'Foto Cloudinary Terverifikasi'
                                    : 'Dokumentasi Visual Awal',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (photoCount > 0) ...<Widget>[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.fullscreen_rounded,
                              size: 14,
                              color: AppTheme.primaryDark,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '$photoCount foto',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primaryDark,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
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

class _FacilityGalleryCarousel extends StatelessWidget {
  const _FacilityGalleryCarousel({
    super.key,
    required this.facilities,
    required this.onTapFacility,
  });

  final List<FacilityDocModel> facilities;
  final ValueChanged<FacilityDocModel> onTapFacility;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    if (facilities.isEmpty) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: <Widget>[
              const Icon(
                Icons.photo_library_outlined,
                color: AppTheme.textSecondary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Belum ada galeri foto fasilitas untuk sekolah ini.',
                  style: theme.textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return SizedBox(
      height: 198,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: facilities.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: 12),
        itemBuilder: (BuildContext context, int index) {
          final FacilityDocModel doc = facilities[index];
          return SizedBox(
            width: 224,
            child: Card(
              key: Key('school_detail_gallery_item_$index'),
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onTapFacility(doc),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Stack(
                      children: <Widget>[
                        SchoolPhotoView(
                          imageUrl: doc.fotoUrl,
                          width: 224,
                          height: 118,
                          fit: BoxFit.cover,
                          showFallbackLabel: false,
                        ),
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.52),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.zoom_out_map_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              doc.nama,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              doc.keterangan.isNotEmpty
                                  ? doc.keterangan
                                  : 'Ketuk untuk melihat foto layar penuh',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.subtitle,
    required this.theme,
  });

  final String title;
  final String subtitle;
  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(subtitle, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
