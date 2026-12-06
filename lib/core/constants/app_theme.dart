import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Konfigurasi tema Material Design 3 (**Deep Emerald & Slate — 90/10 Craft**)
/// untuk aplikasi **Ayo Sekolah**, mendukung **Light Mode** & **Dark Mode**
/// dengan 90% kanvas netral bersih, 10% aksen Emerald disiplin, tipografi
/// **Plus Jakarta Sans** (`google_fonts`), serta target sentuh minimal `48dp`.
class AppTheme {
  AppTheme._();

  /// Ukuran target sentuh minimal sesuai standar aksesibilitas (48dp).
  static const double minTouchTargetSize = 48.0;

  /// Fitur angka *tabular* agar jarak, rating, kuota, dan skor sejajar presisi.
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// Builder transisi geser horizontal bergaya iOS (`CupertinoPageTransitionsBuilder`)
  /// yang diambil langsung dari `PageTransitionsTheme` bawaan `material_ui`
  /// agar bebas impor deprecated dan mendukung swipe-back mulus di Android & iOS.
  static final PageTransitionsBuilder _cupertinoTransitionBuilder =
      const PageTransitionsTheme().builders[TargetPlatform.iOS] ??
      const FadeForwardsPageTransitionsBuilder();

  /// Transisi halaman geser horizontal mulus lintas platform bergaya modern.
  static final PageTransitionsTheme _pageTransitionsTheme =
      PageTransitionsTheme(
    builders: <TargetPlatform, PageTransitionsBuilder>{
      TargetPlatform.android: _cupertinoTransitionBuilder,
      TargetPlatform.iOS: _cupertinoTransitionBuilder,
      TargetPlatform.macOS: _cupertinoTransitionBuilder,
      TargetPlatform.windows: _cupertinoTransitionBuilder,
      TargetPlatform.linux: _cupertinoTransitionBuilder,
    },
  );

  // Radius standar agar konsisten di seluruh layar
  static const double radiusSm = 10.0;
  static const double radiusMd = 12.0;
  static const double radiusLg = 16.0;
  static const double radiusXl = 20.0;

  // ===========================================================================
  // PALET LIGHT MODE — 90% Netral Bersih & 10% Aksen Emerald Disiplin
  // ===========================================================================
  static const Color primaryEmerald = Color(0xFF065F46);
  static const Color primaryEmeraldAccent = Color(0xFF059669);
  static const Color primaryEmeraldDark = Color(0xFF064E3B);
  static const Color primaryEmeraldContainer = Color(0xFFD1FAE5);

  static const Color secondaryEmerald = Color(0xFF10B981);
  static const Color secondaryEmeraldDark = Color(0xFF047857);
  static const Color secondaryEmeraldContainer = Color(0xFFECFDF5);

  static const Color highlightAmber = Color(0xFFF59E0B);

  // Alias backward-compatible agar seluruh layar & komponen lama tetap kompilasi
  static const Color primaryBlue = primaryEmerald;
  static const Color primaryDark = primaryEmeraldDark;
  static const Color primaryContainer = primaryEmeraldContainer;

  static const Color secondaryGreen = secondaryEmerald;
  static const Color secondaryDark = secondaryEmeraldDark;
  static const Color secondaryContainer = Color(0xFFD1FAE5);

  static const Color tertiaryAccent = Color(0xFF0F766E);

