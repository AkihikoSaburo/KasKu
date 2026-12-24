import 'package:material_ui/material_ui.dart';

/// Satu sumber tema untuk seluruh aplikasi (terang + gelap).
///
/// Warna "brand" TIDAK di-hardcode: [light]/[dark] menerima `ColorScheme`
/// dinamis dari wallpaper (Android 12+, lewat `DynamicColorBuilder` di
/// `app.dart`). Kalau tidak ada, dipakai fallback dari [seed].
///
/// Warna yang sengaja tetap (bahaya, pemasukan, peringatan) ada di
/// [KasKuColors]; warna kategori ada di `lib/utils/category_colors.dart`.
class AppTheme {
  AppTheme._();

  /// Seed fallback: indigo desain v2.
  static const Color seed = Color(0xFF4F46E5);

  static const String fontFamily = 'PlusJakartaSans';

  static ThemeData light([ColorScheme? dynamicScheme]) =>
      _build(_scheme(dynamicScheme, Brightness.light));
  static ThemeData dark([ColorScheme? dynamicScheme]) =>
      _build(_scheme(dynamicScheme, Brightness.dark));

  static ColorScheme _scheme(ColorScheme? dynamicScheme, Brightness b) =>
      dynamicScheme ?? ColorScheme.fromSeed(seedColor: seed, brightness: b);

  /// Skala huruf — HANYA ukuran genap (10–40). Semua 15 gaya M3 diisi
  /// supaya tidak ada default ganjil (mis. labelSmall 11, displayLarge 57).
  static const TextTheme _textTheme = TextTheme(
    displayLarge: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, height: 1.2, letterSpacing: -0.8),
    displayMedium: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, height: 1.2, letterSpacing: -0.8),
    displaySmall: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.25, letterSpacing: -0.4),
    headlineLarge: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.25, letterSpacing: -0.4),
    headlineMedium: TextStyle(fontSize: 28, fontWeight: FontWeight.w800, height: 1.25, letterSpacing: -0.4),
    headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.3, letterSpacing: -0.4),
    titleLarge: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, height: 1.3, letterSpacing: -0.2),
    titleMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, height: 1.35),
    titleSmall: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.4),
    bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, height: 1.5),
    bodyMedium: TextStyle(fontSize: 14, fontWeight: FontWeight.w500, height: 1.45),
    bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, height: 1.4),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, height: 1.4),
    labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, height: 1.35),
    labelSmall: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, height: 1.4),
  );

  /// [_textTheme] + font; dipakai di tema komponen (textStyle tombol, chip,
  /// AppBar) karena `ThemeData.fontFamily` hanya berlaku untuk `textTheme`.
  static final TextTheme _fontTextTheme =
      _textTheme.apply(fontFamily: fontFamily);

  static ThemeData _build(ColorScheme scheme) {
    final isDark = scheme.brightness == Brightness.dark;
    // Terang: latar abu lembut + kartu putih. Gelap: kartu sedikit lebih
    // terang dari latar (kalau tidak, kartu "tenggelam").
    final background = isDark ? scheme.surface : scheme.surfaceContainerLow;
    final card = isDark ? scheme.surfaceContainer : scheme.surfaceContainerLowest;
    const stadium = StadiumBorder();

    return ThemeData(
      colorScheme: scheme,
      fontFamily: fontFamily,
      textTheme: _textTheme,
      scaffoldBackgroundColor: background,
      // Geser + fade ala M3, tetap mendukung gestur kembali Android. Latar
      // disamakan dengan halaman supaya warnanya tidak berkedip saat transisi.
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          TargetPlatform.android:
              PredictiveBackPageTransitionsBuilder(fallbackColor: background),
        },
      ),
      extensions: [isDark ? KasKuColors.dark : KasKuColors.light],
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: _fontTextTheme.headlineSmall!.copyWith(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        color: card,
        elevation: 0,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.secondaryContainer,
        height: 72,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: stadium,
          textStyle: _fontTextTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(64, 48),
          shape: stadium,
          textStyle: _fontTextTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: _fontTextTheme.labelLarge),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.secondaryContainer,
          textStyle: _fontTextTheme.labelLarge,
        ),
      ),
      chipTheme: ChipThemeData(
        shape: stadium,
        side: BorderSide(color: scheme.outlineVariant),
        labelStyle: _fontTextTheme.labelLarge,
        showCheckmark: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: card,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: card,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      dividerTheme: DividerThemeData(color: scheme.outlineVariant, space: 1),
      snackBarTheme:
          const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }
}

/// Warna semantik yang sengaja TIDAK ikut warna dinamis (REDESIGN_HANDOFF §4).
///
/// `danger`/`income` dipakai untuk isian (bar, ikon, titik). Untuk TEKS pakai
/// `dangerText`/`incomeText`, yang lebih gelap di mode terang agar kontras
/// minimal 4,5:1 (mis. merah di atas `dangerHighlight`).
@immutable
class KasKuColors extends ThemeExtension<KasKuColors> {
  const KasKuColors({
    required this.danger,
    required this.dangerText,
    required this.onDanger,
    required this.dangerContainer,
    required this.dangerBorder,
    required this.dangerHighlight,
    required this.dangerWithinLimit,
    required this.income,
    required this.incomeText,
    required this.incomeContainer,
    required this.warningText,
    required this.warningIcon,
    required this.warningContainer,
    required this.warningBorder,
  });

