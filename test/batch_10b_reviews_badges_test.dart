import 'dart:io';

import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/constants/ppdb_constants.dart';
import 'package:ayo_sekolah/core/utils/user_level_helper.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/registration_draft_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/models/school_review_model.dart';
import 'package:ayo_sekolah/data/services/auth_service.dart';
import 'package:ayo_sekolah/data/services/firestore_service.dart';
import 'package:ayo_sekolah/data/services/location_service.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/review_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/logic/providers/school_provider.dart';
import 'package:ayo_sekolah/presentation/screens/profile_screen.dart';
import 'package:ayo_sekolah/presentation/screens/school_detail_screen.dart';
import 'package:ayo_sekolah/presentation/widgets/school_card.dart';
import 'package:ayo_sekolah/presentation/widgets/school_reviews_tab.dart';
import 'package:ayo_sekolah/presentation/widgets/user_level_badge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _DisabledLocationService extends LocationService {
  const _DisabledLocationService();

  @override
  Future<LocationResult> getCurrentLocation({
    Duration timeout = const Duration(seconds: 10),
  }) async {
    return const LocationResult(
      status: LocationStatus.serviceDisabled,
      pesan: 'GPS nonaktif pada pengujian.',
    );
  }
}

SchoolModel _buildTestSchool({String id = 'sch_test_10b'}) {
  return SchoolModel(
    idSchool: id,
    namaSekolah: 'SMAN 1 Bandar Lampung',
    jenjang: 'SMA',
    status: 'Negeri',
    akreditasi: 'A',
    kabupaten: 'Kota Bandar Lampung',
    kecamatan: 'Tanjung Karang Pusat',
    npsn: '10807020',
    latitude: -5.4201,
    longitude: 105.2615,
    kontakWa: '',
    kuota: const <String, int>{
      PpdbConstants.jalurZonasi: 150,
      PpdbConstants.jalurPrestasi: 90,
      PpdbConstants.jalurAfirmasi: 45,
      PpdbConstants.jalurMutasi: 15,
    },
    passingGrade: 88.5,
    fasilitas: const <String>['Perpustakaan', 'Lab Komputer', 'Lapangan Basket'],
    urlPortalPpdb: 'https://lampung.spmb.id',
    alamatPosko: 'Jl. Jenderal Sudirman No. 41, Bandar Lampung',
  );
}

