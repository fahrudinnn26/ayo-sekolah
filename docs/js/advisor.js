/**
 * Porting 1:1 rumus jarak geografis Haversine & Smart Pathway Advisor 4 jalur PPDB
 * dari aplikasi Android Flutter v2.3.1:
 * - `lib/core/constants/ppdb_constants.dart`
 * - `lib/core/utils/haversine_calculator.dart`
 * - `lib/core/utils/smart_pathway_advisor.dart`
 *
 * Seluruh ambang jarak (800 m & 1.500 m), bobot skor Zonasi/Prestasi/Afirmasi/Mutasi,
 * penyesuaian kuota, dan aturan konservatif Mutasi < Afirmasi dipertahankan identik.
 */

export const EARTH_RADIUS_METERS = 6371000.0;

export const ZONASI_LIMITS = Object.freeze({
  sangatAmanMeter: 800.0,
  waspadaBawahMeter: 801.0,
  waspadaMeter: 1500.0,
});

export const JALUR_PPDB = Object.freeze({
  zonasi: 'Zonasi',
  prestasi: 'Prestasi',
  afirmasi: 'Afirmasi',
  mutasi: 'Mutasi',
});

/** Koordinat bawaan saat titik rumah belum dipilih (identik `PpdbConstants.defaultKecamatanFallback`). */
export const DEFAULT_HOME_FALLBACK = Object.freeze({
  lat: -5.4150,
  lng: 105.2570,
  label: 'Tanjung Karang Pusat (acuan bawaan)',
});

export const STATUS_ZONASI = Object.freeze({
  sangatAman: Object.freeze({
    key: 'sangatAman',
    label: 'Sangat Dekat',
    rangeLabel: '≤ 800 m',
    tone: 'safe',
  }),
  waspada: Object.freeze({
    key: 'waspada',
    label: 'Cukup Dekat',
    rangeLabel: '801–1.500 m',
    tone: 'warn',
  }),
  berisiko: Object.freeze({
    key: 'berisiko',
    label: 'Jarak Jauh',
    rangeLabel: '> 1.500 m',
    tone: 'risk',
  }),
});

export const TINGKAT_PELUANG = Object.freeze({
  tinggi: Object.freeze({ key: 'tinggi', label: 'Tinggi', tone: 'safe' }),
  sedang: Object.freeze({ key: 'sedang', label: 'Sedang', tone: 'warn' }),
  rendah: Object.freeze({ key: 'rendah', label: 'Rendah', tone: 'risk' }),
});

function clamp(value, min, max) {
  return Math.min(max, Math.max(min, value));
}

function derajatKeRadian(derajat) {
  return derajat * (Math.PI / 180.0);
}

/**
 * Menghitung jarak garis lurus akurat (dalam meter) antara dua koordinat GPS
 * menggunakan rumus Haversine (`HaversineCalculator.hitungJarakMeter`).
 */
export function hitungJarakMeter(startLat, startLng, endLat, endLng) {
  const lat1 = Number(startLat);
  const lng1 = Number(startLng);
  const lat2 = Number(endLat);
  const lng2 = Number(endLng);
  if (![lat1, lng1, lat2, lng2].every(Number.isFinite)) return 0.0;

  const dLat = derajatKeRadian(lat2 - lat1);
  const dLng = derajatKeRadian(lng2 - lng1);

  const lat1Rad = derajatKeRadian(lat1);
  const lat2Rad = derajatKeRadian(lat2);

  const sinHalfLat = Math.sin(dLat / 2.0);
  const sinHalfLng = Math.sin(dLng / 2.0);

  const a =
    sinHalfLat * sinHalfLat +
    Math.cos(lat1Rad) * Math.cos(lat2Rad) * sinHalfLng * sinHalfLng;
  const clampedA = clamp(a, 0.0, 1.0);
  const c = 2.0 * Math.atan2(Math.sqrt(clampedA), Math.sqrt(1.0 - clampedA));

  return EARTH_RADIUS_METERS * c;
}

/** Menghitung jarak (dalam kilometer) antara dua koordinat GPS. */
export function hitungJarakKilometer(startLat, startLng, endLat, endLng) {
  return hitungJarakMeter(startLat, startLng, endLat, endLng) / 1000.0;
}

/**
 * Menentukan kategori status zonasi berdasarkan jarak (meter):
 * - `<= 800` m -> `Sangat Dekat`
 * - `801–1.500` m -> `Cukup Dekat`
 * - `> 1.500` m -> `Jarak Jauh`
 */
