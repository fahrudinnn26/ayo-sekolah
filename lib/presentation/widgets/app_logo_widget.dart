import 'package:material_ui/material_ui.dart';

/// Path aset logo resmi **Ayo Sekolah**.
const String kAppLogoAssetPath = 'assets/images/app_icon.png';

/// Widget reusable logo resmi Ayo Sekolah dengan sudut membulat elegan,
/// bayangan lembut, serta fallback ikon bila aset gagal dimuat.
class AppLogoWidget extends StatelessWidget {
  const AppLogoWidget({
    super.key,
    this.size = 68,
    this.borderRadiusFactor = 0.28,
    this.showShadow = true,
    this.assetPath = kAppLogoAssetPath,
  });

  /// Ukuran sisi logo (persegi) dalam dp.
  final double size;

  /// Rasio radius sudut terhadap [size].
  final double borderRadiusFactor;

  /// Menampilkan bayangan lembut di bawah logo.
  final bool showShadow;

  /// Path aset gambar (bisa diganti untuk pengujian fallback).
  final String assetPath;

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(size * borderRadiusFactor);

    return Semantics(
      label: 'Logo Ayo Sekolah',
      image: true,
      child: Container(
        key: const Key('app_logo_widget'),
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: showShadow
              ? const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x33065F46),
                    blurRadius: 18,
                    offset: Offset(0, 8),
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Image.asset(
            assetPath,
            width: size,
            height: size,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.high,
            errorBuilder: (
              BuildContext context,
              Object error,
              StackTrace? stackTrace,
            ) {
              return _LogoFallback(size: size);
            },
          ),
        ),
      ),
    );
  }
}

class _LogoFallback extends StatelessWidget {
  const _LogoFallback({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('app_logo_fallback'),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF065F46), Color(0xFF047857)],
        ),
      ),
      child: Icon(
        Icons.school_rounded,
        size: size * 0.52,
        color: Colors.white,
      ),
    );
  }
}
