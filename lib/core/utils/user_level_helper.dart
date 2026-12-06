import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:material_ui/material_ui.dart';

/// Ringkasan informasi level, XP, progres, dan gaya visual lencana avatar
/// pengguna **Ayo Sekolah**.
class UserLevelInfo {
  const UserLevelInfo({
    required this.level,
    required this.title,
    required this.xp,
    required this.nextLevelXp,
    required this.progress,
    required this.primaryColor,
    required this.secondaryColor,
    required this.icon,
    this.isAdminBadge = false,
    this.currentLevelMinXp = 0,
    this.nextLevelTitle,
  });

  /// Tingkat level (`0` Tamu, `1`–`4` pendaftar terdaftar, `5` Admin).
  final int level;

  /// Nama lencana yang ramah dibaca pengguna.
  final String title;

  /// Total XP aktivitas nyata pengguna.
  final int xp;

  /// Ambang XP untuk mencapai level berikutnya (`null` jika level maksimal,
  /// Admin, atau Tamu).
  final int? nextLevelXp;

  /// Batas bawah XP pada level aktif saat ini.
  final int currentLevelMinXp;

  /// Nama level berikutnya (jika ada).
  final String? nextLevelTitle;

  /// Nilai progres menuju level berikutnya dalam rentang `0.0` hingga `1.0`.
  final double progress;

  /// Warna utama lencana & cincin avatar.
  final Color primaryColor;

  /// Warna sekunder gradasi lencana & cincin avatar.
  final Color secondaryColor;

  /// Ikon tematik untuk lencana.
  final IconData icon;

  /// Bernilai `true` untuk lencana khusus **Operator Terverifikasi** (Admin).
  final bool isAdminBadge;

  /// Bernilai `true` apabila merupakan status pengunjung tamu.
  bool get isGuestBadge => !isAdminBadge && level <= 0;

  /// Bernilai `true` apabila akun pendaftar telah mencapai level maksimal (Lv. 4).
  bool get isMaxLevel => !isAdminBadge && level >= UserLevelHelper.maxUserLevel;

  /// Sisa XP yang dibutuhkan menuju level berikutnya (`0` jika sudah maksimal).
  int get xpToNextLevel {
    if (nextLevelXp == null) return 0;
    final int remaining = nextLevelXp! - xp;
    return remaining > 0 ? remaining : 0;
  }

  /// Pasangan warna gradasi siap pakai untuk cincin avatar atau badge.
  List<Color> get gradientColors => <Color>[primaryColor, secondaryColor];

  /// Label lengkap (mis. `'Lv. 2 • Pencari Cermat'` atau `'Operator Terverifikasi'`).
  String get fullLabel {
    if (isAdminBadge || isGuestBadge) return title;
    return 'Lv. $level • $title';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserLevelInfo &&
        other.level == level &&
        other.title == title &&
        other.xp == xp &&
        other.nextLevelXp == nextLevelXp &&
        other.currentLevelMinXp == currentLevelMinXp &&
        other.nextLevelTitle == nextLevelTitle &&
        other.progress == progress &&
        other.primaryColor == primaryColor &&
        other.secondaryColor == secondaryColor &&
        other.icon == icon &&
        other.isAdminBadge == isAdminBadge;
  }

  @override
  int get hashCode => Object.hash(
        level,
        title,
        xp,
        nextLevelXp,
        currentLevelMinXp,
        nextLevelTitle,
        progress,
        primaryColor,
        secondaryColor,
        icon,
        isAdminBadge,
      );

  @override
  String toString() {
    return 'UserLevelInfo(level: $level, title: $title, xp: $xp, '
        'nextLevelXp: $nextLevelXp, progress: ${progress.toStringAsFixed(2)}, '
        'isAdminBadge: $isAdminBadge)';
  }
}

/// Rincian sumber XP aktivitas nyata untuk satu akun pendaftar.
class UserXpBreakdown {
  const UserXpBreakdown({
    required this.profileCompleted,
    required this.profileXp,
    required this.homeLocationSaved,
    required this.homeLocationXp,
    required this.reviewCount,
    required this.reviewXp,
    required this.countedDrafts,
    required this.draftXp,
    required this.countedBookmarks,
    required this.bookmarkXp,
  });