Future<void> _setPhoneViewport(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('Batch 10B — UserLevelHelper (XP Otomatis & 4 Tingkat Lencana)', () {
    test('Akun Admin mendapat lencana khusus Operator Terverifikasi (Lv. 5)', () {
      final AppUserModel admin = AppUserModel(
        uid: 'admin_1',
        nama: 'Operator Lampung',
        email: 'operator@lampung.id',
        role: AppUserModel.roleAdmin,
        createdAt: DateTime(2026, 6, 1),
      );

      final UserLevelInfo info = calculateUserLevel(
        user: admin,
        bookmarkCount: 10,
        draftCount: 10,
        reviewCount: 10,
      );

      expect(info.level, 5);
      expect(info.title, 'Operator Terverifikasi');
      expect(info.isAdminBadge, isTrue);
      expect(info.nextLevelXp, isNull);
      expect(info.progress, 1.0);
    });

    test('Akun Tamu mendapat status Pengunjung Tamu (Lv. 0, 0 XP)', () {
      final AppUserModel guest = AppUserModel.guest(uid: 'guest_1');
      final UserLevelInfo info = calculateUserLevel(
        user: guest,
        bookmarkCount: 3,
        draftCount: 2,
        reviewCount: 1,
      );

      expect(info.level, 0);
      expect(info.title, 'Pengunjung Tamu');
      expect(info.xp, 0);
      expect(info.isAdminBadge, isFalse);
      expect(info.isGuestBadge, isTrue);
    });

    test('Kenaikan 4 level XP (Lv. 1 s.d. Lv. 4) serta batas maksimal draf & bookmark', () {
      final AppUserModel freshStudent = AppUserModel(
        uid: 'siswa_1',
        nama: 'Raka Pratama',
        email: 'raka@lampung.id',
        role: AppUserModel.roleSiswa,
        nilaiRapor: 88.0, // NISN masih kosong -> belum +30 XP
        createdAt: DateTime(2026, 6, 1),
      );

      // Lv. 1: 0–49 XP (4 bookmark = 40 XP)
      final UserLevelInfo lv1 = calculateUserLevel(
        user: freshStudent,
        bookmarkCount: 4,
        draftCount: 0,
        reviewCount: 0,
      );
      expect(lv1.xp, 40);
      expect(lv1.level, 1);
      expect(lv1.title, 'Penjelajah Baru');
      expect(lv1.nextLevelXp, 50);
      expect(lv1.progress, closeTo(0.8, 0.001));

      // Lv. 2: 50–119 XP (profil lengkap +30, rumah +20 = 50 XP)
      final AppUserModel completeStudent = freshStudent.copyWith(
        nisn: '0091234567',
        homeLat: -5.42,
        homeLng: 105.26,
        homeLabel: 'Kedaton',
      );
      final UserLevelInfo lv2 = calculateUserLevel(
        user: completeStudent,
        bookmarkCount: 0,
        draftCount: 0,
        reviewCount: 0,
      );
      expect(lv2.xp, 50);
      expect(lv2.level, 2);
      expect(lv2.title, 'Pencari Cermat');
      expect(lv2.nextLevelXp, 120);
      expect(lv2.progress, closeTo(0.0, 0.001));

      // Lv. 3: 120–219 XP (profil 30 + rumah 20 + 2 draf 50 + 1 ulasan 30 = 130 XP)
      final UserLevelInfo lv3 = calculateUserLevel(
        user: completeStudent,
        bookmarkCount: 0,
        draftCount: 2,
        reviewCount: 1,
      );
      expect(lv3.xp, 130);
      expect(lv3.level, 3);
      expect(lv3.title, 'Pejuang PPDB');
      expect(lv3.nextLevelXp, 220);
      expect(lv3.progress, closeTo(0.1, 0.001));

      // Lv. 4: 220+ XP + uji cap 4 draf (100 XP) & 5 bookmark (50 XP)
      // 30 (profil) + 20 (rumah) + 100 (cap 4 dari 7 draf) + 50 (cap 5 dari 9 bookmark) + 60 (2 ulasan) = 260 XP
      final UserLevelInfo lv4 = calculateUserLevel(
        user: completeStudent,
        bookmarkCount: 9,
        draftCount: 7,
        reviewCount: 2,
      );
      expect(lv4.xp, 260);
      expect(lv4.level, 4);
      expect(lv4.title, 'Kontributor Teladan');
      expect(lv4.nextLevelXp, isNull);
      expect(lv4.isMaxLevel, isTrue);
      expect(lv4.progress, 1.0);

      // Orang Tua mendapat +30 XP bila punya minimal 1 profil anak
      final AppUserModel parent = AppUserModel(
        uid: 'ortu_1',
        nama: 'Ibu Sari',
        email: 'sari@lampung.id',
        role: AppUserModel.roleOrangTua,
        children: const <ChildProfileModel>[
          ChildProfileModel(id: 'c1', nama: 'Dina'),
        ],
        createdAt: DateTime(2026, 6, 1),
      );
      final UserLevelInfo parentLv2 = calculateUserLevel(
        user: parent,
        bookmarkCount: 2, // +20 XP -> total 50 XP
        draftCount: 0,
        reviewCount: 0,
      );
      expect(parentLv2.xp, 50);
      expect(parentLv2.level, 2);
      expect(parentLv2.title, 'Pencari Cermat');
    });
  });

  group('Batch 10B — SchoolReviewModel, ReviewProvider, & firestore.rules', () {
    test('Tambah, edit tanpa duplikat, hapus ulasan, rata-rata & distribusi 5★–1★', () async {
      final FirestoreService firestore = FirestoreService(
        forceLocalFallback: true,
      );
      final ReviewProvider provider = ReviewProvider(
        firestoreService: firestore,
      );
      final DateTime baseTime = DateTime(2026, 12, 1, 9, 0);

      // Validasi komentar terlalu pendek (< 3 karakter)
      final SchoolReviewModel? invalidShort = await provider.submitReview(
        SchoolReviewModel(
          idReview: '',
          idSchool: 'sch_a',
          userId: 'u1',
          authorName: 'Andi',
          authorRole: AppUserModel.roleSiswa,
          reviewerStatus: SchoolReviewModel.statusCalonSiswa,
          rating: 5,
          komentar: 'Ok',
          createdAt: baseTime,
          updatedAt: baseTime,
        ),
      );
      expect(invalidShort, isNull);
      expect(provider.errorMessage, isNotNull);

      // Tambah 3 ulasan berbeda (5★, 5★, 2★ -> rata-rata 4.0)
      final SchoolReviewModel? r1 = await provider.submitReview(
        SchoolReviewModel(
          idReview: '',
          idSchool: 'sch_a',
          userId: 'u1',
          authorName: 'Andi',
          authorRole: AppUserModel.roleSiswa,
          reviewerStatus: SchoolReviewModel.statusCalonSiswa,
          authorLevel: 2,
          authorBadgeTitle: 'Pencari Cermat',
          rating: 5,
          komentar: 'Sekolahnya bersih, rapi, dan fasilitas lengkap.',
          createdAt: baseTime,
          updatedAt: baseTime,
        ),
      );
      expect(r1, isNotNull);
      expect(r1!.idReview, 'sch_a_u1');

      await provider.submitReview(
        SchoolReviewModel(
          idReview: SchoolReviewModel.buildReviewId('sch_a', 'u2'),
          idSchool: 'sch_a',
          userId: 'u2',
          authorName: 'Ibu Dewi',
          authorRole: AppUserModel.roleOrangTua,
          reviewerStatus: SchoolReviewModel.statusOrangTua,
          authorLevel: 3,
          authorBadgeTitle: 'Pejuang PPDB',
          rating: 5,
          komentar: 'Informasi posko PPDB sangat membantu orang tua.',
          createdAt: baseTime.add(const Duration(hours: 1)),
          updatedAt: baseTime.add(const Duration(hours: 1)),
        ),
      );
      await provider.submitReview(
        SchoolReviewModel(
          idReview: SchoolReviewModel.buildReviewId('sch_a', 'u3'),
          idSchool: 'sch_a',
          userId: 'u3',
          authorName: 'Budi',
          authorRole: AppUserModel.roleSiswa,
          reviewerStatus: SchoolReviewModel.statusSiswaAlumni,
          rating: 2,
          komentar: 'Parkiran cukup padat saat jam pulang sekolah.',
          createdAt: baseTime.add(const Duration(hours: 2)),
          updatedAt: baseTime.add(const Duration(hours: 2)),
        ),
      );

      // Tambah ulasan u1 di sekolah lain untuk cek userReviewCount
      await provider.submitReview(
        SchoolReviewModel(
          idReview: SchoolReviewModel.buildReviewId('sch_b', 'u1'),
          idSchool: 'sch_b',
          userId: 'u1',
          authorName: 'Andi',
          authorRole: AppUserModel.roleSiswa,
          reviewerStatus: SchoolReviewModel.statusCalonSiswa,
          rating: 4,
          komentar: 'Lokasi strategis dan akses transportasi mudah.',
          createdAt: baseTime.add(const Duration(hours: 3)),
          updatedAt: baseTime.add(const Duration(hours: 3)),
        ),
      );

      expect(provider.reviewCountForSchool('sch_a'), 3);
      expect(provider.averageRatingForSchool('sch_a'), closeTo(4.0, 0.001));
      expect(
        provider.ratingDistributionForSchool('sch_a'),
        equals(<int, int>{5: 2, 4: 0, 3: 0, 2: 1, 1: 0}),
      );
      expect(provider.userReviewCount('u1'), 2);
      expect(provider.reviewsForSchool('sch_a').first.userId, 'u3');

      // Edit ulasan u3 pada sch_a (2★ -> 4★), tetap 3 ulasan tanpa duplikat
      await provider.submitReview(
        provider.userReviewForSchool('sch_a', 'u3')!.copyWith(
              rating: 4,
              komentar: 'Sudah ada perbaikan area parkir, jauh lebih tertib.',
              updatedAt: baseTime.add(const Duration(hours: 4)),
            ),
      );
      expect(provider.reviewCountForSchool('sch_a'), 3);
      expect(
        provider.averageRatingForSchool('sch_a'),
        closeTo((5 + 5 + 4) / 3, 0.001),
      );
      expect(
        provider.ratingDistributionForSchool('sch_a'),
        equals(<int, int>{5: 2, 4: 1, 3: 0, 2: 0, 1: 0}),
      );

      // Muat ulang dari FirestoreService in-memory
      final ReviewProvider reloaded = ReviewProvider(firestoreService: firestore);
      await reloaded.loadReviews();
      expect(reloaded.reviewCountForSchool('sch_a'), 3);
      expect(reloaded.reviewCountForSchool('sch_b'), 1);

      // Hapus ulasan u1 pada sch_a
      final bool removed = await provider.deleteReview('sch_a_u1');
      expect(removed, isTrue);
      expect(provider.reviewCountForSchool('sch_a'), 2);
      expect(provider.userReviewCount('u1'), 1);
      expect(provider.averageRatingForSchool('sch_a'), closeTo(4.5, 0.001));
      expect(provider.userReviewForSchool('sch_a', 'u1'), isNull);

      // Uji round-trip fromMap / toMap
      final SchoolReviewModel roundTrip = SchoolReviewModel.fromMap(
        r1.toMap(),
      );
      expect(roundTrip, equals(r1));
      expect(
        formatRelativeReviewTime(
          baseTime,
          now: baseTime.add(const Duration(hours: 2)),
        ),
        '2 jam lalu',
      );
    });

    test('firestore.rules memuat aturan validasi koleksi school_reviews/{reviewId}', () {
      final String rules = File('firestore.rules').readAsStringSync();
      expect(rules, contains('match /school_reviews/{reviewId}'));
      expect(rules, contains('allow read: if true;'));
      expect(rules, contains('request.resource.data.rating is int'));
      expect(rules, contains('request.resource.data.rating >= 1'));
      expect(rules, contains('request.resource.data.rating <= 5'));
      expect(rules, contains('request.resource.data.komentar is string'));
      expect(rules, contains('request.resource.data.komentar.trim().size() >= 3'));
      expect(rules, contains('request.resource.data.komentar.trim().size() <= 500'));
      expect(
        rules,
        contains(
          'allow delete: if isAdmin() ||\n        (isRegisteredUser() && resource.data.userId == request.auth.uid);',
        ),
      );
    });
  });

  group('Batch 10B — UI Tab Ulasan SchoolDetailScreen & SchoolCard Badge', () {
    Future<ReviewProvider> pumpDetailScreen(
      WidgetTester tester, {
      required SchoolModel school,
      required AppUserModel user,
      List<SchoolReviewModel>? initialReviews,
      bool isOnline = true,
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      await _setPhoneViewport(tester);
      final FirestoreService firestore = FirestoreService(
        forceLocalFallback: true,
      );
      if (initialReviews != null) {
        for (final SchoolReviewModel review in initialReviews) {
          await firestore.saveReview(review);
        }
      }
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: user,
      );
      final ReviewProvider reviewProvider = ReviewProvider(
        firestoreService: firestore,
        initialReviews: initialReviews,
      );
      final SchoolProvider schoolProvider = SchoolProvider(
        firestoreService: firestore,
        locationService: const _DisabledLocationService(),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<ConnectivityProvider>(
              create: (_) => ConnectivityProvider(initialOnline: isOnline),
            ),
            ChangeNotifierProvider<AuthProvider>(
              create: (_) => AuthProvider(authService: authService),
            ),
            ChangeNotifierProvider<SchoolProvider>.value(value: schoolProvider),
            ChangeNotifierProvider<SandboxProvider>(
              create: (_) => SandboxProvider(
                firestoreService: firestore,
                initialUser: user,
              ),
            ),
            ChangeNotifierProvider<ReviewProvider>.value(value: reviewProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            home: SchoolDetailScreen(
              school: school,
              enableNetworkTiles: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return reviewProvider;
    }

    testWidgets(
      'Siswa dapat menulis ulasan, melihat daftar + lencana, edit, & hapus ulasan',
      (WidgetTester tester) async {
        final SchoolModel school = _buildTestSchool();
        final AppUserModel student = AppUserModel(
          uid: 'siswa_ui_1',
          nama: 'Nadia Putri',
          email: 'nadia@lampung.id',
          role: AppUserModel.roleSiswa,
          nisn: '0098887776',
          nilaiRapor: 90.0,
          homeLat: -5.42,
          homeLng: 105.26,
          homeLabel: 'Tanjung Karang',
          createdAt: DateTime(2026, 6, 1),
        );

        final ReviewProvider reviewProvider = await pumpDetailScreen(
          tester,
          school: school,
          user: student,
        );

        // 4 tab ringkas tampil tanpa terpotong
        expect(find.text('Ringkasan'), findsOneWidget);
        expect(find.text('Kuota'), findsOneWidget);
        expect(find.text('Fasilitas'), findsOneWidget);
        expect(find.text('Ulasan'), findsOneWidget);

        // Buka tab Ulasan
        await tester.tap(find.byKey(const Key('detail_tab_ulasan')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('detail_tab_content_ulasan')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('school_reviews_empty_state')),
          findsOneWidget,
        );
        expect(find.text('Tulis Ulasan'), findsOneWidget);

        // Ketuk Tulis Ulasan -> isi 4 bintang, status Siswa / Alumni, komentar
        final Finder writeBtn =
            find.byKey(const Key('school_review_write_button'));
        await tester.ensureVisible(writeBtn);
        await tester.pumpAndSettle();
        await tester.tap(writeBtn);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('school_review_form_sheet')), findsOneWidget);
        await tester.tap(find.byKey(const Key('review_form_star_4')));
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('review_status_chip_Siswa / Alumni')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('review_form_comment_field')),
          'Laboratorium lengkap, lingkungan nyaman, dan guru sangat responsif.',
        );
        final Finder submitBtn =
            find.byKey(const Key('review_form_submit_button'));
        await tester.ensureVisible(submitBtn);
        await tester.pumpAndSettle();
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        // Verifikasi ulasan tampil beserta lencana penulis (Lv. 2 • Pencari Cermat)
        expect(reviewProvider.reviewCountForSchool(school.idSchool), 1);
        expect(find.text('Edit Ulasan Saya'), findsOneWidget);
        expect(find.text('Nadia Putri'), findsOneWidget);
        expect(find.text('Siswa / Alumni'), findsOneWidget);
        expect(find.text('Lv. 2 • Pencari Cermat'), findsOneWidget);
        expect(find.byType(UserLevelBadge), findsOneWidget);
        expect(
          find.text(
            'Laboratorium lengkap, lingkungan nyaman, dan guru sangat responsif.',
          ),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('school_detail_header_rating_badge')),
          findsOneWidget,
        );

        // Hapus ulasan milik sendiri lewat dialog konfirmasi
        final String reviewId = SchoolReviewModel.buildReviewId(
          school.idSchool,
          student.uid,
        );
        final Finder deleteBtn =
            find.byKey(Key('review_delete_button_$reviewId'));
        await tester.ensureVisible(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('review_delete_confirm_dialog')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('review_delete_confirm_button')));
        await tester.pumpAndSettle();

        expect(reviewProvider.reviewCountForSchool(school.idSchool), 0);
        expect(
          find.byKey(const Key('school_reviews_empty_state')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Admin melihat tombol moderasi Hapus Ulasan pada ulasan pengguna lain dan dapat menghapusnya',
      (WidgetTester tester) async {
        final SchoolModel school = _buildTestSchool();
        final AppUserModel admin = AppUserModel(
          uid: 'admin_mod_1',
          nama: 'Admin Sekolah',
          email: 'admin@lampung.id',
          role: AppUserModel.roleAdmin,
          createdAt: DateTime(2026, 6, 1),
        );
        final SchoolReviewModel otherReview = SchoolReviewModel(
          idReview: '${school.idSchool}_other_u1',
          idSchool: school.idSchool,
          userId: 'other_u1',
          authorName: 'Pengulas Lain',
          authorRole: AppUserModel.roleOrangTua,
          reviewerStatus: SchoolReviewModel.statusOrangTua,
          authorLevel: 3,
          authorBadgeTitle: 'Pejuang PPDB',
          rating: 3,
          komentar: 'Perlu tambahan papan petunjuk di gerbang depan.',
          createdAt: DateTime.now().subtract(const Duration(hours: 3)),
          updatedAt: DateTime.now().subtract(const Duration(hours: 3)),
        );

        final ReviewProvider reviewProvider = await pumpDetailScreen(
          tester,
          school: school,
          user: admin,
          initialReviews: <SchoolReviewModel>[otherReview],
        );

        await tester.tap(find.byKey(const Key('detail_tab_ulasan')));
        await tester.pumpAndSettle();

        expect(find.text('Pengulas Lain'), findsOneWidget);
        expect(find.text('Lv. 3 • Pejuang PPDB'), findsOneWidget);
        expect(find.text('Hapus Ulasan'), findsOneWidget);

        final Finder modDeleteBtn = find.byKey(
          Key('review_admin_delete_button_${otherReview.idReview}'),
        );
        await tester.ensureVisible(modDeleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(modDeleteBtn);
        await tester.pumpAndSettle();

        expect(find.text('Hapus Ulasan (Moderasi)?'), findsOneWidget);
        await tester.tap(find.byKey(const Key('review_delete_confirm_button')));
        await tester.pumpAndSettle();

        expect(reviewProvider.reviewCountForSchool(school.idSchool), 0);
        expect(find.text('Pengulas Lain'), findsNothing);
      },
    );

    testWidgets(
      'Akun Tamu ditahan dengan dialog ramah saat menekan Tulis Ulasan',
      (WidgetTester tester) async {
        final SchoolModel school = _buildTestSchool();
        final AppUserModel guest = AppUserModel.guest(uid: 'guest_review_1');

        await pumpDetailScreen(
          tester,
          school: school,
          user: guest,
        );

        await tester.tap(find.byKey(const Key('detail_tab_ulasan')));
        await tester.pumpAndSettle();

        final Finder writeBtn =
            find.byKey(const Key('school_review_write_button'));
        await tester.ensureVisible(writeBtn);
        await tester.pumpAndSettle();
        await tester.tap(writeBtn);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('guest_auth_prompt_dialog')), findsOneWidget);
        expect(find.text('Masuk untuk Tulis Ulasan'), findsOneWidget);
      },
    );

    testWidgets(
      'Pengguna offline menerima showOfflineWarning saat menekan Tulis Ulasan',
      (WidgetTester tester) async {
        final SchoolModel school = _buildTestSchool();
        final AppUserModel student = AppUserModel(
          uid: 'siswa_offline_1',
          nama: 'Dito',
          email: 'dito@lampung.id',
          role: AppUserModel.roleSiswa,
          createdAt: DateTime(2026, 6, 1),
        );

        await pumpDetailScreen(
          tester,
          school: school,
          user: student,
          isOnline: false,
        );

        await tester.tap(find.byKey(const Key('detail_tab_ulasan')));
        await tester.pumpAndSettle();

        final Finder writeBtn =
            find.byKey(const Key('school_review_write_button'));
        await tester.ensureVisible(writeBtn);
        await tester.pumpAndSettle();
        await tester.tap(writeBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('offline_warning_snackbar')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'SchoolCard menampilkan pill rating mini bebas overflow pada 360dp jika ada ulasan',
      (WidgetTester tester) async {
        await _setPhoneViewport(tester);
        final SchoolModel school = _buildTestSchool();
        final FirestoreService firestore = FirestoreService(
          forceLocalFallback: true,
        );
        final ReviewProvider reviewProvider = ReviewProvider(
          firestoreService: firestore,
          initialReviews: <SchoolReviewModel>[
            SchoolReviewModel(
              idReview: '${school.idSchool}_u1',
              idSchool: school.idSchool,
              userId: 'u1',
              authorName: 'Ayu',
              authorRole: AppUserModel.roleSiswa,
              reviewerStatus: SchoolReviewModel.statusCalonSiswa,
              rating: 5,
              komentar: 'Sangat bagus dan tertib.',
              createdAt: DateTime(2026, 12, 1),
              updatedAt: DateTime(2026, 12, 1),
            ),
            SchoolReviewModel(
              idReview: '${school.idSchool}_u2',
              idSchool: school.idSchool,
              userId: 'u2',
              authorName: 'Bagas',
              authorRole: AppUserModel.roleOrangTua,
              reviewerStatus: SchoolReviewModel.statusOrangTua,
              rating: 4,
              komentar: 'Fasilitas memadai dan nyaman.',
              createdAt: DateTime(2026, 12, 2),
              updatedAt: DateTime(2026, 12, 2),
            ),
          ],
        );

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<SchoolProvider>(
                create: (_) => SchoolProvider(
                  firestoreService: firestore,
                  locationService: const _DisabledLocationService(),
                ),
              ),
              ChangeNotifierProvider<ReviewProvider>.value(
                value: reviewProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              home: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: <Widget>[
                    SchoolCard(
                      school: school,
                      jarakMeter: 650,
                      onTap: () {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(Key('school_card_rating_${school.idSchool}')),
          findsOneWidget,
        );
        expect(find.text('4.5'), findsOneWidget);
        expect(find.text('(2)'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Batch 10B — Kartu Lencana & Level Saya pada ProfileScreen (360×800)', () {
    Future<void> pumpProfile(
      WidgetTester tester, {
      required AppUserModel user,
      required ThemeMode themeMode,
      List<SchoolReviewModel>? reviews,
      List<RegistrationDraftModel>? drafts,
    }) async {
      await _setPhoneViewport(tester);
      final FirestoreService firestore = FirestoreService(
        forceLocalFallback: true,
      );
      if (drafts != null) {
        for (final RegistrationDraftModel d in drafts) {
          await firestore.createRegistrationDraft(d);
        }
      }
      final AuthService authService = AuthService(
        forceLocalFallback: true,
        initialLocalUser: user,
      );
      final SandboxProvider sandboxProvider = SandboxProvider(
        firestoreService: firestore,
        initialUser: user,
      );
      await sandboxProvider.loadDrafts();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>(
              create: (_) => AuthProvider(authService: authService),
            ),
            ChangeNotifierProvider<SchoolProvider>(
              create: (_) => SchoolProvider(
                firestoreService: firestore,
                locationService: const _DisabledLocationService(),
              ),
            ),
            ChangeNotifierProvider<SandboxProvider>.value(
              value: sandboxProvider,
            ),
            ChangeNotifierProvider<ReviewProvider>(
              create: (_) => ReviewProvider(
                firestoreService: firestore,
                initialReviews: reviews,
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            home: const ProfileScreen(enableNetworkTiles: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'Light Mode 360×800: Siswa melihat kartu Lencana & Level Saya, bingkai avatar, dan bottom sheet Cara Naik Level',
      (WidgetTester tester) async {
        final AppUserModel student = AppUserModel(
          uid: 'siswa_prof_1',
          nama: 'Fajar Ramadhan',
          email: 'fajar@lampung.id',
          role: AppUserModel.roleSiswa,
          nisn: '0095554443',
          nilaiRapor: 89.5,
          homeLat: -5.42,
          homeLng: 105.26,
          homeLabel: 'Rajabasa',
          bookmarks: const <String>['sch_sman1_bdl', 'sch_sman2_bdl'],
          createdAt: DateTime(2026, 6, 1),
        );

        await pumpProfile(
          tester,
          user: student,
          themeMode: ThemeMode.light,
          reviews: <SchoolReviewModel>[
            SchoolReviewModel(
              idReview: 'sch_sman1_bdl_siswa_prof_1',
              idSchool: 'sch_sman1_bdl',
              userId: 'siswa_prof_1',
              authorName: 'Fajar Ramadhan',
              authorRole: AppUserModel.roleSiswa,
              reviewerStatus: SchoolReviewModel.statusCalonSiswa,
              rating: 5,
              komentar: 'Sekolah favorit dengan prestasi bagus.',
              createdAt: DateTime(2026, 12, 1),
              updatedAt: DateTime(2026, 12, 1),
            ),
          ],
        );

        // 30 (profil) + 20 (rumah) + 20 (2 bookmark) + 30 (1 ulasan) = 100 XP (Lv. 2)
        expect(find.byKey(const Key('user_avatar_level_ring')), findsOneWidget);
        expect(find.byKey(const Key('profile_level_badge')), findsOneWidget);
        expect(
          find.byKey(const Key('profile_level_progress_card')),
          findsOneWidget,
        );
        expect(find.text('Lencana & Level Saya'), findsOneWidget);
        expect(find.text('100 / 120 XP'), findsOneWidget);
        expect(find.text('Lv. 2 • Pencari Cermat'), findsWidgets);

        // Buka bottom sheet Cara Naik Level
        await tester.tap(
          find.byKey(const Key('profile_how_to_level_up_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('level_guide_bottom_sheet')),
          findsOneWidget,
        );
        expect(find.text('Cara Naik Level & Lencana'), findsOneWidget);
        expect(find.text('Sumber XP Aktivitas'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Dark Mode 360×800: Orang Tua melihat progres Lv. 4 Kontributor Teladan tanpa overflow',
      (WidgetTester tester) async {
        final AppUserModel parent = AppUserModel(
          uid: 'ortu_prof_dark',
          nama: 'Ibu Kartika Sari',
          email: 'kartika@lampung.id',
          role: AppUserModel.roleOrangTua,
          homeLat: -5.42,
          homeLng: 105.26,
          homeLabel: 'Way Halim',
          bookmarks: const <String>['s1', 's2', 's3', 's4', 's5'],
          children: const <ChildProfileModel>[
            ChildProfileModel(id: 'c1', nama: 'Bima', nilaiRapor: 91.0),
          ],
          createdAt: DateTime(2026, 6, 1),
        );

        final List<RegistrationDraftModel> drafts = List<RegistrationDraftModel>.generate(
          4,
          (int i) => RegistrationDraftModel(
            idRegistrasi: 'd_$i',
            idSchool: 'sch_$i',
            namaSekolah: 'Sekolah $i',
            namaSiswa: 'Bima',
            nisn: '009111222$i',
            jalurPilihan: PpdbConstants.jalurZonasi,
            rataRataRapor: 91.0,
            jarakMeter: 500,
            statusSeleksi: 1,
            createdAt: DateTime(2026, 12, 1),
            userId: parent.uid,
          ),
        );

        final List<SchoolReviewModel> reviews = <SchoolReviewModel>[
          SchoolReviewModel(
            idReview: 'sch_1_${parent.uid}',
            idSchool: 'sch_1',
            userId: parent.uid,
            authorName: parent.nama,
            authorRole: parent.role,
            reviewerStatus: SchoolReviewModel.statusOrangTua,
            rating: 5,
            komentar: 'Sangat memuaskan untuk anak saya.',
            createdAt: DateTime(2026, 12, 1),
            updatedAt: DateTime(2026, 12, 1),
          ),
        ];

        await pumpProfile(
          tester,
          user: parent,
          themeMode: ThemeMode.dark,
          drafts: drafts,
          reviews: reviews,
        );

        // 30 (anak) + 20 (rumah) + 50 (5 bookmark) + 100 (4 draf) + 30 (1 ulasan) = 230 XP (Lv. 4)
        expect(
          find.byKey(const Key('profile_level_progress_card')),
          findsOneWidget,
        );
        expect(find.text('230 XP • Maksimal'), findsOneWidget);
        expect(find.text('Lv. 4 • Kontributor Teladan'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Admin menampilkan lencana Operator Terverifikasi & perisai avatar tanpa kartu progress XP',
      (WidgetTester tester) async {
        final AppUserModel admin = AppUserModel(
          uid: 'admin_prof_1',
          nama: 'Operator Provinsi',
          email: 'op@lampung.id',
          role: AppUserModel.roleAdmin,
          createdAt: DateTime(2026, 6, 1),
        );

        await pumpProfile(
          tester,
          user: admin,
          themeMode: ThemeMode.light,
        );

        expect(find.byKey(const Key('profile_level_badge')), findsOneWidget);
        expect(find.text('Operator Terverifikasi'), findsOneWidget);
        expect(find.byKey(const Key('user_avatar_level_ring')), findsOneWidget);
        expect(
          find.byKey(const Key('user_avatar_admin_shield')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('profile_level_progress_card')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
