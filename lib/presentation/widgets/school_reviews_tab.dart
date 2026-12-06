import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:ayo_sekolah/core/utils/user_level_helper.dart';
import 'package:ayo_sekolah/data/models/app_user_model.dart';
import 'package:ayo_sekolah/data/models/school_model.dart';
import 'package:ayo_sekolah/data/models/school_review_model.dart';
import 'package:ayo_sekolah/logic/providers/auth_provider.dart';
import 'package:ayo_sekolah/logic/providers/connectivity_provider.dart';
import 'package:ayo_sekolah/logic/providers/review_provider.dart';
import 'package:ayo_sekolah/logic/providers/sandbox_provider.dart';
import 'package:ayo_sekolah/presentation/widgets/bookmark_action_helper.dart';
import 'package:ayo_sekolah/presentation/widgets/offline_banner.dart';
import 'package:ayo_sekolah/presentation/widgets/user_avatar_widget.dart';
import 'package:ayo_sekolah/presentation/widgets/user_level_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Warna bintang rating yang adaptif untuk Light & Dark Mode.
Color reviewStarColor(BuildContext context) {
  return AppTheme.isDark(context)
      ? AppTheme.darkHighlightAmber
      : AppTheme.highlightAmber;
}

/// Memformat waktu ulasan menjadi label relatif ramah Bahasa Indonesia
/// (mis. `"Baru saja"`, `"12 menit lalu"`, `"2 jam lalu"`, `"3 hari lalu"`).
String formatRelativeReviewTime(DateTime timestamp, {DateTime? now}) {
  final DateTime reference = now ?? DateTime.now();
  final Duration diff = reference.difference(timestamp);

  if (diff.isNegative || diff.inSeconds < 45) {
    return 'Baru saja';
  }
  if (diff.inMinutes < 60) {
    return '${diff.inMinutes} menit lalu';
  }
  if (diff.inHours < 24) {
    return '${diff.inHours} jam lalu';
  }
  if (diff.inDays < 7) {
    return '${diff.inDays} hari lalu';
  }
  if (diff.inDays < 30) {
    final int weeks = (diff.inDays / 7).floor();
    return '$weeks minggu lalu';
  }
  if (diff.inDays < 365) {
    final int months = (diff.inDays / 30).floor();
    return '$months bulan lalu';
  }
  final int years = (diff.inDays / 365).floor();
  return '$years tahun lalu';
}

/// Membaca ringkasan rating sekolah (`count`, `average`) secara aman dari
/// [ReviewProvider] tanpa melempar galat bila widget diuji terpisah.
({int count, double average}) watchSchoolRatingSummary(
  BuildContext context,
  String idSchool,
) {
  try {
    return context.select<ReviewProvider, ({int count, double average})>(
      (ReviewProvider provider) => (
        count: provider.reviewCountForSchool(idSchool),
        average: provider.averageRatingForSchool(idSchool),
      ),
    );
  } on ProviderNotFoundException {
    return (count: 0, average: 0.0);
  }
}

/// Tab ke-4 pada `SchoolDetailScreen`: **Ulasan** bergaya Google Maps lengkap
/// dengan kartu ringkasan rating, distribusi 5★–1★, tombol tulis/edit ulasan
/// (berproteksi Tamu & offline), daftar ulasan ber-lencana level, serta tombol
/// moderasi hapus bagi Admin.
class SchoolReviewsTab extends StatelessWidget {
  const SchoolReviewsTab({
    super.key,
    required this.school,
  });

  final SchoolModel school;