  final bool profileCompleted;
  final int profileXp;
  final bool homeLocationSaved;
  final int homeLocationXp;
  final int reviewCount;
  final int reviewXp;
  final int countedDrafts;
  final int draftXp;
  final int countedBookmarks;
  final int bookmarkXp;

  int get totalXp =>
      profileXp + homeLocationXp + reviewXp + draftXp + bookmarkXp;
}

/// Definisi satu tingkatan lencana pendaftar untuk tampilan panduan level.
class UserLevelTierSpec {
  const UserLevelTierSpec({
    required this.level,
    required this.title,
    required this.minXp,
    required this.maxXp,
    required this.primaryColor,
    required this.secondaryColor,
    required this.icon,
    required this.description,
  });

  final int level;
  final String title;
  final int minXp;
  final int? maxXp;
  final Color primaryColor;
  final Color secondaryColor;
  final IconData icon;
  final String description;

  String get xpRangeLabel => maxXp != null ? '$minXp – $maxXp XP' : '$minXp+ XP';

  UserLevelInfo toPreviewInfo() {
    return UserLevelInfo(
      level: level,
      title: title,
      xp: minXp,
      currentLevelMinXp: minXp,
      nextLevelXp: maxXp != null ? maxXp! + 1 : null,
      progress: 1.0,
      primaryColor: primaryColor,
      secondaryColor: secondaryColor,
      icon: icon,
    );
  }
}

/// Helper deterministik untuk menghitung XP aktivitas nyata dan memetakan
/// 4 tingkat lencana pendaftar + lencana khusus **Operator Terverifikasi**.
class UserLevelHelper {
  UserLevelHelper._();

  static const int maxUserLevel = 4;
  static const int adminLevel = 5;
  static const int guestLevel = 0;

  // Bobot & batas XP aktivitas nyata
  static const int xpProfileComplete = 30;
  static const int xpHomeLocation = 20;
  static const int xpPerReview = 30;
  static const int xpPerDraft = 25;
  static const int maxDraftCountForXp = 4;
  static const int xpPerBookmark = 10;
  static const int maxBookmarkCountForXp = 5;

  // Ambang batas XP 4 tingkatan pendaftar
  static const int level2MinXp = 50;
  static const int level3MinXp = 120;
  static const int level4MinXp = 220;

  static const String adminBadgeTitle = 'Operator Terverifikasi';
  static const String guestBadgeTitle = 'Pengunjung Tamu';

  // Warna khusus Admin (perisai Emerald–Emas) & Tamu (Slate)
  static const Color adminPrimaryColor = Color(0xFF059669);
  static const Color adminSecondaryColor = Color(0xFFD97706);
  static const Color guestPrimaryColor = Color(0xFF64748B);
  static const Color guestSecondaryColor = Color(0xFF94A3B8);

  /// Daftar lengkap 4 tingkatan lencana pendaftar (`siswa` / `orang_tua`).
  static const List<UserLevelTierSpec> tiers = <UserLevelTierSpec>[
    UserLevelTierSpec(
      level: 1,
      title: 'Penjelajah Baru',
      minXp: 0,
      maxXp: 49,
      primaryColor: Color(0xFF059669),
      secondaryColor: Color(0xFF34D399),
      icon: Icons.explore_rounded,
      description: 'Mulai menjelajahi direktori sekolah se-Lampung.',
    ),
    UserLevelTierSpec(
      level: 2,
      title: 'Pencari Cermat',
      minXp: level2MinXp,
      maxXp: 119,
      primaryColor: Color(0xFF0284C7),
      secondaryColor: Color(0xFF38BDF8),
      icon: Icons.auto_awesome_rounded,
      description: 'Aktif melengkapi data & menyimpan sekolah pilihan.',
    ),
    UserLevelTierSpec(
      level: 3,
      title: 'Pejuang PPDB',
      minXp: level3MinXp,
      maxXp: 219,
      primaryColor: Color(0xFF7C3AED),
      secondaryColor: Color(0xFFA78BFA),
      icon: Icons.military_tech_rounded,
      description: 'Siap menghadapi seleksi dengan simulasi & ulasan.',
    ),
    UserLevelTierSpec(
      level: 4,
      title: 'Kontributor Teladan',
      minXp: level4MinXp,
      maxXp: null,
      primaryColor: Color(0xFFD97706),
      secondaryColor: Color(0xFFFBBF24),
      icon: Icons.workspace_premium_rounded,
      description: 'Aktif berbagi pengalaman & membantu sesama pendaftar.',
    ),
  ];

