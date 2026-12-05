import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/smart_pathway_advisor.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:flutter_test/flutter_test.dart';

SchoolModel _buildTestSchool({
  int kuotaZonasi = 150,
  int kuotaPrestasi = 90,
  int kuotaAfirmasi = 45,
  int kuotaMutasi = 15,
  double passingGrade = 86.0,
}) {
  return SchoolModel(
    idSchool: 'test_sman_1',
    namaSekolah: 'SMAN 1 Uji Kalibrasi',
    jenjang: 'SMA',
    status: 'Negeri',
    akreditasi: 'A',
    latitude: -5.4292,
    longitude: 105.2610,
    kontakWa: '',
    kuota: <String, int>{
      PpdbConstants.jalurZonasi: kuotaZonasi,
      PpdbConstants.jalurPrestasi: kuotaPrestasi,
      PpdbConstants.jalurAfirmasi: kuotaAfirmasi,
      PpdbConstants.jalurMutasi: kuotaMutasi,
    },
    passingGrade: passingGrade,
    fasilitas: const <String>['Perpustakaan', 'Lab IPA'],
    urlPortalPpdb: 'https://lampung.spmb.id',
    alamatPosko: 'Jl. Pendidikan No. 1, Bandar Lampung',
  );
}

void main() {
  group('SmartPathwayAdvisor — Kalibrasi Realistis Afirmasi & Mutasi', () {
    final SchoolModel standardSchool = _buildTestSchool();
    final SchoolModel largeQuotaSchool = _buildTestSchool(
      kuotaZonasi: 180,
      kuotaPrestasi: 120,
      kuotaAfirmasi: 100,
      kuotaMutasi: 35,
    );
    final SchoolModel smallQuotaSchool = _buildTestSchool(
      kuotaZonasi: 60,
      kuotaPrestasi: 28,
      kuotaAfirmasi: 10,
      kuotaMutasi: 4,
    );

    test('Afirmasi dan Mutasi bernilai 0% jika tidak memenuhi syarat', () {
      final RekomendasiJalurResult result = SmartPathwayAdvisor.evaluasi(
        sekolah: standardSchool,
        jarakMeter: 500,
        rataRataRapor: 85.0,
        memilikiDokumenAfirmasi: false,
        memilikiSuratMutasi: false,
      );

      final EvaluasiJalur afirmasi =
          result.getEvaluasi(PpdbConstants.jalurAfirmasi)!;
      final EvaluasiJalur mutasi =
          result.getEvaluasi(PpdbConstants.jalurMutasi)!;

      expect(afirmasi.memenuhiSyarat, isFalse);
      expect(afirmasi.skor, 0.0);
      expect(mutasi.memenuhiSyarat, isFalse);
      expect(mutasi.skor, 0.0);
    });

    test('Skor Afirmasi berada pada rentang terkalibrasi tiap zona jarak', () {
      double evalAfirmasi(double jarak, SchoolModel school) =>
          SmartPathwayAdvisor.evaluasi(
            sekolah: school,
            jarakMeter: jarak,
            rataRataRapor: 80.0,
            memilikiDokumenAfirmasi: true,
            memilikiSuratMutasi: false,
          ).getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;

      // <= 800 m: 78%–85%
      expect(evalAfirmasi(100, standardSchool), inInclusiveRange(78.0, 85.0));
      expect(evalAfirmasi(800, standardSchool), inInclusiveRange(78.0, 85.0));
      expect(evalAfirmasi(0, largeQuotaSchool), inInclusiveRange(78.0, 85.0));
      expect(evalAfirmasi(800, smallQuotaSchool), inInclusiveRange(78.0, 85.0));

      // 801–1.500 m: 68%–77%
      expect(evalAfirmasi(850, standardSchool), inInclusiveRange(68.0, 77.0));
      expect(evalAfirmasi(1500, standardSchool), inInclusiveRange(68.0, 77.0));

      // 1.501–3.000 m: 56%–67%
      expect(evalAfirmasi(1600, standardSchool), inInclusiveRange(56.0, 67.0));
      expect(evalAfirmasi(3000, standardSchool), inInclusiveRange(56.0, 67.0));

      // > 3.000 m: 45%–55% (±3% penyesuaian kuota => <= 58%)
      expect(evalAfirmasi(3500, standardSchool), inInclusiveRange(45.0, 55.0));
      expect(evalAfirmasi(8000, standardSchool), inInclusiveRange(45.0, 55.0));
      expect(evalAfirmasi(3001, largeQuotaSchool), lessThanOrEqualTo(58.0));
      expect(evalAfirmasi(12000, smallQuotaSchool), greaterThanOrEqualTo(42.0));
    });

    test('Skor Mutasi berada pada rentang konservatif tiap zona jarak', () {
      double evalMutasi(double jarak, SchoolModel school) =>
          SmartPathwayAdvisor.evaluasi(
            sekolah: school,
            jarakMeter: jarak,
            rataRataRapor: 80.0,
            memilikiDokumenAfirmasi: false,
            memilikiSuratMutasi: true,
          ).getEvaluasi(PpdbConstants.jalurMutasi)!.skor;

      // <= 800 m: 72%–80%
      expect(evalMutasi(100, standardSchool), inInclusiveRange(72.0, 80.0));
      expect(evalMutasi(800, standardSchool), inInclusiveRange(72.0, 80.0));
      expect(evalMutasi(0, largeQuotaSchool), inInclusiveRange(72.0, 80.0));
      expect(evalMutasi(800, smallQuotaSchool), inInclusiveRange(72.0, 80.0));

      // 801–1.500 m: 62%–71%
      expect(evalMutasi(850, standardSchool), inInclusiveRange(62.0, 71.0));
      expect(evalMutasi(1500, standardSchool), inInclusiveRange(62.0, 71.0));

      // 1.501–3.000 m: 50%–61%
      expect(evalMutasi(1600, standardSchool), inInclusiveRange(50.0, 61.0));
      expect(evalMutasi(3000, standardSchool), inInclusiveRange(50.0, 61.0));

      // > 3.000 m: 40%–49% (±3% penyesuaian kuota => <= 52%)
      expect(evalMutasi(3500, standardSchool), inInclusiveRange(40.0, 49.0));
      expect(evalMutasi(8000, standardSchool), inInclusiveRange(40.0, 49.0));
      expect(evalMutasi(3001, largeQuotaSchool), lessThanOrEqualTo(52.0));
      expect(evalMutasi(12000, smallQuotaSchool), greaterThanOrEqualTo(37.0));
    });

    test(
      'Pada jarak jauh (>3 km) skor Afirmasi <= 58% dan Mutasi <= 52%, '
      'jauh lebih rendah dari jarak dekat',
      () {
        for (final SchoolModel school in <SchoolModel>[
          standardSchool,
          largeQuotaSchool,
          smallQuotaSchool,
        ]) {
          final RekomendasiJalurResult dekat = SmartPathwayAdvisor.evaluasi(
            sekolah: school,
            jarakMeter: 400,
            rataRataRapor: 80.0,
            memilikiDokumenAfirmasi: true,
            memilikiSuratMutasi: true,
          );
          final RekomendasiJalurResult jauh = SmartPathwayAdvisor.evaluasi(
            sekolah: school,
            jarakMeter: 4500,
            rataRataRapor: 80.0,
            memilikiDokumenAfirmasi: true,
            memilikiSuratMutasi: true,
          );

          final double afDekat =
              dekat.getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;
          final double afJauh =
              jauh.getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;
          final double mutDekat =
              dekat.getEvaluasi(PpdbConstants.jalurMutasi)!.skor;
          final double mutJauh =
              jauh.getEvaluasi(PpdbConstants.jalurMutasi)!.skor;

          expect(afJauh, lessThanOrEqualTo(58.0));
          expect(mutJauh, lessThanOrEqualTo(52.0));
          expect(afDekat - afJauh, greaterThanOrEqualTo(20.0));
          expect(mutDekat - mutJauh, greaterThanOrEqualTo(20.0));
        }
      },
    );

    test(
      'Skor Mutasi selalu lebih ketat daripada Afirmasi pada jarak yang sama',
      () {
        final List<double> testDistances = <double>[
          0,
          400,
          800,
          801,
          1200,
          1500,
          1501,
          2200,
          3000,
          3001,
          5000,
          10000,
          25000,
        ];
        final SchoolModel skewedSchool = _buildTestSchool(
          kuotaAfirmasi: 8,
          kuotaMutasi: 30,
        );

        for (final SchoolModel school in <SchoolModel>[
          standardSchool,
          largeQuotaSchool,
          smallQuotaSchool,
          skewedSchool,
        ]) {
          for (final double jarak in testDistances) {
            final RekomendasiJalurResult result = SmartPathwayAdvisor.evaluasi(
              sekolah: school,
              jarakMeter: jarak,
              rataRataRapor: 75.0,
              memilikiDokumenAfirmasi: true,
              memilikiSuratMutasi: true,
            );
            final double skorAfirmasi =
                result.getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;
            final double skorMutasi =
                result.getEvaluasi(PpdbConstants.jalurMutasi)!.skor;

            expect(
              skorMutasi,
              lessThan(skorAfirmasi),
              reason: 'Mutasi ($skorMutasi) harus < Afirmasi ($skorAfirmasi) '
                  'pada jarak $jarak m (${school.kuota})',
            );
          }
        }
      },
    );

    test('Penyesuaian kuota memengaruhi skor Afirmasi & Mutasi secara wajar', () {
      final double afBesar = SmartPathwayAdvisor.evaluasi(
        sekolah: largeQuotaSchool,
        jarakMeter: 5000,
        rataRataRapor: 80.0,
        memilikiDokumenAfirmasi: true,
        memilikiSuratMutasi: false,
      ).getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;

      final double afKecil = SmartPathwayAdvisor.evaluasi(
        sekolah: smallQuotaSchool,
        jarakMeter: 5000,
        rataRataRapor: 80.0,
        memilikiDokumenAfirmasi: true,
        memilikiSuratMutasi: false,
      ).getEvaluasi(PpdbConstants.jalurAfirmasi)!.skor;

      final double mutBesar = SmartPathwayAdvisor.evaluasi(
        sekolah: largeQuotaSchool,
        jarakMeter: 5000,
        rataRataRapor: 80.0,
        memilikiDokumenAfirmasi: false,
        memilikiSuratMutasi: true,
      ).getEvaluasi(PpdbConstants.jalurMutasi)!.skor;

      final double mutKecil = SmartPathwayAdvisor.evaluasi(
        sekolah: smallQuotaSchool,
        jarakMeter: 5000,
        rataRataRapor: 80.0,
        memilikiDokumenAfirmasi: false,
        memilikiSuratMutasi: true,
      ).getEvaluasi(PpdbConstants.jalurMutasi)!.skor;

      expect(afBesar, greaterThan(afKecil));
      expect(afBesar - afKecil, lessThanOrEqualTo(6.0));
      expect(mutBesar, greaterThan(mutKecil));
      expect(mutBesar - mutKecil, lessThanOrEqualTo(6.0));
    });

    test('Alasan Afirmasi & Mutasi menjelaskan keterbatasan kuota dan jarak', () {
      final RekomendasiJalurResult result = SmartPathwayAdvisor.evaluasi(
        sekolah: standardSchool,
        jarakMeter: 4200,
        rataRataRapor: 80.0,
        memilikiDokumenAfirmasi: true,
        memilikiSuratMutasi: true,
      );

      final String alasanAfirmasi =
          result.getEvaluasi(PpdbConstants.jalurAfirmasi)!.alasan.toLowerCase();
      final String alasanMutasi =
          result.getEvaluasi(PpdbConstants.jalurMutasi)!.alasan.toLowerCase();

      expect(alasanAfirmasi, contains('terbatas'));
      expect(alasanAfirmasi, contains('jarak'));
      expect(alasanMutasi, contains('sangat terbatas'));
      expect(alasanMutasi, contains('surat tugas'));
    });
  });
}
