import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';

/// Dataset resmi **24 sekolah negeri representatif se-Provinsi Lampung**
/// yang mencakup seluruh **15 Kabupaten/Kota** serta variasi jenjang
/// `SD`, `SMP`, `SMA`, dan `SMK`.
///
/// - Mempertahankan 10 `idSchool` Kota Bandar Lampung dari versi pilot UTS
///   agar proses `merge` Firestore (`syncLampungSchoolsV2`) berjalan mulus.
/// - Mengosongkan `kontakWa` (`''`) untuk sekolah yang belum memiliki nomor WA
///   resmi terverifikasi demi mencegah salah kirim ke nomor acak.
/// - Menggunakan foto dokumentasi visual awal Unsplash yang stabil dan dapat
///   diganti langsung oleh Admin/Operator via Cloudinary pada Sprint Minggu 6.
class LampungSchoolsData {
  LampungSchoolsData._();

  /// URL portal resmi PPDB jenjang SMA/SMK Provinsi Lampung.
  static const String portalPpdbLampungSmaSmk =
      'https://lampung.siap-ppdb.com';

  /// URL portal resmi PPDB jenjang SD/SMP Kota Bandar Lampung.
  static const String portalPpdbBandarLampungSdSmp =
      'https://bandarlampung.siap-ppdb.com';

  // URL foto edukasi & arsitektur sekolah Unsplash yang stabil (seed awal).
  static const String _imgCampusModern =
      'https://images.unsplash.com/photo-1562774053-701939374585?auto=format&fit=crop&w=900&q=80';
  static const String _imgCampusClassic =
      'https://images.unsplash.com/photo-1523050854058-8df90110c9f1?auto=format&fit=crop&w=900&q=80';
  static const String _imgCampusHall =
      'https://images.unsplash.com/photo-1541339907198-e08756dedf3f?auto=format&fit=crop&w=900&q=80';
  static const String _imgClassroom =
      'https://images.unsplash.com/photo-1580582932707-520aed937b7b?auto=format&fit=crop&w=900&q=80';
  static const String _imgLearningRoom =
      'https://images.unsplash.com/photo-1509062522246-3755977927d7?auto=format&fit=crop&w=900&q=80';
  static const String _imgLibraryGrand =
      'https://images.unsplash.com/photo-1521587760476-6c12a4b040da?auto=format&fit=crop&w=900&q=80';
  static const String _imgLibraryBooks =
      'https://images.unsplash.com/photo-1497633762265-9d179a990aa6?auto=format&fit=crop&w=900&q=80';
  static const String _imgScienceLab =
      'https://images.unsplash.com/photo-1532094349884-543bc11b234d?auto=format&fit=crop&w=900&q=80';
  static const String _imgComputerLab =
      'https://images.unsplash.com/photo-1517694712202-14dd9538aa97?auto=format&fit=crop&w=900&q=80';
  static const String _imgSportsCourt =
      'https://images.unsplash.com/photo-1546519638-68e109498ffc?auto=format&fit=crop&w=900&q=80';
  static const String _imgStudyCollab =
      'https://images.unsplash.com/photo-1571260899304-425eee4c7efc?auto=format&fit=crop&w=900&q=80';

