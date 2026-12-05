/// Konstanta konfigurasi unggah media dokumentasi sekolah ke **Cloudinary**
/// menggunakan *unsigned upload preset*.
class CloudinaryConstants {
  CloudinaryConstants._();

  /// Nama cloud akun Cloudinary proyek Ayo Sekolah.
  static const String cloudName = 'x4dvinpt';

  /// Nama unsigned upload preset yang diizinkan untuk unggah dari aplikasi.
  static const String uploadPreset = 'ayo_sekolah_upload';

  /// Folder tujuan penyimpanan foto dokumentasi sekolah di Cloudinary.
  static const String folder = 'ayo_sekolah';

  /// Folder tujuan penyimpanan foto profil pengguna di Cloudinary.
  static const String avatarsFolder = '$folder/avatars';

  /// Endpoint REST API unggah gambar Cloudinary.
  static const String imageUploadUrl =
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload';

  /// URI terparsing untuk endpoint unggah gambar Cloudinary.
  static Uri get imageUploadUri => Uri.parse(imageUploadUrl);

  /// Batas maksimal ukuran gambar yang diunggah (10 MB).
  static const int maxImageSizeBytes = 10 * 1024 * 1024;
}