  ReviewProvider? _watchReviewProviderSafely(BuildContext context) {
    try {
      return context.watch<ReviewProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  AppUserModel? _watchCurrentUserSafely(BuildContext context) {
    try {
      return context.watch<AuthProvider>().currentUser;
    } on ProviderNotFoundException {
      return null;
    }
  }

  bool _readIsOnline(BuildContext context) {
    try {
      return context.read<ConnectivityProvider>().isOnline;
    } on ProviderNotFoundException {
      return true;
    }
  }

  int _readDraftCount(BuildContext context) {
    try {
      return context.read<SandboxProvider>().totalDrafts;
    } on ProviderNotFoundException {
      return 0;
    }
  }

  void _showSnackBar(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    final ScaffoldMessengerState? messenger =
        ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.adaptiveError(context) : null,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _handleOpenWriteReview(
    BuildContext context, {
    SchoolReviewModel? existingReview,
  }) async {
    final AppUserModel? user = _readCurrentUserSafely(context);
    if (user == null || user.isGuest) {
      await showGuestAccountRequiredDialog(
        context,
        featureName: 'Tulis Ulasan',
        description:
            'Anda sedang menggunakan Mode Tamu. Masuk atau daftar akun terlebih '
            'dahulu untuk membagikan rating dan ulasan tentang '
            '"${school.namaSekolah}".',
      );
      return;
    }

    if (!_readIsOnline(context)) {
      await showOfflineWarning(
        context,
        actionName: 'Tulis Ulasan Sekolah',
      );
      return;
    }

    ReviewProvider? reviewProvider;
    try {
      reviewProvider = context.read<ReviewProvider>();
    } on ProviderNotFoundException {
      reviewProvider = null;
    }
    if (reviewProvider == null) return;

    final int currentReviewCount = reviewProvider.userReviewCount(user.uid);
    final int projectedReviewCount = existingReview == null
        ? currentReviewCount + 1
        : currentReviewCount;
    final UserLevelInfo authorLevel = calculateUserLevel(
      user: user,
      bookmarkCount: user.bookmarks.length,
      draftCount: _readDraftCount(context),
      reviewCount: projectedReviewCount,
    );

    final SchoolReviewModel? submitted =
        await showModalBottomSheet<SchoolReviewModel>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return _WriteReviewBottomSheet(
          school: school,
          user: user,
          authorLevel: authorLevel,
          existingReview: existingReview,
          onSubmit: (SchoolReviewModel draft) async {
            if (!_readIsOnline(context)) {
              await showOfflineWarning(
                context,
                actionName: 'Kirim Ulasan Sekolah',
              );
              return null;
            }
            return reviewProvider!.submitReview(draft);
          },
        );
      },
    );

    if (!context.mounted || submitted == null) return;
    _showSnackBar(
      context,
      existingReview == null
          ? 'Ulasan Anda berhasil dikirim.'
          : 'Ulasan Anda berhasil diperbarui.',
    );
  }

  Future<void> _handleDeleteReview(
    BuildContext context, {
    required SchoolReviewModel review,
    required bool isAdminModeration,
  }) async {
    if (!_readIsOnline(context)) {
      await showOfflineWarning(
        context,
        actionName: 'Hapus Ulasan',
      );
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          key: const Key('review_delete_confirm_dialog'),
          icon: Icon(
            isAdminModeration
                ? Icons.shield_outlined
                : Icons.delete_outline_rounded,
            color: AppTheme.adaptiveError(dialogContext),
            size: 30,
          ),
          title: Text(
            isAdminModeration ? 'Hapus Ulasan (Moderasi)?' : 'Hapus Ulasan?',
          ),
          content: Text(
            isAdminModeration
                ? 'Ulasan dari "${review.authorName}" akan dihapus secara '
                    'permanen untuk menjaga kualitas komunitas.'
                : 'Ulasan Anda untuk "${school.namaSekolah}" akan dihapus '
                    'secara permanen.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton.icon(
              key: const Key('review_delete_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.statusBerisiko,
                foregroundColor: Colors.white,
              ),
              icon: const Icon(Icons.delete_rounded, size: 18),
              label: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !context.mounted) return;

    ReviewProvider? reviewProvider;
    try {
      reviewProvider = context.read<ReviewProvider>();
    } on ProviderNotFoundException {
      reviewProvider = null;
    }
    if (reviewProvider == null) return;

    final bool deleted = await reviewProvider.deleteReview(review.idReview);
    if (!context.mounted) return;

    if (deleted) {
      _showSnackBar(
        context,
        isAdminModeration
            ? 'Ulasan berhasil dihapus oleh Operator.'
            : 'Ulasan Anda telah dihapus.',
      );
    } else if (reviewProvider.errorMessage != null) {
      _showSnackBar(context, reviewProvider.errorMessage!, isError: true);
    }
  }

  AppUserModel? _readCurrentUserSafely(BuildContext context) {
    try {
      return context.read<AuthProvider>().currentUser;
    } on ProviderNotFoundException {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final ReviewProvider? reviewProvider = _watchReviewProviderSafely(context);
    final AppUserModel? currentUser = _watchCurrentUserSafely(context);

    final List<SchoolReviewModel> reviews =
        reviewProvider?.reviewsForSchool(school.idSchool) ??
            const <SchoolReviewModel>[];
    final double averageRating =
        reviewProvider?.averageRatingForSchool(school.idSchool) ?? 0.0;
    final int reviewCount = reviews.length;
    final Map<int, int> distribution =
        reviewProvider?.ratingDistributionForSchool(school.idSchool) ??
            const <int, int>{5: 0, 4: 0, 3: 0, 2: 0, 1: 0};
    final SchoolReviewModel? myReview = (currentUser != null &&
            !currentUser.isGuest &&
            reviewProvider != null)
        ? reviewProvider.userReviewForSchool(school.idSchool, currentUser.uid)
        : null;
    final bool isLoading = reviewProvider?.isLoading ?? false;
    final bool isSaving = reviewProvider?.isSaving ?? false;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        // 1. Kartu Ringkasan Rating (Gaya Google Maps)
        _RatingSummaryCard(
          averageRating: averageRating,
          reviewCount: reviewCount,
          distribution: distribution,
        ),
        const SizedBox(height: 12),

        // 2. Tombol Aksi Utama: Tulis Ulasan / Edit Ulasan Saya
        FilledButton.icon(
          key: const Key('school_review_write_button'),
          onPressed: isSaving
              ? null
              : () => _handleOpenWriteReview(
                    context,
                    existingReview: myReview,
                  ),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(AppTheme.minTouchTargetSize),
          ),
          icon: Icon(
            myReview != null
                ? Icons.edit_outlined
                : Icons.rate_review_outlined,
            size: 19,
          ),
          label: Text(
            myReview != null ? 'Edit Ulasan Saya' : 'Tulis Ulasan',
          ),
        ),
        const SizedBox(height: 14),

        // 3. Header & Daftar Ulasan
        if (reviewCount > 0) ...<Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Ulasan Pengguna ($reviewCount)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  'Terbaru',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],

        if (isLoading && reviews.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              child: Column(
                children: <Widget>[
                  CircularProgressIndicator(color: colorScheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    'Memuat ulasan sekolah...',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          )
        else if (reviews.isEmpty)
          _EmptyReviewsCard(schoolName: school.namaSekolah)
        else
          ...reviews.map((SchoolReviewModel review) {
            final bool isOwner = currentUser != null &&
                !currentUser.isGuest &&
                currentUser.uid == review.userId;
            final bool isAdminModerator =
                (currentUser?.isAdmin ?? false) && !isOwner;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _ReviewItemCard(
                review: review,
                isOwner: isOwner,
                isAdminModerator: isAdminModerator,
                isBusy: isSaving,
                onEdit: isOwner
                    ? () => _handleOpenWriteReview(
                          context,
                          existingReview: review,
                        )
                    : null,
                onDelete: isOwner
                    ? () => _handleDeleteReview(
                          context,
                          review: review,
                          isAdminModeration: false,
                        )
                    : null,
                onAdminDelete: isAdminModerator
                    ? () => _handleDeleteReview(
                          context,
                          review: review,
                          isAdminModeration: true,
                        )
                    : null,
              ),
            );
          }),
      ],
    );
  }
}

class _RatingSummaryCard extends StatelessWidget {
  const _RatingSummaryCard({
    required this.averageRating,
    required this.reviewCount,
    required this.distribution,
  });

