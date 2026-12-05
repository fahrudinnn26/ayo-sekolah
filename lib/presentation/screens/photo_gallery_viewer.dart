import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/presentation/widgets/school_photo_view.dart';
import 'package:material_ui/material_ui.dart';

/// Layar galeri dokumentasi foto sekolah & fasilitas mode layar penuh
/// (*full-screen*) dengan latar gelap elegan, [PageView] geser kanan/kiri,
/// [InteractiveViewer] (*pinch-to-zoom*), indikator halaman (`1 / 4`), serta
/// judul dan keterangan fasilitas di bagian bawah.
class PhotoGalleryViewer extends StatefulWidget {
  const PhotoGalleryViewer({
    super.key,
    required this.photos,
    this.initialIndex = 0,
    this.schoolName,
    this.isSchoolPhotoVerified = false,
  });

  final List<FacilityDocModel> photos;
  final int initialIndex;
  final String? schoolName;
  final bool isSchoolPhotoVerified;

  /// Menyusun daftar gabungan foto dokumentasi dari `fotoUtama` dan
  /// `galeriFasilitas` milik [school] tanpa menduplikasi URL yang sama persis.
  static List<FacilityDocModel> buildSchoolGallery(SchoolModel school) {
    final List<FacilityDocModel> result = <FacilityDocModel>[];
    final Set<String> seenUrls = <String>{};

    final String mainPhoto = school.fotoUtama.trim();
    if (mainPhoto.isNotEmpty) {
      FacilityDocModel? matchingFacility;
      for (final FacilityDocModel doc in school.galeriFasilitas) {
        if (doc.fotoUrl.trim() == mainPhoto) {
          matchingFacility = doc;
          break;
        }
      }
      result.add(
        matchingFacility ??
            FacilityDocModel(
              nama: 'Gedung Utama ${school.namaSekolah}',
              fotoUrl: mainPhoto,
              keterangan: school.alamatPosko,
            ),
      );
      seenUrls.add(mainPhoto);
    }

    for (final FacilityDocModel doc in school.galeriFasilitas) {
      final String url = doc.fotoUrl.trim();
      if (url.isNotEmpty && seenUrls.contains(url)) continue;
      if (url.isNotEmpty) {
        seenUrls.add(url);
      }
      result.add(doc);
    }

    return result;
  }

  /// Mencari indeks [facility] pada [gallery] agar ketukan kartu galeri
  /// membuka foto yang tepat meskipun `fotoUtama` telah dideduplikasi.
  static int resolveInitialIndex(
    List<FacilityDocModel> gallery,
    FacilityDocModel facility,
  ) {
    final String targetUrl = facility.fotoUrl.trim();
    for (int i = 0; i < gallery.length; i++) {
      if (gallery[i].nama == facility.nama &&
          gallery[i].fotoUrl.trim() == targetUrl) {
        return i;
      }
    }
    if (targetUrl.isNotEmpty) {
      for (int i = 0; i < gallery.length; i++) {
        if (gallery[i].fotoUrl.trim() == targetUrl) {
          return i;
        }
      }
    }
    return 0;
  }

  @override
  State<PhotoGalleryViewer> createState() => _PhotoGalleryViewerState();
}

class _PhotoGalleryViewerState extends State<PhotoGalleryViewer> {
  static const Color _backgroundColor = Color(0xFF090E1A);

  late final List<FacilityDocModel> _items;
  late final PageController _pageController;
  late int _currentIndex;
  bool _isCurrentSlideZoomed = false;

