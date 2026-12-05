import 'package:ayo_sekolah/core/constants/cloudinary_constants.dart';

/// Model dokumentasi foto fasilitas sekolah untuk galeri profil dan
/// verifikasi visual pada direktori Ayo Sekolah.
class FacilityDocModel {
  const FacilityDocModel({
    required this.nama,
    required this.fotoUrl,
    this.keterangan = '',
  });

  /// Nama fasilitas atau area sekolah (mis. `Gedung Utama`, `Lab Komputer`).
  final String nama;

  /// URL foto dokumentasi fasilitas (Cloudinary atau dokumentasi visual awal).
  final String fotoUrl;

  /// Keterangan singkat mengenai kondisi atau fungsi fasilitas.
  final String keterangan;

  /// Bernilai `true` jika [fotoUrl] merupakan foto yang diunggah ke akun
  /// Cloudinary resmi proyek (`res.cloudinary.com/x4dvinpt`).
  bool get isCloudinaryVerified =>
      fotoUrl.trim().toLowerCase().contains(
            'res.cloudinary.com/${CloudinaryConstants.cloudName.toLowerCase()}',
          );

  /// Membuat [FacilityDocModel] dari [Map] key-value Firestore secara aman.
  factory FacilityDocModel.fromMap(Map<String, dynamic> map) {
    return FacilityDocModel(
      nama: _parseString(map['nama']),
      fotoUrl: _parseString(map['fotoUrl']),
      keterangan: _parseString(map['keterangan']),
    );
  }

  /// Mengonversi [FacilityDocModel] ke [Map] untuk disimpan ke Cloud Firestore.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'nama': nama,
      'fotoUrl': fotoUrl,
      'keterangan': keterangan,
    };
  }

  /// Membuat salinan [FacilityDocModel] dengan properti yang diperbarui.
  FacilityDocModel copyWith({
    String? nama,
    String? fotoUrl,
    String? keterangan,
  }) {
    return FacilityDocModel(
      nama: nama ?? this.nama,
      fotoUrl: fotoUrl ?? this.fotoUrl,
      keterangan: keterangan ?? this.keterangan,
    );
  }

  static String _parseString(Object? value) {
    if (value == null) return '';
    return value.toString().trim();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is FacilityDocModel &&
        other.nama == nama &&
        other.fotoUrl == fotoUrl &&
        other.keterangan == keterangan;
  }

  @override
  int get hashCode => Object.hash(nama, fotoUrl, keterangan);

  @override
  String toString() {
    return 'FacilityDocModel(nama: $nama, fotoUrl: $fotoUrl, '
        'keterangan: $keterangan)';
  }
}