  /// Daftar lengkap 24 sekolah negeri se-Provinsi Lampung (15 Kabupaten/Kota).
  static const List<SchoolModel> schools = <SchoolModel>[
    // =========================================================================
    // 1. KOTA BANDAR LAMPUNG (10 Sekolah — mempertahankan idSchool pilot UTS)
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman2_bdl',
      namaSekolah: 'SMAN 2 Bandar Lampung',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Bandar Lampung',
      kecamatan: 'Tanjung Karang Pusat',
      npsn: '10807063',
      latitude: -5.426328,
      longitude: 105.255115,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 162,
        PpdbConstants.jalurPrestasi: 97,
        PpdbConstants.jalurAfirmasi: 49,
        PpdbConstants.jalurMutasi: 16,
      },
      passingGrade: 89.5,
      fasilitas: <String>[
        'Laboratorium IPA Terpadu',
        'Laboratorium Komputer & CBT',
        'Perpustakaan Digital',
        'Lapangan Basket & Futsal',
        'Masjid Sekolah',
        'Ruang UKS & Konseling',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://smandabdl.sch.id',
      alamatPosko:
          'Ruang Posko PPDB SMAN 2, Jl. Amir Hamzah No. 01, Gotong Royong, Kec. Tanjung Karang Pusat, Kota Bandar Lampung',
      fotoUtama: _imgCampusModern,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama Sekolah',
          fotoUrl: _imgCampusModern,
          keterangan: 'Area gedung utama SMAN 2 Bandar Lampung dan posko verifikasi PPDB.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer & CBT',
          fotoUrl: _imgComputerLab,
          keterangan: 'Sarana praktik TIK dan ujian berbasis komputer berjaringan.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Digital',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Koleksi buku pelajaran, referensi olimpiade, dan ruang baca tenang.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Basket & Futsal',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Fasilitas olahraga luar ruang untuk pembelajaran PJOK dan ekstrakurikuler.',
        ),
      ],
    ),
    SchoolModel(
      idSchool: 'sch_sman9_bdl',
      namaSekolah: 'SMAN 9 Bandar Lampung',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Bandar Lampung',
      kecamatan: 'Tanjung Karang Barat',
      npsn: '10807070',
      latitude: -5.3906,
      longitude: 105.2482,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 150,
        PpdbConstants.jalurPrestasi: 90,
        PpdbConstants.jalurAfirmasi: 45,
        PpdbConstants.jalurMutasi: 15,
      },
      passingGrade: 88.0,
      fasilitas: <String>[
        'Laboratorium Fisika, Kimia & Biologi',
        'Laboratorium Bahasa & Multimedia',
        'Perpustakaan Terakreditasi A',
        'Aula Serbaguna',
        'Lapangan Olahraga',
        'Kantin Sehat',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://smalan.sch.id',
      alamatPosko:
          'Gedung Sekretariat PPDB SMAN 9, Jl. Panglima Polim No. 18, Segala Mider, Kec. Tanjung Karang Barat, Kota Bandar Lampung',
      fotoUtama: _imgCampusHall,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama & Halaman',
          fotoUrl: _imgCampusHall,
          keterangan: 'Kompleks ruang belajar dan sekretariat PPDB SMAN 9 Bandar Lampung.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA Terpadu',
          fotoUrl: _imgScienceLab,
          keterangan: 'Ruang praktikum Fisika, Kimia, dan Biologi dengan perangkat standar.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Ruang literasi ber-AC dengan koleksi buku terakreditasi A.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Arena basket, voli, dan kegiatan upacara sekolah.',
        ),
      ],
    ),
    SchoolModel(
      idSchool: 'sch_sman1_bdl',
      namaSekolah: 'SMAN 1 Bandar Lampung',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Bandar Lampung',
      kecamatan: 'Enggal',
      npsn: '10807020',
      latitude: -5.421843,
      longitude: 105.265180,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 144,
        PpdbConstants.jalurPrestasi: 86,
        PpdbConstants.jalurAfirmasi: 43,
        PpdbConstants.jalurMutasi: 15,
      },
      passingGrade: 86.5,
      fasilitas: <String>[
        'Laboratorium IPA & Komputer',
        'Perpustakaan & Ruang Baca',
        'Studio Musik & Seni',
        'Lapangan Upacara & Olahraga',
        'Mushola',
        'Wi-Fi Area Sekolah',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://www.smansa-bdl.sch.id',
      alamatPosko:
          'Posko Verifikasi Berkas SMAN 1, Jl. Jenderal Sudirman No. 41, Rawa Laut, Kec. Enggal, Kota Bandar Lampung',
      fotoUtama: _imgCampusClassic,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Sekolah',
          fotoUrl: _imgCampusClassic,
          keterangan: 'Fasad lingkungan belajar SMAN 1 Bandar Lampung di kawasan Enggal.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA',
          fotoUrl: _imgScienceLab,
          keterangan: 'Fasilitas eksperimen sains untuk kelas X hingga XII.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer',
          fotoUrl: _imgComputerLab,
          keterangan: 'Ruang praktik informatika dan asesmen nasional berbasis komputer.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan & Ruang Baca',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Pojok baca nyaman untuk diskusi dan tugas mandiri siswa.',
        ),
      ],
    ),
    SchoolModel(
      idSchool: 'sch_smpn1_bdl',
      namaSekolah: 'SMPN 1 Bandar Lampung',
      jenjang: 'SMP',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Bandar Lampung',
      kecamatan: 'Enggal',
      npsn: '10807198',
      latitude: -5.421141,
      longitude: 105.264823,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 144,
        PpdbConstants.jalurPrestasi: 86,
        PpdbConstants.jalurAfirmasi: 43,
        PpdbConstants.jalurMutasi: 15,
      },
      passingGrade: 87.5,
      fasilitas: <String>[
        'Laboratorium IPA',
        'Laboratorium TIK & Komputer',
        'Perpustakaan Sekolah',
        'Ruang Kesenian & Ekstrakurikuler',
        'Lapangan Olahraga',
        'Ruang UKS',
      ],
      urlPortalPpdb: portalPpdbBandarLampungSdSmp,
      websiteResmi: 'https://smpn1bandarlampung.sch.id',
      alamatPosko:
          'Posko Layanan PPDB SMPN 1, Jl. Mr. Gele Harun No. 30, Rawa Laut, Kec. Enggal, Kota Bandar Lampung',
      fotoUtama: _imgClassroom,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Ruang Kelas Utama',
          fotoUrl: _imgClassroom,
          keterangan: 'Ruang belajar kondusif dengan pencahayaan alami di SMPN 1.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium TIK',
          fotoUrl: _imgComputerLab,
          keterangan: 'Ruang komputer untuk literasi digital dan ANBK.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Koleksi buku pelajaran, fiksi edukatif, dan ensiklopedia siswa.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Area olahraga dan pembinaan ekstrakurikuler basket serta voli.',
        ),
      ],
    ),
    SchoolModel(
      idSchool: 'sch_smpn2_bdl',
      namaSekolah: 'SMPN 2 Bandar Lampung',
      jenjang: 'SMP',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Bandar Lampung',
      kecamatan: 'Rajabasa',
      npsn: '10807209',
      latitude: -5.3768,
      longitude: 105.2217,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 160,
        PpdbConstants.jalurPrestasi: 96,
        PpdbConstants.jalurAfirmasi: 48,
        PpdbConstants.jalurMutasi: 16,
      },
      passingGrade: 88.5,
      fasilitas: <String>[
        'Laboratorium IPA & Bahasa',
        'Laboratorium Komputer',
        'Perpustakaan Digital',
        'Ruang Multimedia',
        'Masjid Sekolah',
        'Lapangan Basket & Voli',
      ],
      urlPortalPpdb: portalPpdbBandarLampungSdSmp,
      websiteResmi: 'https://smpn2bandarlampung.sch.id',
      alamatPosko:
          'Loket Verifikasi PPDB SMPN 2, Jl. Pramuka No. 108, Rajabasa Nunyai, Kec. Rajabasa, Kota Bandar Lampung',
      fotoUtama: _imgCampusModern,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Sekolah & Loket PPDB',
          fotoUrl: _imgCampusModern,
          keterangan: 'Kawasan gedung utama SMPN 2 di Tanjung Karang Pusat.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA & Bahasa',
          fotoUrl: _imgScienceLab,
          keterangan: 'Sarana praktikum sains terpadu untuk tingkat SMP.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Digital',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Ruang baca modern pendukung gerakan literasi sekolah.',
        ),
        FacilityDocModel(
          nama: 'Ruang Kolaborasi Siswa',
          fotoUrl: _imgStudyCollab,
          keterangan: 'Area diskusi kelompok dan persiapan kompetisi akademik.',
        ),
      ],
    ),
    SchoolModel(
      idSchool: 'sch_smpn22_bdl',
      namaSekolah: 'SMPN 22 Bandar Lampung',
      jenjang: 'SMP',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Bandar Lampung',
      kecamatan: 'Rajabasa',
      npsn: '10807194',
      latitude: -5.3729,
      longitude: 105.2398,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 144,
        PpdbConstants.jalurPrestasi: 72,
        PpdbConstants.jalurAfirmasi: 42,
        PpdbConstants.jalurMutasi: 14,
      },
      passingGrade: 83.5,
      fasilitas: <String>[
        'Laboratorium IPA',
        'Laboratorium Komputer',
        'Perpustakaan & Pojok Literasi',
        'Lapangan Futsal & Basket',
        'Mushola',
        'Kantin Sekolah',
      ],
      urlPortalPpdb: portalPpdbBandarLampungSdSmp,
      websiteResmi: 'https://smpn22bdl.sch.id',
      alamatPosko:
          'Ruang Panitia PPDB SMPN 22, Jl. Zainal Abidin Pagar Alam No. 109, Gedong Meneng, Kec. Rajabasa, Kota Bandar Lampung',
      fotoUtama: _imgLearningRoom,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Ruang Belajar SMPN 22',
          fotoUrl: _imgLearningRoom,
          keterangan: 'Suasana pembelajaran aktif dan interaktif di kawasan Rajabasa.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer',
          fotoUrl: _imgComputerLab,
          keterangan: 'Unit komputer untuk praktik informatika dan simulasi ujian.',
        ),
        FacilityDocModel(
          nama: 'Pojok Literasi & Perpustakaan',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Fasilitas peminjaman buku dan area baca siswa.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Futsal & Basket',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Lapangan olahraga aktif untuk kegiatan kesiswaan.',
        ),
      ],
    ),
    SchoolModel(
      idSchool: 'sch_smkn2_bdl',
      namaSekolah: 'SMKN 2 Bandar Lampung',
      jenjang: 'SMK',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Bandar Lampung',
      kecamatan: 'Rajabasa',
      npsn: '10807213',
      latitude: -5.3643,
      longitude: 105.2459,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 60,
        PpdbConstants.jalurPrestasi: 390,
        PpdbConstants.jalurAfirmasi: 90,
        PpdbConstants.jalurMutasi: 30,
      },
      passingGrade: 84.0,
      fasilitas: <String>[
        'Bengkel Teknik Otomotif & Mesin',
        'Laboratorium TKJ & Rekayasa Perangkat Lunak',
        'Workshop Teknik Listrik & Elektronika',
        'Teaching Factory & Bursa Kerja Khusus',
        'Perpustakaan Teknis',
        'Masjid & Lapangan Olahraga',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://smkn2bdl.sch.id',
      alamatPosko:
          'Gedung Utama Posko PPDB SMKN 2, Jl. Prof. Dr. Ir. Sumantri Brojonegoro No. 1, Gedong Meneng, Kec. Rajabasa, Kota Bandar Lampung',
      fotoUtama: _imgCampusHall,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama Vokasi',
          fotoUrl: _imgCampusHall,
          keterangan: 'Area kampus teknik SMKN 2 Bandar Lampung di Rajabasa.',
        ),
        FacilityDocModel(
          nama: 'Lab TKJ & Rekayasa Perangkat Lunak',
          fotoUrl: _imgComputerLab,
          keterangan: 'Laboratorium pemrograman, jaringan komputer, dan sertifikasi IT.',
        ),
        FacilityDocModel(
          nama: 'Workshop & Lab Pengujian',
          fotoUrl: _imgScienceLab,
          keterangan: 'Ruang praktik terapan untuk kompetensi keahlian teknik.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Teknis',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Referensi buku kejuruan dan panduan praktik industri.',
        ),
      ],
    ),
    SchoolModel(
      idSchool: 'sch_smkn4_bdl',
      namaSekolah: 'SMKN 4 Bandar Lampung',
      jenjang: 'SMK',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Bandar Lampung',
      kecamatan: 'Enggal',
      npsn: '10807215',
      latitude: -5.4236,
      longitude: 105.2621,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 55,
        PpdbConstants.jalurPrestasi: 360,
        PpdbConstants.jalurAfirmasi: 82,
        PpdbConstants.jalurMutasi: 28,
      },
      passingGrade: 85.0,
      fasilitas: <String>[
        'Laboratorium Akuntansi & Perbankan Mini',
        'Laboratorium Komputer & DKV',
        'Studio Praktik Perhotelan & Pariwisata',
        'Ruang Simulasi Perkantoran',
        'Perpustakaan & Auditorium',
        'Bursa Kerja Khusus (BKK)',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://smkn4bdl.sch.id',
      alamatPosko:
          'Posko Verifikasi PPDB SMKN 4, Jl. Hos Cokroaminoto No. 102, Enggal, Kec. Enggal, Kota Bandar Lampung',
      fotoUtama: _imgStudyCollab,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Area Simulasi Bisnis & Perkantoran',
          fotoUrl: _imgStudyCollab,
          keterangan: 'Ruang kolaborasi bisnis, akuntansi, dan layanan publik.',
        ),
        FacilityDocModel(
          nama: 'Lab Komputer & DKV',
          fotoUrl: _imgComputerLab,
          keterangan: 'Studio komputer desain komunikasi visual dan sistem informasi.',
        ),
        FacilityDocModel(
          nama: 'Gedung Sekolah Enggal',
          fotoUrl: _imgCampusModern,
          keterangan: 'Lokasi strategis di pusat Kota Bandar Lampung.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan & Ruang Referensi',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Koleksi literatur bisnis, pariwisata, dan ekonomi kreatif.',
        ),
      ],
    ),
    SchoolModel(
      idSchool: 'sch_sdn2_rawalaut',
      namaSekolah: 'SDN 2 Rawa Laut',
      jenjang: 'SD',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Bandar Lampung',
      kecamatan: 'Enggal',
      npsn: '10807481',
      latitude: -5.4249,
      longitude: 105.2688,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 84,
        PpdbConstants.jalurPrestasi: 0,
        PpdbConstants.jalurAfirmasi: 18,
        PpdbConstants.jalurMutasi: 6,
      },
      passingGrade: 0.0,
      fasilitas: <String>[
        'Ruang Kelas Ramah Anak',
        'Perpustakaan & Taman Baca',
        'Ruang Komputer Dasar',
        'Ruang UKS',
        'Halaman Bermain & Olahraga',
        'Mushola',
      ],
      urlPortalPpdb: portalPpdbBandarLampungSdSmp,
      websiteResmi: '',
      alamatPosko:
          'Ruang Guru & Posko PPDB SDN 2 Rawa Laut, Jl. Cendana No. 33, Rawa Laut, Kec. Enggal, Kota Bandar Lampung',
      fotoUtama: _imgClassroom,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Ruang Kelas Ramah Anak',
          fotoUrl: _imgClassroom,
          keterangan: 'Kelas bersih, tertata, dan nyaman untuk siswa sekolah dasar.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan & Taman Baca',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Buku cerita bergambar dan modul literasi dasar anak.',
        ),
        FacilityDocModel(
          nama: 'Ruang Pembelajaran Aktif',
          fotoUrl: _imgLearningRoom,
          keterangan: 'Pendampingan belajar interaktif bersama guru kelas.',
        ),
        FacilityDocModel(
          nama: 'Halaman Olahraga & Bermain',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Area aktivitas fisik pagi dan upacara bendera.',
        ),
      ],
    ),
    SchoolModel(
      idSchool: 'sch_sdn1_sukarame',
      namaSekolah: 'SDN 1 Sukarame',
      jenjang: 'SD',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Bandar Lampung',
      kecamatan: 'Sukarame',
      npsn: '10807528',
      latitude: -5.3858,
      longitude: 105.2937,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 78,
        PpdbConstants.jalurPrestasi: 0,
        PpdbConstants.jalurAfirmasi: 17,
        PpdbConstants.jalurMutasi: 5,
      },
      passingGrade: 0.0,
      fasilitas: <String>[
        'Ruang Kelas Nyaman',
        'Perpustakaan Anak',
        'Ruang UKS & Kantin Sehat',
        'Lapangan Upacara & Bermain',
        'Mushola',
        'Area Parkir Antar-Jemput',
      ],
      urlPortalPpdb: portalPpdbBandarLampungSdSmp,
      websiteResmi: '',
      alamatPosko:
          'Sekretariat PPDB SDN 1 Sukarame, Jl. Letkol Endro Suratmin, Sukarame, Kec. Sukarame, Kota Bandar Lampung',
      fotoUtama: _imgLearningRoom,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Ruang Kelas Nyaman',
          fotoUrl: _imgLearningRoom,
          keterangan: 'Ruang kelas dasar yang terang dengan ventilasi baik.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Anak',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Ruang baca tematik untuk menumbuhkan minat baca sejak dini.',
        ),
        FacilityDocModel(
          nama: 'Halaman Upacara & Bermain',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Area terbuka aman untuk bermain dan olahraga siswa.',
        ),
      ],
    ),

    // =========================================================================
    // 2. KOTA METRO
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_metro',
      namaSekolah: 'SMAN 1 Metro',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kota Metro',
      kecamatan: 'Metro Timur',
      npsn: '10807561',
      latitude: -5.1085,
      longitude: 105.3303,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 162,
        PpdbConstants.jalurPrestasi: 97,
        PpdbConstants.jalurAfirmasi: 49,
        PpdbConstants.jalurMutasi: 16,
      },
      passingGrade: 88.5,
      fasilitas: <String>[
        'Laboratorium IPA Lengkap',
        'Laboratorium Komputer & Bahasa',
        'Perpustakaan Terakreditasi A',
        'Lapangan Basket & Atletik',
        'Masjid & Aula Serbaguna',
        'Ruang OSIS & UKS',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://sman1metro.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Metro, Jl. Jend. AH Nasution No. 222, Yosodadi, Kec. Metro Timur, Kota Metro',
      fotoUtama: _imgCampusClassic,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Sekolah SMAN 1 Metro',
          fotoUrl: _imgCampusClassic,
          keterangan: 'Kompleks utama SMA unggulan di pusat Kota Pendidikan Metro.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA',
          fotoUrl: _imgScienceLab,
          keterangan: 'Fasilitas praktikum Fisika, Kimia, dan Biologi.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer',
          fotoUrl: _imgComputerLab,
          keterangan: 'Sarana pembelajaran informatika dan CBT.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Koleksi referensi akademik lengkap bagi pelajar Kota Metro.',
        ),
      ],
    ),

    // =========================================================================
    // 3. KABUPATEN LAMPUNG SELATAN
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_kalianda',
      namaSekolah: 'SMAN 1 Kalianda',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Lampung Selatan',
      kecamatan: 'Kalianda',
      npsn: '10800691',
      latitude: -5.726551,
      longitude: 105.588417,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 156,
        PpdbConstants.jalurPrestasi: 94,
        PpdbConstants.jalurAfirmasi: 47,
        PpdbConstants.jalurMutasi: 15,
      },
      passingGrade: 85.5,
      fasilitas: <String>[
        'Laboratorium Fisika, Kimia & Biologi',
        'Laboratorium Komputer & Internet',
        'Perpustakaan Sekolah',
        'Lapangan Olahraga Terbuka',
        'Masjid Sekolah',
        'Kantin Sehat & UKS',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://sman1kalianda.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Kalianda, Jl. Kolonel Makmun Rasyid No. 149, Way Urang, Kec. Kalianda, Kab. Lampung Selatan',
      fotoUtama: _imgCampusModern,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama SMAN 1 Kalianda',
          fotoUrl: _imgCampusModern,
          keterangan: 'Lingkungan belajar utama di ibu kota Kabupaten Lampung Selatan.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer',
          fotoUrl: _imgComputerLab,
          keterangan: 'Ruang praktik komputer untuk pembelajaran dan ANBK.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan & Literasi',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Ruang baca tenang dengan koleksi buku kurikulum terbaru.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Sarana olahraga basket, voli, dan futsal siswa.',
        ),
      ],
    ),

    // =========================================================================
    // 4. KABUPATEN LAMPUNG TENGAH
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_terbanggibesar',
      namaSekolah: 'SMAN 1 Terbanggi Besar',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Lampung Tengah',
      kecamatan: 'Terbanggi Besar',
      npsn: '10802066',
      latitude: -4.8982,
      longitude: 105.2116,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 160,
        PpdbConstants.jalurPrestasi: 96,
        PpdbConstants.jalurAfirmasi: 48,
        PpdbConstants.jalurMutasi: 16,
      },
      passingGrade: 86.0,
      fasilitas: <String>[
        'Laboratorium IPA Terpadu',
        'Laboratorium Komputer & CBT',
        'Perpustakaan Digital',
        'Aula Serbaguna',
        'Lapangan Basket & Sepak Bola',
        'Masjid Sekolah',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://sman1terbanggibesar.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Terbanggi Besar, Jl. Jend. Ahmad Yani No. 1, Poncowati, Kec. Terbanggi Besar, Kab. Lampung Tengah',
      fotoUtama: _imgCampusHall,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Sekolah',
          fotoUrl: _imgCampusHall,
          keterangan: 'Kawasan sekolah negeri unggulan di Kabupaten Lampung Tengah.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA',
          fotoUrl: _imgScienceLab,
          keterangan: 'Ruang praktikum sains untuk mendukung riset siswa.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Digital',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Perpustakaan luas dengan akses katalog bacaan lengkap.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Lapangan multifungsi untuk PJOK dan kejuaraan pelajar.',
        ),
      ],
    ),

    // =========================================================================
    // 5. KABUPATEN LAMPUNG UTARA
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_kotabumi',
      namaSekolah: 'SMAN 1 Kotabumi',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Lampung Utara',
      kecamatan: 'Kotabumi Selatan',
      npsn: '10802955',
      latitude: -4.8284,
      longitude: 104.8792,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 144,
        PpdbConstants.jalurPrestasi: 86,
        PpdbConstants.jalurAfirmasi: 43,
        PpdbConstants.jalurMutasi: 15,
      },
      passingGrade: 85.0,
      fasilitas: <String>[
        'Laboratorium IPA',
        'Laboratorium Komputer',
        'Perpustakaan Sekolah',
        'Lapangan Basket & Voli',
        'Ruang Seni & Budaya',
        'Masjid Sekolah',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://smansatukotabumi.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Kotabumi, Jl. Ganesa No. 5A, Tanjung Aman, Kec. Kotabumi Selatan, Kab. Lampung Utara',
      fotoUtama: _imgCampusClassic,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama Kotabumi',
          fotoUrl: _imgCampusClassic,
          keterangan: 'Gedung sekolah dan layanan informasi PPDB di Lampung Utara.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer',
          fotoUrl: _imgComputerLab,
          keterangan: 'Fasilitas pembelajaran TIK dan ujian berbasis komputer.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Ruang baca siswa dengan koleksi literatur nasional.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Arena basket dan voli sekolah.',
        ),
      ],
    ),

    // =========================================================================
    // 6. KABUPATEN LAMPUNG TIMUR
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_sukadana',
      namaSekolah: 'SMAN 1 Sukadana',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Lampung Timur',
      kecamatan: 'Sukadana',
      npsn: '10814058',
      latitude: -5.0469,
      longitude: 105.5303,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 138,
        PpdbConstants.jalurPrestasi: 82,
        PpdbConstants.jalurAfirmasi: 42,
        PpdbConstants.jalurMutasi: 14,
      },
      passingGrade: 83.5,
      fasilitas: <String>[
        'Laboratorium IPA',
        'Laboratorium Komputer',
        'Perpustakaan & Ruang Baca',
        'Lapangan Olahraga',
        'Mushola Sekolah',
        'Ruang UKS & BK',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://sman1sukadana.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Sukadana, Jl. Ki Hajar Dewantara No. 1, Pasar Sukadana, Kec. Sukadana, Kab. Lampung Timur',
      fotoUtama: _imgCampusModern,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Sekolah Sukadana',
          fotoUrl: _imgCampusModern,
          keterangan: 'Gedung utama dan ruang pelayanan pendaftaran PPDB.',
        ),
        FacilityDocModel(
          nama: 'Ruang Kelas Interaktif',
          fotoUrl: _imgClassroom,
          keterangan: 'Ruang kelas bersih dan nyaman untuk kegiatan belajar.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA',
          fotoUrl: _imgScienceLab,
          keterangan: 'Sarana praktikum mata pelajaran sains.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Ruang koleksi buku paket dan bahan bacaan siswa.',
        ),
      ],
    ),

    // =========================================================================
    // 7. KABUPATEN LAMPUNG BARAT
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_liwa',
      namaSekolah: 'SMAN 1 Liwa',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Lampung Barat',
      kecamatan: 'Balik Bukit',
      npsn: '10803533',
      latitude: -5.0390,
      longitude: 104.0987,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 140,
        PpdbConstants.jalurPrestasi: 84,
        PpdbConstants.jalurAfirmasi: 42,
        PpdbConstants.jalurMutasi: 14,
      },
      passingGrade: 84.5,
      fasilitas: <String>[
        'Laboratorium IPA Terpadu',
        'Laboratorium Komputer & Multimedia',
        'Perpustakaan Sekolah',
        'Lapangan Upacara & Olahraga',
        'Masjid Sekolah',
        'Asrama / Ruang Ekstrakurikuler',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://sman1liwa.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Liwa, Jl. Piere Tendean No. 1/3, Way Empulau Ulu, Kec. Balik Bukit, Kab. Lampung Barat',
      fotoUtama: _imgCampusHall,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama SMAN 1 Liwa',
          fotoUrl: _imgCampusHall,
          keterangan: 'Lingkungan sekolah asri di dataran tinggi Liwa, Lampung Barat.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer',
          fotoUrl: _imgComputerLab,
          keterangan: 'Fasilitas pembelajaran digital dan simulasi ujian.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan & Ruang Baca',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Koleksi buku pelajaran dan pojok literasi pelajar.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Area olahraga terbuka untuk kegiatan ekstrakurikuler.',
        ),
      ],
    ),

    // =========================================================================
    // 8. KABUPATEN TULANG BAWANG
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_menggala',
      namaSekolah: 'SMAN 1 Menggala',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Tulang Bawang',
      kecamatan: 'Menggala',
      npsn: '10809290',
      latitude: -4.491420,
      longitude: 105.231975,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 132,
        PpdbConstants.jalurPrestasi: 78,
        PpdbConstants.jalurAfirmasi: 40,
        PpdbConstants.jalurMutasi: 13,
      },
      passingGrade: 82.5,
      fasilitas: <String>[
        'Laboratorium IPA',
        'Laboratorium Komputer',
        'Perpustakaan Sekolah',
        'Lapangan Basket & Futsal',
        'Mushola',
        'Ruang Konseling & UKS',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://sman1menggala.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Menggala, Jl. Cendana No. 5, Gunung Sakti, Menggala Selatan, Kec. Menggala, Kab. Tulang Bawang',
      fotoUtama: _imgCampusClassic,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Sekolah Menggala',
          fotoUrl: _imgCampusClassic,
          keterangan: 'Kompleks belajar utama di pusat Kabupaten Tulang Bawang.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA',
          fotoUrl: _imgScienceLab,
          keterangan: 'Ruang praktik sains dilengkapi alat peraga laboratorium.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer',
          fotoUrl: _imgComputerLab,
          keterangan: 'Ruang praktik TIK dan pelaksanaan ANBK.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Sarana penunjang literasi dan tugas ilmiah siswa.',
        ),
      ],
    ),

    // =========================================================================
    // 9. KABUPATEN TULANG BAWANG BARAT
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_tumijajar',
      namaSekolah: 'SMAN 1 Tumijajar',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Tulang Bawang Barat',
      kecamatan: 'Tumijajar',
      npsn: '10809297',
      latitude: -4.6350,
      longitude: 105.0742,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 144,
        PpdbConstants.jalurPrestasi: 86,
        PpdbConstants.jalurAfirmasi: 43,
        PpdbConstants.jalurMutasi: 15,
      },
      passingGrade: 84.0,
      fasilitas: <String>[
        'Laboratorium IPA',
        'Laboratorium Komputer & Jaringan',
        'Perpustakaan Modern',
        'Lapangan Olahraga',
        'Masjid Sekolah',
        'Taman Baca Terbuka',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://sman1tumijajar.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Tumijajar, Jl. Jenderal Sudirman No. 92, Daya Murni, Kec. Tumijajar, Kab. Tulang Bawang Barat',
      fotoUtama: _imgStudyCollab,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Area Belajar & Kolaborasi',
          fotoUrl: _imgStudyCollab,
          keterangan: 'Suasana belajar kolaboratif di SMAN 1 Tumijajar, Tubaba.',
        ),
        FacilityDocModel(
          nama: 'Gedung Utama Sekolah',
          fotoUrl: _imgCampusModern,
          keterangan: 'Gedung sekolah dan pusat layanan informasi PPDB.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer',
          fotoUrl: _imgComputerLab,
          keterangan: 'Laboratorium TIK untuk menunjang kompetensi digital siswa.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Modern',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Ruang baca nyaman dengan koleksi buku ajar dan referensi.',
        ),
      ],
    ),

    // =========================================================================
    // 10. KABUPATEN TANGGAMUS
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_kotaagung',
      namaSekolah: 'SMAN 1 Kota Agung',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Tanggamus',
      kecamatan: 'Kota Agung',
      npsn: '10805058',
      latitude: -5.4893,
      longitude: 104.6234,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 148,
        PpdbConstants.jalurPrestasi: 88,
        PpdbConstants.jalurAfirmasi: 44,
        PpdbConstants.jalurMutasi: 15,
      },
      passingGrade: 84.5,
      fasilitas: <String>[
        'Laboratorium IPA Terpadu',
        'Laboratorium Komputer',
        'Perpustakaan Sekolah',
        'Lapangan Basket & Voli',
        'Masjid Sekolah',
        'Ruang UKS & Kantin Sehat',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://sman1kotaagung.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Kota Agung, Jl. Bhayangkara No. 77, Kuripan, Kec. Kota Agung, Kab. Tanggamus',
      fotoUtama: _imgCampusModern,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama SMAN 1 Kota Agung',
          fotoUrl: _imgCampusModern,
          keterangan: 'Pusat pendidikan menengah unggulan di Kabupaten Tanggamus.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA',
          fotoUrl: _imgScienceLab,
          keterangan: 'Ruang praktikum sains untuk pembelajaran berbasis eksperimen.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Ruang baca dengan koleksi buku akademik dan literasi umum.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Sarana kebugaran dan pembinaan olahraga pelajar.',
        ),
      ],
    ),

    // =========================================================================
    // 11. KABUPATEN WAY KANAN
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_blambanganumpu',
      namaSekolah: 'SMAN 1 Blambangan Umpu',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Way Kanan',
      kecamatan: 'Blambangan Umpu',
      npsn: '10806792',
      latitude: -4.508802,
      longitude: 104.518277,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 126,
        PpdbConstants.jalurPrestasi: 76,
        PpdbConstants.jalurAfirmasi: 38,
        PpdbConstants.jalurMutasi: 12,
      },
      passingGrade: 82.0,
      fasilitas: <String>[
        'Laboratorium IPA',
        'Laboratorium Komputer',
        'Perpustakaan Sekolah',
        'Lapangan Upacara & Olahraga',
        'Mushola Sekolah',
        'Ruang BK & UKS',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: '',
      alamatPosko:
          'Posko PPDB SMAN 1 Blambangan Umpu, Jl. Jenderal Sudirman KM. 1, Blambangan Umpu, Kec. Blambangan Umpu, Kab. Way Kanan',
      fotoUtama: _imgCampusHall,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Sekolah Blambangan Umpu',
          fotoUrl: _imgCampusHall,
          keterangan: 'Area sekolah negeri di ibu kota Kabupaten Way Kanan.',
        ),
        FacilityDocModel(
          nama: 'Ruang Kelas Pembelajaran',
          fotoUrl: _imgClassroom,
          keterangan: 'Kelas kondusif dan rapi untuk proses belajar mengajar.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer',
          fotoUrl: _imgComputerLab,
          keterangan: 'Ruang praktik komputer dan asesmen digital.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Fasilitas bacaan siswa dan referensi tugas sekolah.',
        ),
      ],
    ),

    // =========================================================================
    // 12. KABUPATEN PESAWARAN
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_gedongtataan',
      namaSekolah: 'SMAN 1 Gedong Tataan',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Pesawaran',
      kecamatan: 'Gedong Tataan',
      npsn: '10800690',
      latitude: -5.3829,
      longitude: 105.1045,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 150,
        PpdbConstants.jalurPrestasi: 90,
        PpdbConstants.jalurAfirmasi: 45,
        PpdbConstants.jalurMutasi: 15,
      },
      passingGrade: 85.0,
      fasilitas: <String>[
        'Laboratorium IPA Terpadu',
        'Laboratorium Komputer & CBT',
        'Perpustakaan Sekolah',
        'Lapangan Basket & Futsal',
        'Masjid Sekolah',
        'Aula & Kantin Sehat',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://sman1gedongtataan.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Gedong Tataan, Jl. Swadaya (Jl. Ahmad Yani), Sukaraja, Kec. Gedong Tataan, Kab. Pesawaran',
      fotoUtama: _imgCampusClassic,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama Gedong Tataan',
          fotoUrl: _imgCampusClassic,
          keterangan: 'Kompleks utama SMA unggulan di Kabupaten Pesawaran.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer & CBT',
          fotoUrl: _imgComputerLab,
          keterangan: 'Sarana ujian berbasis komputer dan praktik informatika.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA',
          fotoUrl: _imgScienceLab,
          keterangan: 'Ruang eksperimen Fisika, Kimia, dan Biologi.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Lapangan basket dan futsal untuk kegiatan kesiswaan.',
        ),
      ],
    ),

    // =========================================================================
    // 13. KABUPATEN PRINGSEWU
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_pringsewu',
      namaSekolah: 'SMAN 1 Pringsewu',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Pringsewu',
      kecamatan: 'Pringsewu',
      npsn: '10805055',
      latitude: -5.350964,
      longitude: 104.968845,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 162,
        PpdbConstants.jalurPrestasi: 97,
        PpdbConstants.jalurAfirmasi: 49,
        PpdbConstants.jalurMutasi: 16,
      },
      passingGrade: 87.5,
      fasilitas: <String>[
        'Laboratorium Fisika, Kimia & Biologi',
        'Laboratorium Komputer & Bahasa',
        'Perpustakaan Terakreditasi A',
        'Lapangan Basket & Atletik',
        'Masjid & Aula Serbaguna',
        'Wi-Fi Area Sekolah',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://sman1pringsewu.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Pringsewu, Jl. Olahraga No. 1, Pringsewu Barat, Kec. Pringsewu, Kab. Pringsewu',
      fotoUtama: _imgCampusModern,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Sekolah SMAN 1 Pringsewu',
          fotoUrl: _imgCampusModern,
          keterangan: 'Lingkungan akademik favorit di pusat Kabupaten Pringsewu.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Ruang baca terakreditasi A dengan koleksi buku olimpiade.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA',
          fotoUrl: _imgScienceLab,
          keterangan: 'Laboratorium sains pendukung prestasi akademik siswa.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Fasilitas olahraga lengkap di kawasan Jl. Olahraga.',
        ),
      ],
    ),

    // =========================================================================
    // 14. KABUPATEN MESUJI
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_tanjungraya',
      namaSekolah: 'SMAN 1 Tanjung Raya',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Mesuji',
      kecamatan: 'Tanjung Raya',
      npsn: '10804196',
      latitude: -3.9750,
      longitude: 105.3464,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 120,
        PpdbConstants.jalurPrestasi: 72,
        PpdbConstants.jalurAfirmasi: 36,
        PpdbConstants.jalurMutasi: 12,
      },
      passingGrade: 81.5,
      fasilitas: <String>[
        'Laboratorium IPA',
        'Laboratorium Komputer',
        'Perpustakaan Sekolah',
        'Lapangan Olahraga',
        'Mushola',
        'Ruang UKS & Ekstrakurikuler',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: '',
      alamatPosko:
          'Posko PPDB SMAN 1 Tanjung Raya, Desa Brabasan, Kec. Tanjung Raya, Kab. Mesuji',
      fotoUtama: _imgLearningRoom,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Ruang Belajar Tanjung Raya',
          fotoUrl: _imgLearningRoom,
          keterangan: 'Fasilitas pembelajaran siswa di Kabupaten Mesuji.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer',
          fotoUrl: _imgComputerLab,
          keterangan: 'Ruang komputer untuk praktik TIK dan ujian daring.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl: _imgLibraryBooks,
          keterangan: 'Koleksi buku pelajaran dan literasi umum.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Area olahraga dan kegiatan upacara sekolah.',
        ),
      ],
    ),

    // =========================================================================
    // 15. KABUPATEN PESISIR BARAT
    // =========================================================================
    SchoolModel(
      idSchool: 'sch_sman1_pesisirtengah',
      namaSekolah: 'SMAN 1 Pesisir Tengah',
      jenjang: 'SMA',
      status: 'Negeri',
      akreditasi: 'A',
      kabupaten: 'Kabupaten Pesisir Barat',
      kecamatan: 'Pesisir Tengah',
      npsn: '10803535',
      latitude: -5.2018,
      longitude: 103.9434,
      kontakWa: '',
      kuota: <String, int>{
        PpdbConstants.jalurZonasi: 132,
        PpdbConstants.jalurPrestasi: 78,
        PpdbConstants.jalurAfirmasi: 40,
        PpdbConstants.jalurMutasi: 13,
      },
      passingGrade: 82.5,
      fasilitas: <String>[
        'Laboratorium IPA',
        'Laboratorium Komputer',
        'Perpustakaan & Ruang Baca',
        'Lapangan Basket & Voli',
        'Mushola Sekolah',
        'Ruang Seni & UKS',
      ],
      urlPortalPpdb: portalPpdbLampungSmaSmk,
      websiteResmi: 'https://www.smansasinga.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Pesisir Tengah, Jl. Abdul Hamid Puncak Rawas, Rawas, Kec. Pesisir Tengah, Kab. Pesisir Barat',
      fotoUtama: _imgCampusHall,
      isPhotoVerified: false,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Sekolah Krui',
          fotoUrl: _imgCampusHall,
          keterangan: 'SMA negeri rujukan di pusat Krui, Kabupaten Pesisir Barat.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA',
          fotoUrl: _imgScienceLab,
          keterangan: 'Sarana praktikum sains untuk jenjang SMA.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan & Ruang Baca',
          fotoUrl: _imgLibraryGrand,
          keterangan: 'Ruang literasi siswa dengan koleksi buku referensi.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga',
          fotoUrl: _imgSportsCourt,
          keterangan: 'Lapangan basket dan voli untuk pembelajaran PJOK.',
        ),
      ],
    ),
  ];
}

/// Alias praktis daftar 24 sekolah negeri se-Provinsi Lampung.
const List<SchoolModel> lampungSchoolsData = LampungSchoolsData.schools;