  final double averageRating;
  final int reviewCount;
  final Map<int, int> distribution;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Color starColor = reviewStarColor(context);
    final bool hasReviews = reviewCount > 0;

    return Card(
      key: const Key('school_review_summary_card'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            // Kiri: Angka rata-rata besar + bintang visual + total ulasan
            SizedBox(
              width: 98,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    hasReviews ? averageRating.toStringAsFixed(1) : '0.0',
                    key: const Key('school_review_average_text'),
                    style: theme.textTheme.headlineLarge?.copyWith(
                      fontSize: 38,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.0,
                      height: 1.05,
                      color: hasReviews
                          ? colorScheme.onSurface
                          : colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 5),
                  _StarRatingRow(
                    rating: hasReviews ? averageRating : 0.0,
                    size: 15,
                    color: starColor,
                  ),
                  const SizedBox(height: 5),
                  Text(
                    hasReviews ? '$reviewCount ulasan' : 'Belum ada ulasan',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 1,
              height: 86,
              margin: const EdgeInsets.symmetric(horizontal: 14),
              color: colorScheme.outlineVariant,
            ),
            // Kanan: Grafik batang distribusi 5★ s.d. 1★
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <int>[5, 4, 3, 2, 1].map((int star) {
                  final int count = distribution[star] ?? 0;
                  final double ratio =
                      reviewCount > 0 ? (count / reviewCount).clamp(0.0, 1.0) : 0.0;
                  return Padding(
                    padding: EdgeInsets.only(bottom: star == 1 ? 0 : 4.5),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 12,
                          child: Text(
                            '$star',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurfaceVariant,
                              height: 1.1,
                            ),
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(
                          Icons.star_rounded,
                          size: 11.5,
                          color: count > 0
                              ? starColor
                              : colorScheme.outline,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(999),
                            child: Container(
                              height: 7,
                              color: AppTheme.adaptiveElevated(context),
                              alignment: Alignment.centerLeft,
                              child: ratio > 0
                                  ? FractionallySizedBox(
                                      widthFactor: ratio,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: starColor,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        SizedBox(
                          width: 18,
                          child: Text(
                            '$count',
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: count > 0
                                  ? colorScheme.onSurface
                                  : colorScheme.onSurfaceVariant,
                              height: 1.1,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StarRatingRow extends StatelessWidget {
  const _StarRatingRow({
    required this.rating,
    required this.size,
    required this.color,
  });

  final double rating;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final Color emptyColor = Theme.of(context).colorScheme.outline;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List<Widget>.generate(5, (int index) {
        final int starValue = index + 1;
        final IconData icon;
        final Color iconColor;
        if (rating >= starValue - 0.25) {
          icon = Icons.star_rounded;
          iconColor = color;
        } else if (rating >= starValue - 0.75) {
          icon = Icons.star_half_rounded;
          iconColor = color;
        } else {
          icon = Icons.star_outline_rounded;
          iconColor = emptyColor;
        }
        return Icon(icon, size: size, color: iconColor);
      }),
    );
  }
}

class _EmptyReviewsCard extends StatelessWidget {
  const _EmptyReviewsCard({required this.schoolName});

  final String schoolName;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Color starColor = reviewStarColor(context);

    return Card(
      key: const Key('school_reviews_empty_state'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 26),
        child: Column(
          children: <Widget>[
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: starColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.reviews_outlined,
                size: 26,
                color: starColor,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Belum ada ulasan untuk sekolah ini.',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Jadilah yang pertama berbagi pengalaman tentang $schoolName!',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewItemCard extends StatelessWidget {
  const _ReviewItemCard({
    required this.review,
    required this.isOwner,
    required this.isAdminModerator,
    required this.isBusy,
    this.onEdit,
    this.onDelete,
    this.onAdminDelete,
  });

  final SchoolReviewModel review;
  final bool isOwner;
  final bool isAdminModerator;
  final bool isBusy;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onAdminDelete;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Color starColor = reviewStarColor(context);
    final Color errorColor = AppTheme.adaptiveError(context);
    final UserLevelInfo authorLevelInfo = UserLevelHelper.fromSnapshot(
      level: review.authorLevel,
      badgeTitle: review.authorBadgeTitle,
      role: review.authorRole,
    );
    final String relativeTime = formatRelativeReviewTime(review.updatedAt);

    return Card(
      key: Key('school_review_card_${review.idReview}'),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.radiusLg),
        side: BorderSide(
          color: isOwner
              ? colorScheme.primary.withValues(alpha: 0.42)
              : colorScheme.outlineVariant,
          width: isOwner ? 1.25 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            // Baris identitas penulis
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                UserAvatarWidget(
                  nama: review.authorName,
                  photoUrl: review.authorPhotoUrl,
                  radius: 19,
                  levelInfo: authorLevelInfo,
                  borderColor: theme.cardColor,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              review.authorName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.2,
                              ),
                            ),
                          ),
                          if (isOwner) ...<Widget>[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Anda',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          UserLevelBadge(
                            levelInfo: authorLevelInfo,
                            compact: true,
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.adaptiveElevated(context),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: colorScheme.outlineVariant,
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              review.reviewerStatus,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurfaceVariant,
                                height: 1.15,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Baris bintang + waktu relatif
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                _StarRatingRow(
                  rating: review.rating.toDouble(),
                  size: 15,
                  color: starColor,
                ),
                Text(
                  review.isEdited ? '$relativeTime • Diedit' : relativeTime,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Teks ulasan
            Text(
              review.komentar,
              style: theme.textTheme.bodyMedium?.copyWith(
                height: 1.48,
                color: colorScheme.onSurface,
              ),
            ),

            // Tombol aksi pemilik (Edit / Hapus) atau moderasi Admin
            if (isOwner || isAdminModerator) ...<Widget>[
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  if (isOwner && onEdit != null)
                    TextButton.icon(
                      key: Key('review_edit_button_${review.idReview}'),
                      onPressed: isBusy ? null : onEdit,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        visualDensity: VisualDensity.compact,
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      label: const Text('Edit'),
                    ),
                  if (isOwner && onDelete != null)
                    TextButton.icon(
                      key: Key('review_delete_button_${review.idReview}'),
                      onPressed: isBusy ? null : onDelete,
                      style: TextButton.styleFrom(
                        foregroundColor: errorColor,
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        visualDensity: VisualDensity.compact,
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 15),
                      label: const Text('Hapus'),
                    ),
                  if (isAdminModerator && onAdminDelete != null)
                    TextButton.icon(
                      key: Key('review_admin_delete_button_${review.idReview}'),
                      onPressed: isBusy ? null : onAdminDelete,
                      style: TextButton.styleFrom(
                        foregroundColor: errorColor,
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        visualDensity: VisualDensity.compact,
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      icon: const Icon(Icons.shield_outlined, size: 15),
                      label: const Text('Hapus Ulasan'),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WriteReviewBottomSheet extends StatefulWidget {
  const _WriteReviewBottomSheet({
    required this.school,
    required this.user,
    required this.authorLevel,
    this.existingReview,
    required this.onSubmit,
  });

  final SchoolModel school;
  final AppUserModel user;
  final UserLevelInfo authorLevel;
  final SchoolReviewModel? existingReview;
  final Future<SchoolReviewModel?> Function(SchoolReviewModel review) onSubmit;

  @override
  State<_WriteReviewBottomSheet> createState() =>
      _WriteReviewBottomSheetState();
}

class _WriteReviewBottomSheetState extends State<_WriteReviewBottomSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _commentController;
  late int _selectedRating;
  late String _selectedStatus;
  bool _isSubmitting = false;

  static const Map<int, String> _ratingLabels = <int, String>{
    1: 'Kurang',
    2: 'Cukup',
    3: 'Baik',
    4: 'Sangat Baik',
    5: 'Istimewa',
  };

  List<String> get _statusOptions {
    if (widget.user.isAdmin) {
      return SchoolReviewModel.validReviewerStatuses;
    }
    return SchoolReviewModel.publicReviewerStatuses;
  }

  @override
  void initState() {
    super.initState();
    final SchoolReviewModel? existing = widget.existingReview;
    _selectedRating = existing?.rating ?? 5;
    final String suggestedStatus = existing?.reviewerStatus ??
        SchoolReviewModel.defaultReviewerStatusForRole(widget.user.role);
    _selectedStatus = _statusOptions.contains(suggestedStatus)
        ? suggestedStatus
        : _statusOptions.first;
    _commentController = TextEditingController(text: existing?.komentar ?? '');
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSubmitting = true);
    final DateTime now = DateTime.now();
    final SchoolReviewModel draft = SchoolReviewModel(
      idReview: SchoolReviewModel.buildReviewId(
        widget.school.idSchool,
        widget.user.uid,
      ),
      idSchool: widget.school.idSchool,
      userId: widget.user.uid,
      authorName: widget.user.nama,
      authorPhotoUrl: widget.user.photoUrl,
      authorRole: widget.user.role,
      reviewerStatus: _selectedStatus,
      authorLevel: widget.authorLevel.level,
      authorBadgeTitle: widget.authorLevel.title,
      rating: _selectedRating,
      komentar: _commentController.text.trim(),
      createdAt: widget.existingReview?.createdAt ?? now,
      updatedAt: now,
    );

    final SchoolReviewModel? saved = await widget.onSubmit(draft);
    if (!mounted) return;

    if (saved != null) {
      HapticFeedback.lightImpact();
      Navigator.of(context).pop(saved);
      return;
    }

    setState(() => _isSubmitting = false);
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final Color starColor = reviewStarColor(context);
    final bool isEditing = widget.existingReview != null;
    final double keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 4, 20, keyboardInset + 20),
        child: SingleChildScrollView(
          key: const Key('school_review_form_sheet'),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            isEditing ? 'Edit Ulasan' : 'Tulis Ulasan',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.school.namaSekolah,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => Navigator.of(context).pop(),
                      tooltip: 'Tutup',
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Pemilih bintang interaktif 1–5
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.adaptiveSubtleSurface(context),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Column(
                    children: <Widget>[
                      Text(
                        'Beri Rating Sekolah',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List<Widget>.generate(5, (int index) {
                          final int star = index + 1;
                          final bool isSelected = star <= _selectedRating;
                          return Semantics(
                            button: true,
                            selected: star == _selectedRating,
                            label: 'Pilih $star bintang',
                            child: InkResponse(
                              key: Key('review_form_star_$star'),
                              onTap: _isSubmitting
                                  ? null
                                  : () {
                                      HapticFeedback.selectionClick();
                                      setState(() => _selectedRating = star);
                                    },
                              radius: 26,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 4,
                                ),
                                child: Icon(
                                  isSelected
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 36,
                                  color: isSelected
                                      ? starColor
                                      : colorScheme.outline,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$_selectedRating / 5 • ${_ratingLabels[_selectedRating] ?? ''}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: starColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Pilihan status pengulas
                Text(
                  'Status Anda sebagai Pengulas',
                  style: theme.textTheme.labelLarge?.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _statusOptions.map((String option) {
                    final bool isSelected = _selectedStatus == option;
                    return ChoiceChip(
                      key: Key('review_status_chip_$option'),
                      label: Text(option),
                      selected: isSelected,
                      onSelected: _isSubmitting
                          ? null
                          : (bool selected) {
                              if (!selected) return;
                              HapticFeedback.selectionClick();
                              setState(() => _selectedStatus = option);
                            },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),

                // Kolom teks ulasan (min 3, maks 500 karakter)
                TextFormField(
                  key: const Key('review_form_comment_field'),
                  controller: _commentController,
                  enabled: !_isSubmitting,
                  minLines: 3,
                  maxLines: 5,
                  maxLength: SchoolReviewModel.maxCommentLength,
                  textInputAction: TextInputAction.newline,
                  decoration: const InputDecoration(
                    labelText: 'Ceritakan Pengalaman Anda',
                    hintText:
                        'Mis. lingkungan bersih, fasilitas lengkap, guru ramah, '
                        'atau informasi posko PPDB jelas...',
                    alignLabelWithHint: true,
                  ),
                  validator: (String? value) {
                    final String trimmed = (value ?? '').trim();
                    if (trimmed.length < SchoolReviewModel.minCommentLength) {
                      return 'Ulasan minimal ${SchoolReviewModel.minCommentLength} karakter.';
                    }
                    if (trimmed.length > SchoolReviewModel.maxCommentLength) {
                      return 'Ulasan maksimal ${SchoolReviewModel.maxCommentLength} karakter.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 8),

                // Pratinjau identitas & lencana snapshot
                Row(
                  children: <Widget>[
                    Text(
                      'Tampil sebagai:',
                      style: theme.textTheme.labelSmall,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: UserLevelBadge(
                        levelInfo: widget.authorLevel,
                        compact: true,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                FilledButton.icon(
                  key: const Key('review_form_submit_button'),
                  onPressed: _isSubmitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    minimumSize:
                        const Size.fromHeight(AppTheme.minTouchTargetSize),
                  ),
                  icon: _isSubmitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.send_rounded, size: 18),
                  label: Text(
                    _isSubmitting ? 'Mengirim...' : 'Kirim Ulasan',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