  /// Merah "lewat anggaran" untuk isian/ikon.
  final Color danger;
  final Color dangerText;
  /// Teks di atas isian [danger] (mis. badge "162%").
  final Color onDanger;
  /// Latar lingkaran ikon peringatan.
  final Color dangerContainer;
  /// Garis kartu peringatan dan pemisah antar kategori.
  final Color dangerBorder;
  /// Sorotan baris/blok kategori yang lewat anggaran.
  final Color dangerHighlight;
  /// Bagian bar mini yang masih di dalam batas.
  final Color dangerWithinLimit;
  final Color income;
  final Color incomeText;
  final Color incomeContainer;
  /// Tagihan terlambat.
  final Color warningText;
  final Color warningIcon;
  final Color warningContainer;
  /// Garis tepi kartu tagihan terlambat.
  final Color warningBorder;

  static const light = KasKuColors(
    danger: Color(0xFFE11D48),
    dangerText: Color(0xFFBE123C),
    onDanger: Color(0xFFFFFFFF),
    dangerContainer: Color(0xFFFFE4E6),
    dangerBorder: Color(0xFFFECDD3),
    dangerHighlight: Color(0xFFFFF1F2),
    dangerWithinLimit: Color(0xFFFDA4AF),
    income: Color(0xFF16A34A),
    incomeText: Color(0xFF15803D),
    incomeContainer: Color(0xFFDCFCE7),
    warningText: Color(0xFF92400E),
    warningIcon: Color(0xFFB45309),
    warningContainer: Color(0xFFFEF3C7),
    warningBorder: Color(0xFFFCD34D),
  );

  static const dark = KasKuColors(
    danger: Color(0xFFFB7185),
    dangerText: Color(0xFFFB7185),
    onDanger: Color(0xFF4C0519),
    dangerContainer: Color(0xFF4C0519),
    dangerBorder: Color(0xFF881337),
    dangerHighlight: Color(0xFF3A0F1C),
    dangerWithinLimit: Color(0xFF9F1239),
    income: Color(0xFF4ADE80),
    incomeText: Color(0xFF4ADE80),
    incomeContainer: Color(0xFF0B3B1E),
    warningText: Color(0xFFFCD34D),
    warningIcon: Color(0xFFFBBF24),
    warningContainer: Color(0xFF422006),
    warningBorder: Color(0xFF854D0E),
  );

  /// Selalu ada (dipasang di [AppTheme]); fallback ke [light] untuk widget
  /// yang di-test tanpa tema aplikasi.
  static KasKuColors of(BuildContext context) =>
      Theme.of(context).extension<KasKuColors>() ??
      (Theme.of(context).brightness == Brightness.dark ? dark : light);

  @override
  KasKuColors copyWith({
    Color? danger,
    Color? dangerText,
    Color? onDanger,
    Color? dangerContainer,
    Color? dangerBorder,
    Color? dangerHighlight,
    Color? dangerWithinLimit,
    Color? income,
    Color? incomeText,
    Color? incomeContainer,
    Color? warningText,
    Color? warningIcon,
    Color? warningContainer,
    Color? warningBorder,
  }) =>
      KasKuColors(
        danger: danger ?? this.danger,
        dangerText: dangerText ?? this.dangerText,
        onDanger: onDanger ?? this.onDanger,
        dangerContainer: dangerContainer ?? this.dangerContainer,
        dangerBorder: dangerBorder ?? this.dangerBorder,
        dangerHighlight: dangerHighlight ?? this.dangerHighlight,
        dangerWithinLimit: dangerWithinLimit ?? this.dangerWithinLimit,
        income: income ?? this.income,
        incomeText: incomeText ?? this.incomeText,
        incomeContainer: incomeContainer ?? this.incomeContainer,
        warningText: warningText ?? this.warningText,
        warningIcon: warningIcon ?? this.warningIcon,
        warningContainer: warningContainer ?? this.warningContainer,
        warningBorder: warningBorder ?? this.warningBorder,
      );

  @override
  KasKuColors lerp(KasKuColors? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return KasKuColors(
      danger: l(danger, other.danger),
      dangerText: l(dangerText, other.dangerText),
      onDanger: l(onDanger, other.onDanger),
      dangerContainer: l(dangerContainer, other.dangerContainer),
      dangerBorder: l(dangerBorder, other.dangerBorder),
      dangerHighlight: l(dangerHighlight, other.dangerHighlight),
      dangerWithinLimit: l(dangerWithinLimit, other.dangerWithinLimit),
      income: l(income, other.income),
      incomeText: l(incomeText, other.incomeText),
      incomeContainer: l(incomeContainer, other.incomeContainer),
      warningText: l(warningText, other.warningText),
      warningIcon: l(warningIcon, other.warningIcon),
      warningContainer: l(warningContainer, other.warningContainer),
      warningBorder: l(warningBorder, other.warningBorder),
    );
  }
}
