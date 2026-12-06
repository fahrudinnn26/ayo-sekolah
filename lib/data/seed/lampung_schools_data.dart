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
/// - Menggunakan **hanya foto asli sekolah** yang diverifikasi secara visual
///   dari sumber publik resmi (`*.sch.id`, portal Sekolah Kita Kemendikdasmen,
///   Wikimedia Commons, dan liputan media lokal terverifikasi) lalu diunggah ke
///   Cloudinary (`res.cloudinary.com/x4dvinpt`). Kini seluruh **24/24 sekolah**
///   memiliki foto asli terverifikasi tanpa foto stok maupun gambar generik AI.
class LampungSchoolsData {
  LampungSchoolsData._();

  /// URL portal resmi PPDB jenjang SMA/SMK Provinsi Lampung.
  static const String portalPpdbLampungSmaSmk =
      'https://lampung.siap-ppdb.com';

  /// URL portal resmi PPDB jenjang SD/SMP Kota Bandar Lampung.
  static const String portalPpdbBandarLampungSdSmp =
      'https://bandarlampung.siap-ppdb.com';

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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496580/ayo_sekolah/schools/jpmvqfufjtncliqwjnfy.webp',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Papan Nama & Gedung Utama',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496580/ayo_sekolah/schools/jpmvqfufjtncliqwjnfy.webp',
          keterangan:
              'Area depan dan gedung utama SMAN 2 Bandar Lampung (sumber resmi smandabdl.sch.id).',
        ),
        FacilityDocModel(
          nama: 'Taman & Fasad Gedung Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496582/ayo_sekolah/schools/bzcpu0iistpzqngfxd8s.webp',
          keterangan:
              'Lingkungan taman asri dan fasad gedung berornamen Siger Lampung di SMAN 2 Bandar Lampung.',
        ),
        FacilityDocModel(
          nama: 'Masjid Nurul Hidayah & Halaman',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496584/ayo_sekolah/schools/fghcjwl0h7at5hge0ge7.webp',
          keterangan:
              'Masjid sekolah dan halaman parkir/upacara SMAN 2 Bandar Lampung.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521952/ayo_sekolah/schools/rgpymsh02whzzd0octsq.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Halaman & Gedung Utama SMAN 9',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521952/ayo_sekolah/schools/rgpymsh02whzzd0octsq.jpg',
          keterangan:
              'Halaman depan, taman, dan gedung utama SMAN 9 Bandar Lampung (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10807070).',
        ),
        FacilityDocModel(
          nama: 'Gedung Kelas Dua Lantai',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521953/ayo_sekolah/schools/urlk6gm5tg5l0ci60oa4.jpg',
          keterangan:
              'Bangunan ruang belajar dua lantai SMAN 9 Bandar Lampung (Sekolah Kita Kemendikdasmen).',
        ),
        FacilityDocModel(
          nama: 'Gerbang & Papan Nama Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521952/ayo_sekolah/schools/j4jqgtr5y35nfi7zhkgm.jpg',
          keterangan:
              'Papan nama gerbang masuk Jl. Panglima Polim No. 18, SMAN 9 Bandar Lampung.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521953/ayo_sekolah/schools/glsih2dzmmin3nubol6e.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama SMAN 1 Bandar Lampung',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521953/ayo_sekolah/schools/glsih2dzmmin3nubol6e.jpg',
          keterangan:
              'Fasad gedung utama dan papan nama SMAN 1 Bandar Lampung di Jl. Jend. Sudirman No. 41 (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10807020).',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga & Gedung Kelas',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521952/ayo_sekolah/schools/fhkrhqrnn7zizktfxshn.jpg',
          keterangan:
              'Area lapangan olahraga dan gedung belajar dua lantai SMAN 1 Bandar Lampung.',
        ),
        FacilityDocModel(
          nama: 'Papan Nama Resmi Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521953/ayo_sekolah/schools/ckfutoi6edarqcqidvye.jpg',
          keterangan:
              'Papan identitas resmi SMA Negeri 1 Bandar Lampung, Jl. Jend. Sudirman No. 41.',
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
      websiteResmi: 'https://www.smpn1-bandarlampung.sch.id',
      alamatPosko:
          'Posko Layanan PPDB SMPN 1, Jl. Mr. Gele Harun No. 30, Rawa Laut, Kec. Enggal, Kota Bandar Lampung',
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521955/ayo_sekolah/schools/rvt2u5uwvuetava2rkza.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Serbaguna & Lapangan Olahraga',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521955/ayo_sekolah/schools/rvt2u5uwvuetava2rkza.jpg',
          keterangan:
              'Gedung serbaguna dua lantai dan lapangan basket/futsal SMPN 1 Bandar Lampung (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10807198).',
        ),
        FacilityDocModel(
          nama: 'Gerbang Utama Berornamen Siger',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521955/ayo_sekolah/schools/pgqcb01jeokmtxgtmkhv.jpg',
          keterangan:
              'Gerbang masuk utama SMPN 1 Bandar Lampung di Jl. Mr. Gele Harun No. 30.',
        ),
        FacilityDocModel(
          nama: 'Papan Nama Resmi SMPN 1',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521955/ayo_sekolah/schools/gkt12iynlwnr1ugupcde.jpg',
          keterangan:
              'Papan nama berornamen Siger Lampung milik SMP Negeri 1 Bandar Lampung.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496587/ayo_sekolah/schools/yi2mvlg0bn5ehjpjxdwx.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama & Lapangan Basket',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496587/ayo_sekolah/schools/yi2mvlg0bn5ehjpjxdwx.jpg',
          keterangan:
              'Kompleks gedung tiga lantai dan lapangan basket SMPN 2 Bandar Lampung (Wikimedia Commons).',
        ),
        FacilityDocModel(
          nama: 'Papan Nama Resmi Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525391/ayo_sekolah/facilities/n9xfxvuktdssobep2wo1.jpg',
          keterangan:
              'Monumen papan nama SMP Negeri 2 Bandar Lampung di Jl. Pramuka No. 108, Rajabasa.',
        ),
        FacilityDocModel(
          nama: 'Selasar & Ruang Perpustakaan',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525393/ayo_sekolah/facilities/shoxaw8soqzq3qs1qby9.jpg',
          keterangan:
              'Akses masuk ruang perpustakaan dan koridor sekolah yang bersih di SMPN 2 Bandar Lampung.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521954/ayo_sekolah/schools/gsq3ilfyicxuyivspgtx.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gerbang Siger & Gedung Utama',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521954/ayo_sekolah/schools/gsq3ilfyicxuyivspgtx.jpg',
          keterangan:
              'Tampak depan gerbang berornamen Siger dan gedung utama SMPN 22 Bandar Lampung di Jl. ZA Pagar Alam (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10807194).',
        ),
        FacilityDocModel(
          nama: 'Lapangan Upacara & Gedung Kelas',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525396/ayo_sekolah/facilities/mvnk79cvn6vybrelcciy.jpg',
          keterangan:
              'Lapangan utama dan gedung ruang belajar bertingkat di SMPN 22 Bandar Lampung.',
        ),
        FacilityDocModel(
          nama: 'Aula & Ruang Pertemuan',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525398/ayo_sekolah/facilities/qmn6plcawq8xf0n9c0ei.jpg',
          keterangan:
              'Ruang aula serbaguna untuk kegiatan sekolah dan pertemuan wali murid SMPN 22 Bandar Lampung.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521955/ayo_sekolah/schools/heqn0ieqgx8iukuldv97.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Kantor & Taman Depan',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521955/ayo_sekolah/schools/heqn0ieqgx8iukuldv97.jpg',
          keterangan:
              'Area gedung kantor, taman depan, dan papan nama resmi SMKN 2 Bandar Lampung (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10807213).',
        ),
        FacilityDocModel(
          nama: 'Papan Nama Resmi SMKN 2',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521955/ayo_sekolah/schools/alituoodiloncxn0efxz.jpg',
          keterangan:
              'Papan identitas resmi SMK Negeri 2 Bandar Lampung di Jl. Prof. Dr. Sumantri Brojonegoro.',
        ),
        FacilityDocModel(
          nama: 'Area Depan & Bursa Kerja Khusus',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525428/ayo_sekolah/facilities/hoyuvzc3n9zchjsa8uic.jpg',
          keterangan:
              'Bagian depan SMKN 2 Bandar Lampung dengan papan Bursa Kerja Khusus (BKK) dan kelas mitra industri.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Upacara & Olahraga',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525430/ayo_sekolah/facilities/gsc2h2bkn43dfmc83mag.jpg',
          keterangan:
              'Lapangan luas dan ring basket yang teduh untuk upacara serta kegiatan siswa SMKN 2 Bandar Lampung.',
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
      websiteResmi: 'https://www.smkn4-bdl.sch.id',
      alamatPosko:
          'Posko Verifikasi PPDB SMKN 4, Jl. Hos Cokroaminoto No. 102, Enggal, Kec. Enggal, Kota Bandar Lampung',
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521957/ayo_sekolah/schools/wqrbnvztnmu7tabshdjd.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gerbang Utama & Koridor SMKN 4',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521957/ayo_sekolah/schools/wqrbnvztnmu7tabshdjd.jpg',
          keterangan:
              'Gerbang utama berornamen Siger dan aksara Lampung SMKN 4 Bandar Lampung (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10807215).',
        ),
        FacilityDocModel(
          nama: 'Gedung Kelas & Lapangan Basket',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521956/ayo_sekolah/schools/ysbvrmpamuxqyzsupyia.jpg',
          keterangan:
              'Kompleks ruang belajar dua lantai dan lapangan basket SMKN 4 Bandar Lampung.',
        ),
        FacilityDocModel(
          nama: 'Ruang Kelas & Pembelajaran',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521957/ayo_sekolah/schools/emyvbjwa2klttvopgkui.jpg',
          keterangan:
              'Suasana kegiatan belajar di dalam ruang kelas SMKN 4 Bandar Lampung.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521957/ayo_sekolah/schools/nq2hmdfpwj6hagi02xqu.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Sekolah & Lapangan Upacara',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521957/ayo_sekolah/schools/nq2hmdfpwj6hagi02xqu.jpg',
          keterangan:
              'Gedung dua lantai dan lapangan upacara SDN 2 Rawa Laut Bandar Lampung (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10807481).',
        ),
        FacilityDocModel(
          nama: 'Ruang Kelas Ramah Anak',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521957/ayo_sekolah/schools/jzptjuzy18ttrijjorjl.jpg',
          keterangan:
              'Suasana ruang kelas dan kegiatan belajar siswa SDN 2 Rawa Laut.',
        ),
        FacilityDocModel(
          nama: 'Papan Nama Resmi SDN 2 Rawa Laut',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521958/ayo_sekolah/schools/wv2p9tcmielqo9xg7z0x.jpg',
          keterangan:
              'Papan nama resmi SD Negeri 2 Rawa Laut di Jl. Cendana No. 33, Enggal.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521959/ayo_sekolah/schools/hs1affr95c4d2ucwbvyv.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Papan Nama Siger & Gedung Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521959/ayo_sekolah/schools/hs1affr95c4d2ucwbvyv.jpg',
          keterangan:
              'Papan nama resmi berornamen Siger dan gedung dua lantai SDN 1 Sukarame, Jl. Letkol Endro Suratmin (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10807528).',
        ),
        FacilityDocModel(
          nama: 'Gerbang Masuk & Halaman Depan',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525400/ayo_sekolah/facilities/bi7yx829jwxzsmyikadw.jpg',
          keterangan:
              'Pintu masuk, tempat cuci tangan, dan tugu Siger di halaman depan SDN 1 Sukarame Bandar Lampung.',
        ),
        FacilityDocModel(
          nama: 'Selasar Ruang Kelas',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525402/ayo_sekolah/facilities/gdi0qqv7idnfljkhzf0f.jpg',
          keterangan:
              'Koridor deretan ruang belajar bernuansa hijau yang rapi di SDN 1 Sukarame Bandar Lampung.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521960/ayo_sekolah/schools/tmmvfvtitrwgppbsmqbo.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama & Lapangan Basket',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521960/ayo_sekolah/schools/tmmvfvtitrwgppbsmqbo.jpg',
          keterangan:
              'Fasad gedung utama berornamen Siger dan lapangan basket SMAN 1 Metro (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10807561).',
        ),
        FacilityDocModel(
          nama: 'Papan Nama Resmi SMAN 1 Metro',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521960/ayo_sekolah/schools/ldpvgusrrmqohhi3sxyq.jpg',
          keterangan:
              'Papan identitas resmi SMA Negeri 1 Metro di Jl. Jend. A.H. Nasution No. 222.',
        ),
        FacilityDocModel(
          nama: 'Masjid Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521960/ayo_sekolah/schools/sfixainobanz74stkfmm.jpg',
          keterangan:
              'Bangunan masjid di lingkungan SMAN 1 Metro.',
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
      websiteResmi: 'https://smansakalianda.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Kalianda, Jl. Kolonel Makmun Rasyid No. 149, Way Urang, Kec. Kalianda, Kab. Lampung Selatan',
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521960/ayo_sekolah/schools/gzugj52rhmvrcxbmepqu.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama SMAN 1 Kalianda',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521960/ayo_sekolah/schools/gzugj52rhmvrcxbmepqu.jpg',
          keterangan:
              'Fasad gedung utama dua lantai berornamen Siger dan motif Tapis SMAN 1 Kalianda (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10800691).',
        ),
        FacilityDocModel(
          nama: 'Papan Nama Resmi Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521960/ayo_sekolah/schools/qbowphgssbdvrnmo1hmr.jpg',
          keterangan:
              'Monumen papan nama berornamen Siger milik SMA Negeri 1 Kalianda.',
        ),
        FacilityDocModel(
          nama: 'Halaman & Lingkungan Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521960/ayo_sekolah/schools/kmithxx3dojehwmjcvwb.jpg',
          keterangan:
              'Area taman depan dan selasar gedung SMAN 1 Kalianda.',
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
      websiteResmi: 'https://smansa-gibes.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Terbanggi Besar, Jl. Jend. Ahmad Yani No. 1, Poncowati, Kec. Terbanggi Besar, Kab. Lampung Tengah',
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521962/ayo_sekolah/schools/tkxj8oxpf5pxaqijfrva.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Lobi Utama SMAN 1 Terbanggi Besar',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521962/ayo_sekolah/schools/tkxj8oxpf5pxaqijfrva.jpg',
          keterangan:
              'Fasad teras utama SMAN 1 Terbanggi Besar, Poncowati (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10802066).',
        ),
        FacilityDocModel(
          nama: 'Gerbang Masuk Utama',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521962/ayo_sekolah/schools/jbub9cnwn9ckbmadliw5.jpg',
          keterangan:
              'Gerbang depan kompleks SMA Negeri 1 Terbanggi Besar.',
        ),
        FacilityDocModel(
          nama: 'Masjid Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521962/ayo_sekolah/schools/ej8thhjzzogyn6xwkbwn.jpg',
          keterangan:
              'Fasilitas masjid di lingkungan SMAN 1 Terbanggi Besar.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496590/ayo_sekolah/schools/t9v7sdsmrvhpjluu7mpp.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung & Halaman Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496590/ayo_sekolah/schools/t9v7sdsmrvhpjluu7mpp.jpg',
          keterangan:
              'Dokumentasi gedung utama dan halaman SMAN 1 Kotabumi (sumber resmi smansatukotabumi.sch.id).',
        ),
        FacilityDocModel(
          nama: 'Gerbang Utama Berornamen Siger',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525404/ayo_sekolah/facilities/jtqjhaed5rum4fhii5ad.jpg',
          keterangan:
              'Gerbang masuk utama SMA Negeri 1 Kotabumi di Jl. Ganesa No. 5A, Lampung Utara.',
        ),
        FacilityDocModel(
          nama: 'Halaman Upacara & Gedung Kelas',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525406/ayo_sekolah/facilities/nou7alrefilbafnusarq.jpg',
          keterangan:
              'Lapangan utama berkonblok dengan latar bangunan ruang belajar dua lantai SMAN 1 Kotabumi.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521963/ayo_sekolah/schools/woogtzehmvrcrnua5q1p.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama SMAN 1 Sukadana',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521963/ayo_sekolah/schools/woogtzehmvrcrnua5q1p.jpg',
          keterangan:
              'Tampak depan gedung utama dan halaman SMAN 1 Sukadana, Lampung Timur (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10814058).',
        ),
        FacilityDocModel(
          nama: 'Lingkungan & Halaman Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521963/ayo_sekolah/schools/womghvyj3oicmrmdqcjg.jpg',
          keterangan:
              'Sudut halaman asri dan deretan ruang kelas SMAN 1 Sukadana.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Upacara & Kegiatan Siswa',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521962/ayo_sekolah/schools/llqyitsd9qmxtqd6lsgc.jpg',
          keterangan:
              'Kegiatan baris-berbaris siswa di lapangan utama SMAN 1 Sukadana.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521964/ayo_sekolah/schools/ki1c0ldqpg2ctbaakets.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gerbang Utama SMAN 1 Liwa',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521964/ayo_sekolah/schools/ki1c0ldqpg2ctbaakets.jpg',
          keterangan:
              'Gerbang masuk berornamen Siger dan gedung depan SMAN 1 Liwa, Lampung Barat (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10803533).',
        ),
        FacilityDocModel(
          nama: 'Lapangan Upacara & Gedung Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521964/ayo_sekolah/schools/hv3kr590s98in3mm7ezt.jpg',
          keterangan:
              'Halaman bendera yang asri dengan latar gedung utama SMAN 1 Liwa.',
        ),
        FacilityDocModel(
          nama: 'Tampak Udara Kompleks Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525432/ayo_sekolah/facilities/bejcid1wuwxqzycss6pn.jpg',
          keterangan:
              'Foto udara area SMAN 1 Liwa yang menampilkan gedung kelas, lapangan olahraga, dan masjid sekolah.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Olahraga & Gedung Utama',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525434/ayo_sekolah/facilities/ulcegjkare1xvlpmxzjr.jpg',
          keterangan:
              'Sudut atas halaman bendera dan lapangan olahraga di bagian tengah kompleks SMAN 1 Liwa.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496592/ayo_sekolah/schools/vw0ufqoz4qm0pbasbhrx.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gerbang Utama SMAN 1 Menggala',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496592/ayo_sekolah/schools/vw0ufqoz4qm0pbasbhrx.jpg',
          keterangan:
              'Gerbang masuk resmi SMAN 1 Menggala, Gunung Sakti (sumber resmi sman1menggala.sch.id).',
        ),
        FacilityDocModel(
          nama: 'Tampak Udara Kompleks Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496594/ayo_sekolah/schools/lqecwwnfgpm915mlezie.jpg',
          keterangan:
              'Foto udara keseluruhan gedung belajar, halaman parkir, dan lapangan SMAN 1 Menggala.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Basket & Pendopo',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525436/ayo_sekolah/facilities/mzivqcl2wmrbaazc2slf.jpg',
          keterangan:
              'Area lapangan serbaguna, pendopo, dan deretan ruang kelas SMAN 1 Menggala, Tulang Bawang.',
        ),
        FacilityDocModel(
          nama: 'Ruang Kelas',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525437/ayo_sekolah/facilities/tobyp1fwhe5kssd8vngu.jpg',
          keterangan:
              'Suasana ruang belajar yang terang dan tertata dengan meja kursi individual di SMAN 1 Menggala.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496596/ayo_sekolah/schools/iapysgikcyxmdmyy7hak.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama SMAN 1 Tumijajar',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496596/ayo_sekolah/schools/iapysgikcyxmdmyy7hak.jpg',
          keterangan:
              'Gedung tiga lantai utama SMAN 1 Tumijajar, Daya Murni (sumber resmi sman1tumijajar.sch.id).',
        ),
        FacilityDocModel(
          nama: 'Gedung Ruang Kelas Tiga Lantai',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525410/ayo_sekolah/facilities/wccyepx2yyena7zwtro1.jpg',
          keterangan:
              'Deretan ruang kelas pada gedung bertingkat tiga SMAN 1 Tumijajar, Daya Murni.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer & Jaringan',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525414/ayo_sekolah/facilities/wxpooofsds940yq9zaqj.jpg',
          keterangan:
              'Ruang lab komputer ber-AC dengan deretan komputer desktop dan proyektor untuk praktik siswa.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium IPA',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525418/ayo_sekolah/facilities/ectpe1osdy6aplutlccz.jpg',
          keterangan:
              'Ruang praktikum sains dengan meja lab kayu dan peralatan percobaan siswa SMAN 1 Tumijajar.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521964/ayo_sekolah/schools/tgypkrv5brlbuyq7lsq6.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gerbang Siger & Gedung Utama',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521964/ayo_sekolah/schools/tgypkrv5brlbuyq7lsq6.jpg',
          keterangan:
              'Gerbang utama berornamen Siger dan gedung dua lantai SMAN 1 Kota Agung, Jl. Bhayangkara No. 77, Tanggamus (sumber liputan medinaslampungnews.co.id, NPSN 10805058).',
        ),
        FacilityDocModel(
          nama: 'Fasad Gedung Utama',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525420/ayo_sekolah/facilities/rcpgfnzsjczs87vi8rxy.jpg',
          keterangan:
              'Tampak dekat fasad gedung utama berornamen Siger milik SMAN 1 Kota Agung, Tanggamus.',
        ),
        FacilityDocModel(
          nama: 'Taman & Akses Tangga Lantai Dua',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525423/ayo_sekolah/facilities/aibvf24gwd6970qeqjdu.jpg',
          keterangan:
              'Sudut taman hijau di samping tangga menuju ruang kelas lantai dua SMAN 1 Kota Agung.',
        ),
        FacilityDocModel(
          nama: 'Koridor Ruang Kelas Lantai Dua',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525425/ayo_sekolah/facilities/ojlkn7e94t6meseii1ff.jpg',
          keterangan:
              'Selasar ruang belajar lantai dua yang bersih dan terang di SMAN 1 Kota Agung.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521964/ayo_sekolah/schools/nmtecnhmjkdbxx6wwwqf.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama SMAN 1 Blambangan Umpu',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521964/ayo_sekolah/schools/nmtecnhmjkdbxx6wwwqf.jpg',
          keterangan:
              'Tampak depan gedung utama dan taman SMAN 1 Blambangan Umpu, Way Kanan (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10806792).',
        ),
        FacilityDocModel(
          nama: 'Papan Nama Resmi Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521964/ayo_sekolah/schools/g0c99vjymieoumibbiau.jpg',
          keterangan:
              'Papan nama resmi SMA Negeri 1 Blambangan Umpu di Jl. Jend. Sudirman KM. 1.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Upacara & Area Kelas',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521965/ayo_sekolah/schools/p7mz8lmzvugrojf56rwu.jpg',
          keterangan:
              'Halaman upacara dan lingkungan ruang belajar SMAN 1 Blambangan Umpu.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521966/ayo_sekolah/schools/vtouapn71tbndgnpq5ev.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Fasad Gedung Utama SMAN 1 Gedong Tataan',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521966/ayo_sekolah/schools/vtouapn71tbndgnpq5ev.jpg',
          keterangan:
              'Fasad gedung dua lantai dan papan identitas berornamen Siger SMAN 1 Gedong Tataan, Pesawaran (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10800690).',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Komputer & CBT',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521967/ayo_sekolah/schools/uqdoiydds4f6we91oyed.jpg',
          keterangan:
              'Fasilitas laboratorium komputer aktif yang digunakan siswa SMAN 1 Gedong Tataan.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Upacara Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521967/ayo_sekolah/schools/mdoye0n1orbovmbwupmz.jpg',
          keterangan:
              'Pelaksanaan upacara bendera di lapangan utama SMAN 1 Gedong Tataan.',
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
      websiteResmi: 'https://smansapringsewu.sch.id',
      alamatPosko:
          'Posko PPDB SMAN 1 Pringsewu, Jl. Olahraga No. 1, Pringsewu Barat, Kec. Pringsewu, Kab. Pringsewu',
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496598/ayo_sekolah/schools/ny5rpqhvhtfixduzk8cf.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Panggung Utama & Lingkungan Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496598/ayo_sekolah/schools/ny5rpqhvhtfixduzk8cf.jpg',
          keterangan:
              'Area panggung utama dan dewan guru SMAN 1 Pringsewu (sumber resmi smansapringsewu.sch.id).',
        ),
        FacilityDocModel(
          nama: 'Lapangan Upacara & Kegiatan Siswa',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496600/ayo_sekolah/schools/whd5eafcgg4h4fropknz.jpg',
          keterangan:
              'Halaman terbuka dan pendopo kegiatan bersama siswa SMAN 1 Pringsewu.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Basket & Gedung Kelas',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525441/ayo_sekolah/facilities/n7egwq4hksjbhcnzjeo0.jpg',
          keterangan:
              'Lapangan basket terbuka di tengah kompleks gedung belajar dua lantai SMAN 1 Pringsewu.',
        ),
        FacilityDocModel(
          nama: 'Laboratorium Kimia',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525444/ayo_sekolah/facilities/ywfulng3fmwwte4iluuj.jpg',
          keterangan:
              'Ruang lab IPA dengan meja praktikum, proyektor, dan rak bahan kimia di SMAN 1 Pringsewu.',
        ),
        FacilityDocModel(
          nama: 'Perpustakaan Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525447/ayo_sekolah/facilities/xbzq64sxowfv1uzweody.jpg',
          keterangan:
              'Ruang perpustakaan ber-AC dengan rak koleksi buku dan meja baca siswa SMAN 1 Pringsewu.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521967/ayo_sekolah/schools/s7to2v3cfv7l1jpsrnz7.jpg',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gerbang Utama SMAN 1 Tanjung Raya',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521967/ayo_sekolah/schools/s7to2v3cfv7l1jpsrnz7.jpg',
          keterangan:
              'Gerbang masuk utama SMA Negeri 1 Tanjung Raya, Desa Brabasan, Mesuji (sumber resmi Sekolah Kita Kemendikdasmen, NPSN 10804196).',
        ),
        FacilityDocModel(
          nama: 'Papan Nama Resmi Sekolah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521967/ayo_sekolah/schools/hupgn0wczsessvkxlrq4.jpg',
          keterangan:
              'Papan identitas resmi SMA Negeri 1 Tanjung Raya, Kabupaten Mesuji.',
        ),
        FacilityDocModel(
          nama: 'Gedung Ruang Kelas',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796521967/ayo_sekolah/schools/fnfd1p0dbadkfzqxt58t.jpg',
          keterangan:
              'Deretan ruang kelas dan taman depan SMAN 1 Tanjung Raya.',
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
      fotoUtama:
          'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496603/ayo_sekolah/schools/f13r4sbusu72qgm8w9rf.png',
      isPhotoVerified: true,
      galeriFasilitas: <FacilityDocModel>[
        FacilityDocModel(
          nama: 'Gedung Utama SMAN 1 Pesisir Tengah',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496603/ayo_sekolah/schools/f13r4sbusu72qgm8w9rf.png',
          keterangan:
              'Fasad gedung utama berornamen Siger Lampung SMAN 1 Pesisir Tengah (sumber resmi smansasinga.sch.id).',
        ),
        FacilityDocModel(
          nama: 'Halaman & Kegiatan Seni Budaya',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796496605/ayo_sekolah/schools/zuspgevvnrvllteymgdr.jpg',
          keterangan:
              'Halaman tengah dan gedung kelas SMAN 1 Pesisir Tengah saat pentas seni daerah.',
        ),
        FacilityDocModel(
          nama: 'Lapangan Upacara & Gedung Depan',
          fotoUrl:
              'https://res.cloudinary.com/x4dvinpt/image/upload/v1796525450/ayo_sekolah/facilities/ck6ogv7enymlbtgq2xcz.jpg',
          keterangan:
              'Lapangan upacara dan futsal berkonblok di depan gedung utama dua lantai SMAN 1 Pesisir Tengah.',
        ),
      ],
    ),
  ];
}

/// Alias praktis daftar 24 sekolah negeri se-Provinsi Lampung.
const List<SchoolModel> lampungSchoolsData = LampungSchoolsData.schools;
