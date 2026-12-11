import 'package:flutter/material.dart';

/// Uygulamanın görünümü: eski iPhone "Sesli Kontrol" gibi (iOS'un kendi düzeni). Açık gri zemin üzerinde beyaz, yuvarlak köşeli
/// gruplar; mavi düğmeler ve bağlantılar; ortalanmış kısa başlık, sağ üstte "Ayarlar". Açık ve koyu (gece) tema.
/// Sınav ve Eğitim aynı renkle görünür (Sesli Kontrol'deki gibi tek mavi).
class AppTheme {
  /// iOS mavisi (systemBlue).
  static const Color seed = Color(0xFF007AFF);

  /// Eski adlar (bölüm renkleri): ikisi de Sesli Kontrol mavisidir.
  static const Color sinav = seed;
  static const Color egitim = seed;

  /// iOS sistem renkleri (açık / koyu).
  static const Color blueDark = Color(0xFF0A84FF);
  static const Color green = Color(0xFF34C759);
  static const Color red = Color(0xFFFF3B30);
  static const Color redDark = Color(0xFFFF453A);
  static const Color groupedLight = Color(0xFFF2F2F7);
  static const Color cellDark = Color(0xFF1C1C1E);
  static const Color separatorLight = Color(0xFFC6C6C8);
  static const Color separatorDark = Color(0xFF38383A);
  static const Color secondaryLight = Color(0xFF8A8A8E);
  static const Color secondaryDark = Color(0xFF98989F);
  static const Color fillLight = Color(0xFFE9E9EB);
  static const Color fillDark = Color(0xFF2C2C2E);

  static ThemeData light() => _build(Brightness.light);
  static ThemeData dark() => _build(Brightness.dark);

  /// Bir bölümün teması (eski çağrılar için; renk Sesli Kontrol mavisidir).
  static ThemeData module(Brightness brightness, Color color) => _build(brightness);

  static ThemeData _build(Brightness brightness) {
    final light = brightness == Brightness.light;
    final blue = light ? seed : blueDark;
    final background = light ? groupedLight : Colors.black;
    final cell = light ? Colors.white : cellDark;
    final label = light ? Colors.black : Colors.white;
    final secondary = light ? secondaryLight : secondaryDark;
    final separator = light ? separatorLight : separatorDark;
    final fill = light ? fillLight : fillDark;
    final error = light ? red : redDark;
    final scheme = ColorScheme.fromSeed(seedColor: seed, brightness: brightness).copyWith(
      primary: blue,
      onPrimary: Colors.white,
      primaryContainer: light ? const Color(0xFFE5F1FF) : const Color(0xFF0A2A4D),
      onPrimaryContainer: light ? const Color(0xFF0040DD) : const Color(0xFFB8DAFF),
      secondary: blue,
      onSecondary: Colors.white,
      secondaryContainer: fill,
      onSecondaryContainer: label,
      tertiary: green,
      surface: cell,
      onSurface: label,
      onSurfaceVariant: secondary,
      surfaceContainerLowest: cell,
      surfaceContainerLow: cell,
      surfaceContainer: cell,
      surfaceContainerHigh: light ? const Color(0xFFF7F7F8) : const Color(0xFF242426),
      surfaceContainerHighest: fill,
      outline: separator,
      outlineVariant: light ? const Color(0xFFD1D1D6) : const Color(0xFF3A3A3C),
      error: error,
      onError: Colors.white,
      errorContainer: light ? const Color(0xFFFFE5E3) : const Color(0xFF3B1412),
      onErrorContainer: light ? const Color(0xFFC4211A) : const Color(0xFFFFB4AE),
      surfaceTint: Colors.transparent,
    );
    final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);
    final t = base.textTheme;
    // iOS yazı büyüklükleri: başlık 17 kalın, gövde 17/15, dipnot 13
    final text = t.copyWith(
      headlineSmall: t.headlineSmall?.copyWith(fontSize: 24, fontWeight: FontWeight.w700, letterSpacing: 0),
      titleLarge: t.titleLarge?.copyWith(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: 0),
      titleMedium: t.titleMedium?.copyWith(fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: 0),
      titleSmall: t.titleSmall?.copyWith(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0),
      bodyLarge: t.bodyLarge?.copyWith(fontSize: 17, height: 1.35, letterSpacing: 0),
      bodyMedium: t.bodyMedium?.copyWith(fontSize: 15, height: 1.35, letterSpacing: 0),
      bodySmall: t.bodySmall?.copyWith(fontSize: 13, height: 1.3, letterSpacing: 0, color: secondary),
      labelLarge: t.labelLarge?.copyWith(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0),
      labelMedium: t.labelMedium?.copyWith(fontSize: 13, letterSpacing: 0),
      labelSmall: t.labelSmall?.copyWith(fontSize: 12, letterSpacing: 0),
    );
    final radius = BorderRadius.circular(10);
    const buttonPadding = EdgeInsets.symmetric(horizontal: 16, vertical: 12);

    return base.copyWith(
      scaffoldBackgroundColor: background,
      canvasColor: background,
      textTheme: text,
      appBarTheme: AppBarTheme(
        backgroundColor: background,
        foregroundColor: label,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        toolbarHeight: 50,
        titleTextStyle: text.titleMedium?.copyWith(color: label),
        iconTheme: IconThemeData(color: blue),
        actionsIconTheme: IconThemeData(color: blue),
        shape: Border(bottom: BorderSide(color: separator, width: 0.5)),
      ),
      cardTheme: CardThemeData(
        color: cell,
        elevation: 0,
        margin: EdgeInsets.zero,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: light ? groupedLight : fill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: blue, width: 1.2)),
        helperStyle: text.bodySmall,
        hintStyle: text.bodyMedium?.copyWith(color: secondary),
      ),
      // Sesli Kontrol düğmeleri: ana düğme dolu mavi, ötekiler açık gri zemin üzerinde mavi yazı
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: blue,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: radius),
          padding: buttonPadding,
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: blue,
          side: BorderSide.none,
          shape: RoundedRectangleBorder(borderRadius: radius),
          padding: buttonPadding,
          textStyle: text.labelLarge,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: blue,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: radius),
          padding: buttonPadding,
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: blue, textStyle: text.labelLarge?.copyWith(fontWeight: FontWeight.w400, fontSize: 17)),
      ),
      iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: blue)),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: blue,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? green : fill),
        trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? blue : null),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      radioTheme: RadioThemeData(fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? blue : secondary)),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.selected) ? (light ? Colors.white : const Color(0xFF636366)) : fill),
          foregroundColor: WidgetStatePropertyAll(label),
          side: WidgetStatePropertyAll(BorderSide(color: light ? const Color(0xFFD1D1D6) : separator)),
          shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        backgroundColor: fill,
        selectedColor: scheme.primaryContainer,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        side: BorderSide.none,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: blue,
        textColor: label,
        titleTextStyle: text.bodyLarge?.copyWith(color: label),
        subtitleTextStyle: text.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: secondary,
        collapsedIconColor: secondary,
        textColor: label,
        collapsedTextColor: label,
      ),
      dividerTheme: DividerThemeData(color: separator, space: 1, thickness: 0.5),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: blue),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: light ? const Color(0xF21C1C1E) : const Color(0xF23A3A3C),
        contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: cell,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomSheetTheme: BottomSheetThemeData(backgroundColor: background, surfaceTintColor: Colors.transparent),
      popupMenuTheme: PopupMenuThemeData(color: cell, surfaceTintColor: Colors.transparent),
    );
  }
}