export function evaluasiStatusZonasi(jarakMeter) {
  const safeJarak = Number.isFinite(jarakMeter) ? Math.max(0.0, jarakMeter) : 0.0;
  if (safeJarak <= ZONASI_LIMITS.sangatAmanMeter) {
    return STATUS_ZONASI.sangatAman;
  }
  if (safeJarak <= ZONASI_LIMITS.waspadaMeter) {
    return STATUS_ZONASI.waspada;
  }
  return STATUS_ZONASI.berisiko;
}

/** Memformat jarak (`< 1000 m` dalam meter, `>= 1000 m` dalam km berdesimal koma). */
export function formatJarak(jarakMeter) {
  const sanitized = Number.isFinite(jarakMeter) && jarakMeter > 0 ? jarakMeter : 0.0;
  if (sanitized < 1000.0) {
    return `${Math.round(sanitized)} m`;
  }
  const kmText = (sanitized / 1000.0).toFixed(2).replace('.', ',');
  return `${kmText} km`;
}

/** Mengonversi nilai skor (0–100) menjadi kategori tingkat peluang. */
export function tingkatPeluangFromSkor(skor) {
  if (skor >= 75.0) return TINGKAT_PELUANG.tinggi;
  if (skor >= 45.0) return TINGKAT_PELUANG.sedang;
  return TINGKAT_PELUANG.rendah;
}

function getKuota(sekolah, jalur) {
  if (!sekolah || !sekolah.kuota || typeof sekolah.kuota !== 'object') return 0;
  const val = Number(sekolah.kuota[jalur]);
  return Number.isFinite(val) && val > 0 ? Math.trunc(val) : 0;
}

function getTotalKuota(sekolah) {
  if (!sekolah) return 0;
  if (Number.isFinite(sekolah.totalKuota) && sekolah.totalKuota >= 0) {
    return Math.trunc(sekolah.totalKuota);
  }
  if (!sekolah.kuota || typeof sekolah.kuota !== 'object') return 0;
  return Object.values(sekolah.kuota).reduce(
    (sum, v) => sum + (Number.isFinite(Number(v)) ? Math.max(0, Math.trunc(Number(v))) : 0),
    0,
  );
}

function evaluasiZonasi({ sekolah, jarakMeter, statusZonasi }) {
  const kuota = getKuota(sekolah, JALUR_PPDB.zonasi);
  const totalKuota = getTotalKuota(sekolah);
  const jarakText = formatJarak(jarakMeter);

  if (kuota <= 0) {
    return {
      jalur: JALUR_PPDB.zonasi,
      skor: 0.0,
      tingkatPeluang: TINGKAT_PELUANG.rendah,
      memenuhiSyarat: false,
      kuotaJalur: 0,
      alasan: `${sekolah.namaSekolah} tidak membuka kuota jalur Zonasi.`,
    };
  }

  const rasioKuota = totalKuota > 0 ? kuota / totalKuota : 0.0;
  const bonusKuota = rasioKuota >= 0.45 ? 2.0 : 0.0;

  let skor;
  let alasan;

  if (statusZonasi.key === STATUS_ZONASI.sangatAman.key) {
    const rasioDalamZona = jarakMeter / ZONASI_LIMITS.sangatAmanMeter;
    skor = clamp(98.0 - rasioDalamZona * 13.0 + bonusKuota, 80.0, 100.0);
    alasan = `Jarak rumah (${jarakText}) termasuk Sangat Dekat (<= 800 m) dengan kuota Zonasi ${kuota} kursi.`;
  } else if (statusZonasi.key === STATUS_ZONASI.waspada.key) {
    const rentangWaspada = ZONASI_LIMITS.waspadaMeter - ZONASI_LIMITS.sangatAmanMeter;
    const progres = (jarakMeter - ZONASI_LIMITS.sangatAmanMeter) / rentangWaspada;
    skor = clamp(72.0 - progres * 22.0 + bonusKuota, 48.0, 74.0);
    alasan = `Jarak rumah (${jarakText}) termasuk Cukup Dekat (801–1.500 m); peluang masih terbuka dengan kuota Zonasi ${kuota} kursi.`;
  } else {
    const kelebihanMeter = jarakMeter - ZONASI_LIMITS.waspadaMeter;
    skor = Math.max(10.0, 40.0 - (kelebihanMeter / 2000.0) * 30.0);
    alasan = `Jarak rumah (${jarakText}) lebih dari 1.500 m (Jarak Jauh), sehingga persaingan jalur Zonasi cukup ketat.`;
  }

  return {
    jalur: JALUR_PPDB.zonasi,
    skor,
    tingkatPeluang: tingkatPeluangFromSkor(skor),
    memenuhiSyarat: true,
    kuotaJalur: kuota,
    alasan,
  };
}

