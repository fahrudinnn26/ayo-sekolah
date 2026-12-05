import 'package:ayo_sekolah/core/constants/app_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

/// Skeleton loading berefek `Shimmer` yang meniru proporsi `SchoolCard`
/// (foto gedung 148dp, judul, baris alamat, metrik, dan tombol) serta
/// beradaptasi untuk Light Mode & Dark Mode.
class SchoolCardSkeleton extends StatelessWidget {
  const SchoolCardSkeleton({super.key, this.photoHeight = 148});

  final double photoHeight;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme colorScheme = theme.colorScheme;
    final bool isDark = AppTheme.isDark(context);

    final Color base =
        isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0);
    final Color highlight =
        isDark ? const Color(0xFF334155) : const Color(0xFFF8FAFC);
    // Warna blok di dalam shimmer harus buram agar efek terlihat.
    const Color block = Colors.white;

    Widget bar({double? width, double height = 12, double radius = 6}) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: block,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
    }

    return Semantics(
      label: 'Memuat daftar sekolah',
      child: Card(
        key: const Key('school_card_skeleton'),
        margin: const EdgeInsets.only(bottom: 12),
        clipBehavior: Clip.antiAlias,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusLg),
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        child: Shimmer.fromColors(
          baseColor: base,
          highlightColor: highlight,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                height: photoHeight,
                width: double.infinity,
                color: block,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    bar(height: 16, width: 220),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Expanded(child: bar(height: 12)),
                        const SizedBox(width: 24),
                        bar(width: 72, height: 22, radius: 11),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        bar(width: 64, height: 26),
                        const SizedBox(width: 20),
                        bar(width: 64, height: 26),
                        const Spacer(),
                        bar(width: 104, height: 40, radius: 20),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Daftar [count] skeleton kartu sekolah (dipakai saat memuat Beranda).
class SchoolCardSkeletonList extends StatelessWidget {
  const SchoolCardSkeletonList({super.key, this.count = 3});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const Key('school_card_skeleton_list'),
      children: List<Widget>.generate(
        count,
        (int index) => const SchoolCardSkeleton(),
      ),
    );
  }
}