  // Permukaan & Netral (Light Mode — prinsip 90/10)
  static const Color surfaceBackground = Color(0xFFF7F8FA);
  static const Color surfaceCard = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF1F3F6);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textHint = Color(0xFF64748B);
  static const Color borderColor = Color(0xFFD2D6DC);
  static const Color dividerColor = Color(0xFFE6E8EC);
  static const Color cardShadowColor = Color(0x080F172A);

  // ===========================================================================
  // PALET DARK MODE — Deep Neutral Slate & Vibrant Emerald
  // ===========================================================================
  static const Color darkPrimaryEmerald = Color(0xFF10B981);
  static const Color darkOnPrimary = Color(0xFF03231A);
  static const Color darkPrimaryContainer = Color(0xFF064E3B);
  static const Color darkOnPrimaryContainer = Color(0xFFA7F3D0);

  static const Color darkSecondaryEmerald = Color(0xFF34D399);
  static const Color darkOnSecondary = Color(0xFF022C22);
  static const Color darkSecondaryContainer = Color(0xFF0F3D31);
  static const Color darkOnSecondaryContainer = Color(0xFFD1FAE5);

  static const Color darkHighlightAmber = Color(0xFFFBBF24);
  static const Color darkError = Color(0xFFF87171);
  static const Color darkErrorBackground = Color(0xFF3B151A);

  static const Color darkScaffoldBackground = Color(0xFF0A0E17);
  static const Color darkSurfaceCard = Color(0xFF131A26);
  static const Color darkSurfaceElevated = Color(0xFF1B2434);
  static const Color darkBorderColor = Color(0xFF232E42);
  static const Color darkTextPrimary = Color(0xFFF8FAFC);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkTextHint = Color(0xFF64748B);

  static const Color darkStatusAman = Color(0xFF34D399);
  static const Color darkStatusAmanBackground = Color(0xFF0B3227);
  static const Color darkStatusWaspada = Color(0xFFFBBF24);
  static const Color darkStatusWaspadaBackground = Color(0xFF36280C);
  static const Color darkStatusInfo = Color(0xFF38BDF8);
  static const Color darkStatusInfoBackground = Color(0xFF0C2A3E);

  /// Bayangan kartu super lembut (opacity <= 0.04) untuk Light Mode.
  static const List<BoxShadow> softCardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x080F172A),
      blurRadius: 10,
      offset: Offset(0, 2),
    ),
  ];

  /// Bayangan super halus (opacity <= 0.04) untuk sticky bottom bar (Light Mode).
  static const List<BoxShadow> stickyBarShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0A0F172A),
      blurRadius: 14,
      offset: Offset(0, -2),
    ),
  ];

  /// Bayangan lembut khusus Dark Mode.
  static const List<BoxShadow> darkStickyBarShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x33000000),
      blurRadius: 14,
      offset: Offset(0, -2),
    ),
  ];

  // Warna Semantik Status Zonasi & Simulasi PPDB (Light Mode)
  static const Color statusAman = Color(0xFF059669);
  static const Color statusAmanBackground = Color(0xFFD1FAE5);
  static const Color statusWaspada = Color(0xFFB45309);
  static const Color statusWaspadaBackground = Color(0xFFFEF3C7);
  static const Color statusBerisiko = Color(0xFFDC2626);
  static const Color statusBerisikoBackground = Color(0xFFFEE2E2);
  static const Color statusInfo = Color(0xFF0369A1);
  static const Color statusInfoBackground = Color(0xFFE0F2FE);

  // ===========================================================================
  // HELPER WARNA ADAPTIF LIGHT / DARK MODE
  // ===========================================================================

  /// Bernilai `true` apabila tema aktif pada [context] adalah Dark Mode.
  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color adaptiveScaffold(BuildContext context) =>
      isDark(context) ? darkScaffoldBackground : surfaceBackground;

  static Color adaptiveCard(BuildContext context) =>
      isDark(context) ? darkSurfaceCard : surfaceCard;

  static Color adaptiveElevated(BuildContext context) =>
      isDark(context) ? darkSurfaceElevated : surfaceMuted;

  static Color adaptiveSubtleSurface(BuildContext context) =>
      isDark(context) ? darkSurfaceElevated : surfaceBackground;

  static Color adaptiveBorder(BuildContext context) =>
      isDark(context) ? darkBorderColor : dividerColor;

  static Color adaptiveStrongBorder(BuildContext context) =>
      isDark(context) ? const Color(0xFF475569) : borderColor;

  static Color adaptiveTextPrimary(BuildContext context) =>
      isDark(context) ? darkTextPrimary : textPrimary;

  static Color adaptiveTextSecondary(BuildContext context) =>
      isDark(context) ? darkTextSecondary : textSecondary;

  static Color adaptiveTextHint(BuildContext context) =>
      isDark(context) ? darkTextSecondary : textHint;

  static Color adaptivePrimary(BuildContext context) =>
      isDark(context) ? darkPrimaryEmerald : primaryEmerald;

  static Color adaptivePrimaryText(BuildContext context) =>
      isDark(context) ? darkSecondaryEmerald : primaryEmeraldDark;

  static Color adaptivePrimaryContainer(BuildContext context) =>
      isDark(context) ? darkPrimaryContainer : primaryEmeraldContainer;

  static Color adaptiveSecondary(BuildContext context) =>
      isDark(context) ? darkSecondaryEmerald : secondaryEmerald;

  static Color adaptiveSecondaryText(BuildContext context) =>
      isDark(context) ? darkSecondaryEmerald : secondaryEmeraldDark;

  static Color adaptiveSecondaryContainer(BuildContext context) =>
      isDark(context) ? darkSecondaryContainer : secondaryContainer;

  static Color adaptiveAman(BuildContext context) =>
      isDark(context) ? darkStatusAman : statusAman;

  static Color adaptiveAmanBg(BuildContext context) =>
      isDark(context) ? darkStatusAmanBackground : statusAmanBackground;

  static Color adaptiveWaspada(BuildContext context) =>
      isDark(context) ? darkStatusWaspada : statusWaspada;

  static Color adaptiveWaspadaBg(BuildContext context) =>
      isDark(context) ? darkStatusWaspadaBackground : statusWaspadaBackground;

  static Color adaptiveError(BuildContext context) =>
      isDark(context) ? darkError : statusBerisiko;

  static Color adaptiveErrorBg(BuildContext context) =>
      isDark(context) ? darkErrorBackground : statusBerisikoBackground;

  static Color adaptiveInfo(BuildContext context) =>
      isDark(context) ? darkStatusInfo : statusInfo;

  static Color adaptiveInfoBg(BuildContext context) =>
      isDark(context) ? darkStatusInfoBackground : statusInfoBackground;

  static List<BoxShadow> adaptiveCardShadow(BuildContext context) =>
      isDark(context) ? const <BoxShadow>[] : softCardShadow;

  static List<BoxShadow> adaptiveStickyShadow(BuildContext context) =>
      isDark(context) ? darkStickyBarShadow : stickyBarShadow;

  /// Membangun `TextTheme` **Plus Jakarta Sans** dengan tracking editorial
  /// tajam (`-0.4` s.d. `-0.6` pada judul besar) dan kontras baca optimal.
  static TextTheme _buildTextTheme({
    required Color primaryText,
    required Color secondaryText,
  }) {
    final TextTheme base = TextTheme(
      headlineLarge: TextStyle(
        fontSize: 28,
        fontWeight: FontWeight.w800,
        height: 1.18,
        letterSpacing: -0.6,
        color: primaryText,
      ),
      headlineMedium: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w800,
        height: 1.22,
        letterSpacing: -0.55,
        color: primaryText,
      ),
      headlineSmall: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.26,
        letterSpacing: -0.5,
        color: primaryText,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        height: 1.28,
        letterSpacing: -0.45,
        color: primaryText,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.32,
        letterSpacing: -0.4,
        color: primaryText,
      ),
      titleSmall: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        height: 1.34,
        letterSpacing: -0.15,
        color: primaryText,
      ),
      bodyLarge: TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w400,
        height: 1.48,
        color: primaryText,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w400,
        height: 1.45,
        color: primaryText,
      ),
      bodySmall: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w400,
        height: 1.4,
        color: secondaryText,
      ),
      labelLarge: TextStyle(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.05,
        color: primaryText,
      ),
      labelMedium: TextStyle(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.05,
        color: secondaryText,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w500,
        height: 1.2,
        letterSpacing: 0.15,
        color: secondaryText,
      ),
    );

    return GoogleFonts.plusJakartaSansTextTheme(base);
  }

  /// Tema terang (**Light Theme**) **Deep Emerald & Slate** berbasis Material 3.
  static ThemeData get lightTheme {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: primaryEmerald,
      brightness: Brightness.light,
      primary: primaryEmerald,
      onPrimary: Colors.white,
      primaryContainer: primaryEmeraldContainer,
      onPrimaryContainer: primaryEmeraldDark,
      secondary: secondaryEmerald,
      onSecondary: Colors.white,
      secondaryContainer: secondaryEmeraldContainer,
      onSecondaryContainer: secondaryEmeraldDark,
      tertiary: highlightAmber,
      onTertiary: textPrimary,
      surface: surfaceCard,
      onSurface: textPrimary,
      onSurfaceVariant: textSecondary,
      error: statusBerisiko,
      onError: Colors.white,
      errorContainer: statusBerisikoBackground,
      onErrorContainer: const Color(0xFF991B1B),
      outline: borderColor,
      outlineVariant: dividerColor,
      surfaceContainerLowest: surfaceCard,
      surfaceContainerLow: surfaceBackground,
      surfaceContainer: surfaceMuted,
      surfaceContainerHigh: dividerColor,
      surfaceContainerHighest: dividerColor,
    );

    final TextTheme textTheme = _buildTextTheme(
      primaryText: textPrimary,
      secondaryText: textSecondary,
    );

    final OutlinedBorder buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusMd),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: surfaceBackground,
      cardColor: surfaceCard,
      dividerColor: dividerColor,
      pageTransitionsTheme: _pageTransitionsTheme,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: primaryEmerald,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 18.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.45,
          color: Colors.white,
        ),
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      cardTheme: CardThemeData(
        color: surfaceCard,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: const BorderSide(color: dividerColor, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryEmerald,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(minTouchTargetSize, minTouchTargetSize),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: buttonShape,
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.05,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: primaryEmerald,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size(minTouchTargetSize, minTouchTargetSize),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: buttonShape,
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.05,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryEmerald,
          minimumSize: const Size(minTouchTargetSize, minTouchTargetSize),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: primaryEmerald, width: 1.2),
          shape: buttonShape,
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.05,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: primaryEmerald,
          minimumSize: const Size(minTouchTargetSize, minTouchTargetSize),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: buttonShape,
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(minTouchTargetSize, minTouchTargetSize),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: secondaryEmerald,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
        ),
        extendedTextStyle: textTheme.labelLarge?.copyWith(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.05,
          color: Colors.white,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceCard,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: textSecondary,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: textTheme.bodySmall?.copyWith(
          color: textHint,
          fontSize: 13.5,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: dividerColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: dividerColor, width: 1.15),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: primaryEmerald, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: statusBerisiko, width: 1.3),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: statusBerisiko, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: surfaceCard,
        selectedColor: primaryEmerald,
        disabledColor: surfaceMuted,
        surfaceTintColor: Colors.transparent,
        side: const BorderSide(color: dividerColor),
        labelStyle: textTheme.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: textPrimary,
        ),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: Border(),
        collapsedShape: Border(),
        tilePadding: EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        childrenPadding: EdgeInsets.fromLTRB(14, 0, 14, 12),
        iconColor: textSecondary,
        collapsedIconColor: textSecondary,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surfaceCard,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: borderColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: dividerColor),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusXl),
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: textPrimary,
        contentTextStyle: const TextStyle(
          fontSize: 13.5,
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      listTileTheme: const ListTileThemeData(
        minTileHeight: minTouchTargetSize,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      ),
      dividerTheme: const DividerThemeData(
        color: dividerColor,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        indicatorShape: const RoundedRectangleBorder(),
        overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 62,
        iconTheme: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
          final bool isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: isSelected ? 23 : 22,
            color: isSelected ? primaryEmeraldAccent : textSecondary,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) {
            final bool isSelected = states.contains(WidgetState.selected);
            return textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  letterSpacing: -0.1,
                  height: 1.15,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? primaryEmeraldAccent : textSecondary,
                ) ??
                TextStyle(
                  fontSize: 11,
                  letterSpacing: -0.1,
                  height: 1.15,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? primaryEmeraldAccent : textSecondary,
                );
          },
        ),
      ),
    );
  }

  /// Tema gelap (**Dark Theme**) **Vibrant Emerald & Deep Slate** berbasis
  /// Material Design 3.
  static ThemeData get darkTheme {
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: darkPrimaryEmerald,
      brightness: Brightness.dark,
      primary: darkPrimaryEmerald,
      onPrimary: darkOnPrimary,
      primaryContainer: darkPrimaryContainer,
      onPrimaryContainer: darkOnPrimaryContainer,
      secondary: darkSecondaryEmerald,
      onSecondary: darkOnSecondary,
      secondaryContainer: darkSecondaryContainer,
      onSecondaryContainer: darkOnSecondaryContainer,
      tertiary: darkHighlightAmber,
      onTertiary: darkScaffoldBackground,
      surface: darkSurfaceCard,
      onSurface: darkTextPrimary,
      onSurfaceVariant: darkTextSecondary,
      error: darkError,
      onError: const Color(0xFF450A0A),
      errorContainer: darkErrorBackground,
      onErrorContainer: const Color(0xFFFECACA),
      outline: const Color(0xFF475569),
      outlineVariant: darkBorderColor,
      surfaceContainerLowest: darkScaffoldBackground,
      surfaceContainerLow: darkSurfaceCard,
      surfaceContainer: darkSurfaceElevated,
      surfaceContainerHigh: const Color(0xFF202B3D),
      surfaceContainerHighest: darkBorderColor,
    );

    final TextTheme textTheme = _buildTextTheme(
      primaryText: darkTextPrimary,
      secondaryText: darkTextSecondary,
    );

    final OutlinedBorder buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusMd),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: darkScaffoldBackground,
      cardColor: darkSurfaceCard,
      dividerColor: darkBorderColor,
      pageTransitionsTheme: _pageTransitionsTheme,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: darkSurfaceCard,
        foregroundColor: darkTextPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        shape: const Border(
          bottom: BorderSide(color: darkBorderColor, width: 1),
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 18.5,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.45,
          color: darkTextPrimary,
        ),
        iconTheme: const IconThemeData(color: darkTextPrimary),
      ),
      cardTheme: CardThemeData(
        color: darkSurfaceCard,
        elevation: 0,
        shadowColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        margin: const EdgeInsets.symmetric(vertical: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: const BorderSide(color: darkBorderColor, width: 1),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: darkPrimaryEmerald,
          foregroundColor: darkOnPrimary,
          elevation: 0,
          minimumSize: const Size(minTouchTargetSize, minTouchTargetSize),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: buttonShape,
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.05,
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: darkPrimaryEmerald,
          foregroundColor: darkOnPrimary,
          elevation: 0,
          minimumSize: const Size(minTouchTargetSize, minTouchTargetSize),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: buttonShape,
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.05,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: darkSecondaryEmerald,
          minimumSize: const Size(minTouchTargetSize, minTouchTargetSize),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          side: const BorderSide(color: darkPrimaryEmerald, width: 1.2),
          shape: buttonShape,
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.05,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: darkSecondaryEmerald,
          minimumSize: const Size(minTouchTargetSize, minTouchTargetSize),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          shape: buttonShape,
          textStyle: textTheme.labelLarge?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(minTouchTargetSize, minTouchTargetSize),
          tapTargetSize: MaterialTapTargetSize.padded,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: darkPrimaryEmerald,
        foregroundColor: darkOnPrimary,
        elevation: 3,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
        ),
        extendedTextStyle: textTheme.labelLarge?.copyWith(
          fontSize: 14.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.05,
          color: darkOnPrimary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: darkSurfaceElevated,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        labelStyle: textTheme.bodyMedium?.copyWith(
          color: darkTextSecondary,
          fontWeight: FontWeight.w500,
        ),
        hintStyle: textTheme.bodySmall?.copyWith(
          color: darkTextSecondary.withValues(alpha: 0.75),
          fontSize: 13.5,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: darkBorderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: darkBorderColor, width: 1.15),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: darkPrimaryEmerald, width: 1.6),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: darkError, width: 1.3),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: const BorderSide(color: darkError, width: 1.6),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: darkSurfaceElevated,
        selectedColor: darkPrimaryEmerald,
        disabledColor: darkSurfaceCard,
        surfaceTintColor: Colors.transparent,
        side: const BorderSide(color: darkBorderColor),
        labelStyle: textTheme.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: darkTextPrimary,
        ),
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: darkOnPrimary,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      expansionTileTheme: const ExpansionTileThemeData(
        shape: Border(),
        collapsedShape: Border(),
        tilePadding: EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        childrenPadding: EdgeInsets.fromLTRB(14, 0, 14, 12),
        iconColor: darkTextSecondary,
        collapsedIconColor: darkTextSecondary,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: darkSurfaceCard,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: Color(0xFF475569),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: darkSurfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: darkBorderColor),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: darkSurfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusXl),
          side: const BorderSide(color: darkBorderColor),
        ),
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: darkTextPrimary,
        ),
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: darkTextSecondary,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: darkSurfaceElevated,
        contentTextStyle: const TextStyle(
          fontSize: 13.5,
          color: darkTextPrimary,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: const BorderSide(color: darkBorderColor),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      listTileTheme: const ListTileThemeData(
        minTileHeight: minTouchTargetSize,
        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        textColor: darkTextPrimary,
        iconColor: darkTextSecondary,
      ),
      dividerTheme: const DividerThemeData(
        color: darkBorderColor,
        thickness: 1,
        space: 1,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: darkSurfaceCard,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        indicatorColor: Colors.transparent,
        indicatorShape: const RoundedRectangleBorder(),
        overlayColor: const WidgetStatePropertyAll<Color>(Colors.transparent),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        height: 62,
        iconTheme: WidgetStateProperty.resolveWith((Set<WidgetState> states) {
          final bool isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: isSelected ? 23 : 22,
            color: isSelected ? darkPrimaryEmerald : darkTextSecondary,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (Set<WidgetState> states) {
            final bool isSelected = states.contains(WidgetState.selected);
            return textTheme.labelSmall?.copyWith(
                  fontSize: 11,
                  letterSpacing: -0.1,
                  height: 1.15,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? darkPrimaryEmerald : darkTextSecondary,
                ) ??
                TextStyle(
                  fontSize: 11,
                  letterSpacing: -0.1,
                  height: 1.15,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? darkPrimaryEmerald : darkTextSecondary,
                );
          },
        ),
      ),
    );
  }
}