function evaluasiPrestasi({ sekolah, rataRataRapor }) {
  const kuota = getKuota(sekolah, JALUR_PPDB.prestasi);

  if (kuota <= 0) {
    return {
      jalur: JALUR_PPDB.prestasi,
      skor: 0.0,
      tingkatPeluang: TINGKAT_PELUANG.rendah,
      memenuhiSyarat: false,
      kuotaJalur: 0,
      alasan: `Jenjang ${sekolah.jenjang} di ${sekolah.namaSekolah} tidak membuka jalur Prestasi.`,
    };
  }

  const rawPassing = Number(sekolah.passingGrade);
  const acuanPassingGrade = Number.isFinite(rawPassing) && rawPassing > 0 ? rawPassing : 75.0;
  const selisih = rataRataRapor - acuanPassingGrade;
  const raporText = rataRataRapor.toFixed(1);
  const passingText = acuanPassingGrade.toFixed(1);

  let skor;
  let alasan;

  if (selisih >= 3.0) {
    skor = clamp(88.0 + Math.min(selisih - 3.0, 10.0), 88.0, 98.0);
    alasan = `Rata-rata rapor (${raporText}) melampaui passing grade sekolah (${passingText}) sebesar +${selisih.toFixed(1)} poin dengan kuota Prestasi ${kuota} kursi.`;
  } else if (selisih >= 0.0) {
    skor = clamp(76.0 + (selisih / 3.0) * 11.0, 76.0, 87.0);
    alasan = `Rata-rata rapor (${raporText}) memenuhi passing grade sekolah (${passingText}) dengan kuota Prestasi ${kuota} kursi.`;
  } else if (selisih >= -3.0) {
    skor = clamp(71.0 + (selisih / 3.0) * 23.0, 48.0, 71.0);
    alasan = `Rata-rata rapor (${raporText}) sedikit di bawah passing grade (${passingText}); masih ada peluang namun perlu bersiap.`;
  } else {
    skor = Math.max(12.0, 42.0 + (selisih + 3.0) * 4.0);
    alasan = `Rata-rata rapor (${raporText}) masih terpaut di bawah passing grade sekolah (${passingText}).`;
  }

  return {
    jalur: JALUR_PPDB.prestasi,
    skor,
    tingkatPeluang: tingkatPeluangFromSkor(skor),
    memenuhiSyarat: true,
    kuotaJalur: kuota,
    alasan,
  };
}

function penyesuaianKuotaAfirmasi(kuota, totalKuota) {
  const faktorKursi = clamp((kuota - 45) / 20.0, -2.0, 2.0);
  const rasio = totalKuota > 0 ? kuota / totalKuota : 0.15;
  const faktorRasio = clamp((rasio - 0.15) / 0.05, -1.0, 1.0);
  return clamp(faktorKursi + faktorRasio, -3.0, 3.0);
}

function penyesuaianKuotaMutasi(kuota, totalKuota) {
  const faktorKursi = clamp((kuota - 15) / 7.5, -2.0, 2.0);
  const rasio = totalKuota > 0 ? kuota / totalKuota : 0.05;
  const faktorRasio = clamp((rasio - 0.05) / 0.025, -1.0, 1.0);
  return clamp(faktorKursi + faktorRasio, -3.0, 3.0);
}

function hitungSkorAfirmasi({ jarakMeter, kuota, totalKuota }) {
  const penyesuaian = penyesuaianKuotaAfirmasi(kuota, totalKuota);

  if (jarakMeter <= ZONASI_LIMITS.sangatAmanMeter) {
    const progres = jarakMeter / ZONASI_LIMITS.sangatAmanMeter;
    const basis = 84.0 - progres * 5.0; // 79%–84%
    return clamp(basis + penyesuaian, 78.0, 85.0);
  }

  if (jarakMeter <= ZONASI_LIMITS.waspadaMeter) {
    const rentang = ZONASI_LIMITS.waspadaMeter - ZONASI_LIMITS.sangatAmanMeter;
    const progres = (jarakMeter - ZONASI_LIMITS.sangatAmanMeter) / rentang;
    const basis = 76.0 - progres * 7.0; // 69%–76%
    return clamp(basis + penyesuaian, 68.0, 77.0);
  }

  if (jarakMeter <= 3000.0) {
    const progres =
      (jarakMeter - ZONASI_LIMITS.waspadaMeter) / (3000.0 - ZONASI_LIMITS.waspadaMeter);
    const basis = 66.0 - progres * 9.0; // 57%–66%
    return clamp(basis + penyesuaian, 56.0, 67.0);
  }

  const progresJauh = Math.min(1.0, (jarakMeter - 3000.0) / 7000.0);
  const basisJauh = 55.0 - progresJauh * 10.0; // 45%–55%
  return clamp(basisJauh + penyesuaian, 42.0, 58.0);
}