  /// Mengembalikan lencana khusus **Operator Terverifikasi** untuk Admin.
  static UserLevelInfo adminBadge() {
    return const UserLevelInfo(
      level: adminLevel,
      title: adminBadgeTitle,
      xp: 0,
      currentLevelMinXp: 0,
      nextLevelXp: null,
      progress: 1.0,
      primaryColor: adminPrimaryColor,
      secondaryColor: adminSecondaryColor,
      icon: Icons.verified_user_rounded,
      isAdminBadge: true,
    );
  }

  /// Mengembalikan status default untuk pengunjung Tamu.
  static UserLevelInfo guestBadge() {
    return const UserLevelInfo(
      level: guestLevel,
      title: guestBadgeTitle,
      xp: 0,
      currentLevelMinXp: 0,
      nextLevelXp: null,
      progress: 0.0,
      primaryColor: guestPrimaryColor,
      secondaryColor: guestSecondaryColor,
      icon: Icons.person_outline_rounded,
      isAdminBadge: false,
    );
  }

  /// Menghitung rincian XP untuk akun terdaftar (`siswa` / `orang_tua`).
  static UserXpBreakdown calculateBreakdown({
    required AppUserModel user,
    required int bookmarkCount,
    required int draftCount,
    required int reviewCount,
  }) {
    final bool hasProfileComplete = user.isOrangTua
        ? user.children.isNotEmpty
        : (user.nilaiRapor != null && user.nisn.trim().isNotEmpty);
    final bool hasHome = user.homeLat != null && user.homeLng != null;
    final int safeReviews = reviewCount < 0 ? 0 : reviewCount;
    final int cappedDrafts = draftCount.clamp(0, maxDraftCountForXp);
    final int cappedBookmarks = bookmarkCount.clamp(0, maxBookmarkCountForXp);

    return UserXpBreakdown(
      profileCompleted: hasProfileComplete,
      profileXp: hasProfileComplete ? xpProfileComplete : 0,
      homeLocationSaved: hasHome,
      homeLocationXp: hasHome ? xpHomeLocation : 0,
      reviewCount: safeReviews,
      reviewXp: safeReviews * xpPerReview,
      countedDrafts: cappedDrafts,
      draftXp: cappedDrafts * xpPerDraft,
      countedBookmarks: cappedBookmarks,
      bookmarkXp: cappedBookmarks * xpPerBookmark,
    );
  }

  /// Memetakan nilai [xp] non-negatif menjadi [UserLevelInfo] (Lv. 1–4).
  static UserLevelInfo fromXp(int xp) {
    final int safeXp = xp < 0 ? 0 : xp;

    if (safeXp >= level4MinXp) {
      final UserLevelTierSpec spec = tiers[3];
      return UserLevelInfo(
        level: spec.level,
        title: spec.title,
        xp: safeXp,
        currentLevelMinXp: spec.minXp,
        nextLevelXp: null,
        progress: 1.0,
        primaryColor: spec.primaryColor,
        secondaryColor: spec.secondaryColor,
        icon: spec.icon,
      );
    }

    if (safeXp >= level3MinXp) {
      final UserLevelTierSpec spec = tiers[2];
      final UserLevelTierSpec next = tiers[3];
      final double progress =
          ((safeXp - spec.minXp) / (next.minXp - spec.minXp)).clamp(0.0, 1.0);
      return UserLevelInfo(
        level: spec.level,
        title: spec.title,
        xp: safeXp,
        currentLevelMinXp: spec.minXp,
        nextLevelXp: next.minXp,
        nextLevelTitle: next.title,
        progress: progress,
        primaryColor: spec.primaryColor,
        secondaryColor: spec.secondaryColor,
        icon: spec.icon,
      );
    }

    if (safeXp >= level2MinXp) {
      final UserLevelTierSpec spec = tiers[1];
      final UserLevelTierSpec next = tiers[2];
      final double progress =
          ((safeXp - spec.minXp) / (next.minXp - spec.minXp)).clamp(0.0, 1.0);
      return UserLevelInfo(
        level: spec.level,
        title: spec.title,
        xp: safeXp,
        currentLevelMinXp: spec.minXp,
        nextLevelXp: next.minXp,
        nextLevelTitle: next.title,
        progress: progress,
        primaryColor: spec.primaryColor,
        secondaryColor: spec.secondaryColor,
        icon: spec.icon,
      );
    }

    final UserLevelTierSpec spec = tiers[0];
    final UserLevelTierSpec next = tiers[1];
    final double progress = (safeXp / next.minXp).clamp(0.0, 1.0);
    return UserLevelInfo(
      level: spec.level,
      title: spec.title,
      xp: safeXp,
      currentLevelMinXp: spec.minXp,
      nextLevelXp: next.minXp,
      nextLevelTitle: next.title,
      progress: progress,
      primaryColor: spec.primaryColor,
      secondaryColor: spec.secondaryColor,
      icon: spec.icon,
    );
  }