  @override
  void initState() {
    super.initState();
    _items = widget.photos.isNotEmpty
        ? widget.photos
        : const <FacilityDocModel>[
            FacilityDocModel(
              nama: 'Dokumentasi Foto',
              fotoUrl: '',
              keterangan: 'Belum ada foto dokumentasi sekolah yang tersedia.',
            ),
          ];
    _currentIndex = widget.initialIndex.clamp(0, _items.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final FacilityDocModel currentPhoto = _items[_currentIndex];
    final bool isVerified = currentPhoto.isCloudinaryVerified ||
        (_currentIndex == 0 && widget.isSchoolPhotoVerified);

    return Scaffold(
      key: const Key('photo_gallery_viewer'),
      backgroundColor: _backgroundColor,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black.withValues(alpha: 0.48),
        foregroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              widget.schoolName?.trim().isNotEmpty == true
                  ? widget.schoolName!
                  : 'Galeri Dokumentasi',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            const Text(
              'Dokumentasi Foto Sekolah',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w400,
                color: Colors.white70,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          Center(
            child: Container(
              key: const Key('gallery_page_indicator'),
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.24),
                ),
              ),
              child: Text(
                '${_currentIndex + 1} / ${_items.length}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: <Widget>[
          PageView.builder(
            key: const Key('gallery_page_view'),
            controller: _pageController,
            physics: _isCurrentSlideZoomed
                ? const NeverScrollableScrollPhysics()
                : const PageScrollPhysics(),
            itemCount: _items.length,
            onPageChanged: (int index) {
              setState(() {
                _currentIndex = index;
                _isCurrentSlideZoomed = false;
              });
            },
            itemBuilder: (BuildContext context, int index) {
              final FacilityDocModel doc = _items[index];
              return _ZoomableGallerySlide(
                doc: doc,
                onZoomChanged: (bool zoomed) {
                  if (index == _currentIndex &&
                      _isCurrentSlideZoomed != zoomed) {
                    setState(() => _isCurrentSlideZoomed = zoomed);
                  }
                },
              );
            },
          ),

          // Overlay informasi judul, keterangan, dan indikator titik di bawah
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: <Color>[
                    Colors.black.withValues(alpha: 0.92),
                    Colors.black.withValues(alpha: 0.68),
                    Colors.transparent,
                  ],
                ),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                36,
                20,
                20 + MediaQuery.paddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isVerified
                          ? AppTheme.secondaryGreen.withValues(alpha: 0.25)
                          : Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: isVerified
                            ? AppTheme.secondaryGreen.withValues(alpha: 0.7)
                            : Colors.white24,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          isVerified
                              ? Icons.verified_rounded
                              : Icons.photo_library_outlined,
                          size: 13,
                          color: isVerified
                              ? const Color(0xFF5EEAD4)
                              : Colors.white70,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isVerified
                              ? 'Foto Cloudinary Terverifikasi'
                              : 'Dokumentasi Visual Awal',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: isVerified
                                ? const Color(0xFF5EEAD4)
                                : Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    currentPhoto.nama.isNotEmpty
                        ? currentPhoto.nama
                        : 'Dokumentasi Sekolah',
                    key: const Key('gallery_photo_title'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      height: 1.3,
                    ),
                  ),
                  if (currentPhoto.keterangan.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(
                      currentPhoto.keterangan,
                      key: const Key('gallery_photo_caption'),
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.white70,
                        height: 1.45,
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      if (_items.length > 1)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: List<Widget>.generate(
                            _items.length,
                            (int i) {
                              final bool active = i == _currentIndex;
                              return AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                margin: const EdgeInsets.only(right: 6),
                                width: active ? 20 : 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: active
                                      ? AppTheme.secondaryGreen
                                      : Colors.white30,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              );
                            },
                          ),
                        ),
                      const Spacer(),
                      Text(
                        _items.length > 1
                            ? 'Geser • Cubit untuk zoom'
                            : 'Cubit untuk zoom',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomableGallerySlide extends StatefulWidget {
  const _ZoomableGallerySlide({
    required this.doc,
    required this.onZoomChanged,
  });

  final FacilityDocModel doc;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomableGallerySlide> createState() => _ZoomableGallerySlideState();
}

class _ZoomableGallerySlideState extends State<_ZoomableGallerySlide> {
  final TransformationController _transformationController =
      TransformationController();
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _transformationController.addListener(_handleTransformChanged);
  }

  @override
  void dispose() {
    _transformationController.removeListener(_handleTransformChanged);
    _transformationController.dispose();
    super.dispose();
  }

  void _handleTransformChanged() {
    final bool zoomed =
        _transformationController.value.getMaxScaleOnAxis() > 1.01;
    if (zoomed != _isZoomed) {
      setState(() => _isZoomed = zoomed);
      widget.onZoomChanged(zoomed);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onDoubleTap: () {
        if (_isZoomed) {
          _transformationController.value = Matrix4.identity();
        } else {
          _transformationController.value = Matrix4.diagonal3Values(2.2, 2.2, 1.0);
        }
      },
      child: InteractiveViewer(
        transformationController: _transformationController,
        minScale: 1.0,
        maxScale: 4.0,
        panEnabled: _isZoomed,
        scaleEnabled: true,
        child: Center(
          child: SizedBox.expand(
            child: SchoolPhotoView(
              imageUrl: widget.doc.fotoUrl,
              fit: BoxFit.contain,
              darkSurface: true,
              fallbackLabel: widget.doc.nama.isNotEmpty
                  ? widget.doc.nama
                  : 'Foto belum termuat',
            ),
          ),
        ),
      ),
    );
  }
}