function evaluasiAfirmasi({ sekolah, jarakMeter, memilikiDokumenAfirmasi }) {
  const kuota = getKuota(sekolah, JALUR_PPDB.afirmasi);
  const totalKuota = getTotalKuota(sekolah);

  if (kuota <= 0) {
    return {
      jalur: JALUR_PPDB.afirmasi,
      skor: 0.0,
      tingkatPeluang: TINGKAT_PELUANG.rendah,
      memenuhiSyarat: false,
      kuotaJalur: 0,
      alasan: `${sekolah.namaSekolah} tidak membuka kuota jalur Afirmasi.`,
    };
  }

  if (!memilikiDokumenAfirmasi) {
    return {
      jalur: JALUR_PPDB.afirmasi,
      skor: 0.0,
      tingkatPeluang: TINGKAT_PELUANG.rendah,
      memenuhiSyarat: false,
      kuotaJalur: kuota,
      alasan: 'Perlu kartu bantuan resmi yang masih aktif (KIP/PKH/DTKS).',
    };
  }

  const jarakText = formatJarak(jarakMeter);
  const skor = hitungSkorAfirmasi({ jarakMeter, kuota, totalKuota });
  const proporsiText = totalKuota > 0 ? `${Math.round((kuota / totalKuota) * 100)}%` : '~15%';

  const alasan =
    `Syarat khusus KIP/PKH/DTKS terpenuhi (jarak ${jarakText}), tetapi karena kuota kursi terbatas ` +
    `(${kuota} kursi / ~${proporsiText}), jarak rumah tetap menjadi pembanding jika pendaftar melebihi kuota.`;

  return {
    jalur: JALUR_PPDB.afirmasi,
    skor,
    tingkatPeluang: tingkatPeluangFromSkor(skor),
    memenuhiSyarat: true,
    kuotaJalur: kuota,
    alasan,
  };
}

function evaluasiMutasi({ sekolah, jarakMeter, memilikiSuratMutasi }) {
  const kuota = getKuota(sekolah, JALUR_PPDB.mutasi);
  const totalKuota = getTotalKuota(sekolah);

  if (kuota <= 0) {
    return {
      jalur: JALUR_PPDB.mutasi,
      skor: 0.0,
      tingkatPeluang: TINGKAT_PELUANG.rendah,
      memenuhiSyarat: false,
      kuotaJalur: 0,
      alasan: `${sekolah.namaSekolah} tidak membuka kuota jalur Mutasi.`,
    };
  }

  if (!memilikiSuratMutasi) {
    return {
      jalur: JALUR_PPDB.mutasi,
      skor: 0.0,
      tingkatPeluang: TINGKAT_PELUANG.rendah,
      memenuhiSyarat: false,
      kuotaJalur: kuota,
      alasan: 'Perlu surat pindah tugas resmi orang tua/wali.',
    };
  }

  const jarakText = formatJarak(jarakMeter);
  const penyesuaian = penyesuaianKuotaMutasi(kuota, totalKuota);

  let skor;
  if (jarakMeter <= ZONASI_LIMITS.sangatAmanMeter) {
    const progres = jarakMeter / ZONASI_LIMITS.sangatAmanMeter;
    const basis = 79.0 - progres * 6.0; // 73%–79%
    skor = clamp(basis + penyesuaian, 72.0, 80.0);
  } else if (jarakMeter <= ZONASI_LIMITS.waspadaMeter) {
    const rentang = ZONASI_LIMITS.waspadaMeter - ZONASI_LIMITS.sangatAmanMeter;
    const progres = (jarakMeter - ZONASI_LIMITS.sangatAmanMeter) / rentang;
    const basis = 70.0 - progres * 7.0; // 63%–70%
    skor = clamp(basis + penyesuaian, 62.0, 71.0);
  } else if (jarakMeter <= 3000.0) {
    const progres =
      (jarakMeter - ZONASI_LIMITS.waspadaMeter) / (3000.0 - ZONASI_LIMITS.waspadaMeter);
    const basis = 60.0 - progres * 9.0; // 51%–60%
    skor = clamp(basis + penyesuaian, 50.0, 61.0);
  } else {
    const progresJauh = Math.min(1.0, (jarakMeter - 3000.0) / 7000.0);
    const basisJauh = 49.0 - progresJauh * 9.0; // 40%–49%
    skor = clamp(basisJauh + penyesuaian, 37.0, 52.0);
  }

  // Pastikan skor Mutasi (~5%) selalu lebih konservatif dibanding Afirmasi (~15%)
  const kuotaAfirmasi = getKuota(sekolah, JALUR_PPDB.afirmasi);
  if (kuotaAfirmasi > 0) {
    const skorAfirmasiAcuan = hitungSkorAfirmasi({
      jarakMeter,
      kuota: kuotaAfirmasi,
      totalKuota,
    });
    if (skor >= skorAfirmasiAcuan) {
      skor = Math.max(37.0, skorAfirmasiAcuan - 2.0);
    }
  }

  const proporsiText = totalKuota > 0 ? `${Math.round((kuota / totalKuota) * 100)}%` : '~5%';
  const alasan =
    `Memenuhi syarat pindah tugas (jarak ${jarakText}), namun kursi Mutasi sangat terbatas ` +
    `(${kuota} kursi / ~${proporsiText}) sehingga jarak & prioritas surat tugas menentukan jika pendaftar penuh.`;

  return {
    jalur: JALUR_PPDB.mutasi,
    skor,
    tingkatPeluang: tingkatPeluangFromSkor(skor),
    memenuhiSyarat: true,
    kuotaJalur: kuota,
    alasan,
  };
}