  /// Menghitung [UserLevelInfo] deterministik berdasarkan profil [user] dan
  /// metrik aktivitas nyatanya.
  static UserLevelInfo calculateUserLevel({
    required AppUserModel user,
    required int bookmarkCount,
    required int draftCount,
    required int reviewCount,
  }) {
    if (user.isAdmin) {
      return adminBadge();
    }
    if (user.isGuest) {
      return guestBadge();
    }

    final UserXpBreakdown breakdown = calculateBreakdown(
      user: user,
      bookmarkCount: bookmarkCount,
      draftCount: draftCount,
      reviewCount: reviewCount,
    );
    return fromXp(breakdown.totalXp);
  }

  /// Membangun ulang gaya visual [UserLevelInfo] dari snapshot tersimpan
  /// (misalnya `authorLevel`, `authorBadgeTitle`, & `authorRole` pada ulasan).
  static UserLevelInfo fromSnapshot({
    required int level,
    String? badgeTitle,
    String? role,
  }) {
    final String normalizedRole = (role ?? '').trim().toLowerCase();
    if (normalizedRole == AppUserModel.roleAdmin || level >= adminLevel) {
      final String customTitle = (badgeTitle ?? '').trim();
      return UserLevelInfo(
        level: adminLevel,
        title: customTitle.isNotEmpty ? customTitle : adminBadgeTitle,
        xp: 0,
        currentLevelMinXp: 0,
        nextLevelXp: null,
        progress: 1.0,
        primaryColor: adminPrimaryColor,
        secondaryColor: adminSecondaryColor,
        icon: Icons.verified_user_rounded,
        isAdminBadge: true,
      );
    }

    if (normalizedRole == AppUserModel.roleTamu || level <= 0) {
      return guestBadge();
    }

    final int clampedLevel = level.clamp(1, maxUserLevel);
    final UserLevelTierSpec spec = tiers[clampedLevel - 1];
    final String customTitle = (badgeTitle ?? '').trim();
    return UserLevelInfo(
      level: spec.level,
      title: customTitle.isNotEmpty ? customTitle : spec.title,
      xp: spec.minXp,
      currentLevelMinXp: spec.minXp,
      nextLevelXp: spec.maxXp != null ? spec.maxXp! + 1 : null,
      progress: 1.0,
      primaryColor: spec.primaryColor,
      secondaryColor: spec.secondaryColor,
      icon: spec.icon,
    );
  }
}

/// Fungsi deterministik tingkat atas untuk menghitung level & lencana avatar
/// pengguna berdasarkan aktivitas nyata.
UserLevelInfo calculateUserLevel({
  required AppUserModel user,
  required int bookmarkCount,
  required int draftCount,
  required int reviewCount,
}) {
  return UserLevelHelper.calculateUserLevel(
    user: user,
    bookmarkCount: bookmarkCount,
    draftCount: draftCount,
    reviewCount: reviewCount,
  );
}