function bangunAlasanUtama({ sekolah, terbaik }) {
  if (!terbaik.memenuhiSyarat) {
    return `Belum ada jalur yang syaratnya terpenuhi di ${sekolah.namaSekolah}. Cek lagi berkas atau pilih sekolah lain yang lebih dekat.`;
  }
  return `Jalur ${terbaik.jalur} paling cocok dengan skor kecocokan ${terbaik.tingkatPeluang.label}. ${terbaik.alasan}`;
}

/**
 * Mengevaluasi peluang 4 jalur PPDB untuk `sekolah` secara identik dengan
 * `SmartPathwayAdvisor.evaluasi` di aplikasi Android v2.3.1.
 */
export function evaluasiPeluang4Jalur({
  sekolah,
  jarakMeter,
  rataRataRapor,
  memilikiDokumenAfirmasi = false,
  memilikiSuratMutasi = false,
}) {
  const safeJarak = Number.isFinite(jarakMeter) && jarakMeter > 0 ? jarakMeter : 0.0;
  const safeRapor = clamp(Number.isFinite(rataRataRapor) ? rataRataRapor : 0.0, 0.0, 100.0);
  const statusZonasi = evaluasiStatusZonasi(safeJarak);

  const evaluasiSemuaJalur = [
    evaluasiZonasi({ sekolah, jarakMeter: safeJarak, statusZonasi }),
    evaluasiPrestasi({ sekolah, rataRataRapor: safeRapor }),
    evaluasiAfirmasi({
      sekolah,
      jarakMeter: safeJarak,
      memilikiDokumenAfirmasi: Boolean(memilikiDokumenAfirmasi),
    }),
    evaluasiMutasi({
      sekolah,
      jarakMeter: safeJarak,
      memilikiSuratMutasi: Boolean(memilikiSuratMutasi),
    }),
  ];

  evaluasiSemuaJalur.sort((a, b) => {
    if (a.memenuhiSyarat !== b.memenuhiSyarat) {
      return a.memenuhiSyarat ? -1 : 1;
    }
    if (b.skor !== a.skor) {
      return b.skor - a.skor;
    }
    return b.kuotaJalur - a.kuotaJalur;
  });

  const terbaik = evaluasiSemuaJalur[0];

  return {
    jalurTerbaik: terbaik.jalur,
    skorTerbaik: terbaik.skor,
    tingkatPeluang: terbaik.tingkatPeluang,
    alasan: bangunAlasanUtama({ sekolah, terbaik }),
    rincianJalur: Object.freeze(evaluasiSemuaJalur),
    jarakMeter: safeJarak,
    statusZonasi,
    isNonNilai:
      String(sekolah?.jenjang || '').toUpperCase() === 'SD' ||
      getKuota(sekolah, JALUR_PPDB.prestasi) <= 0,
  };
}
