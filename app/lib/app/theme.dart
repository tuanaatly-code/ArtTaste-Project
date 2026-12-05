import 'package:material_ui/material_ui.dart';

abstract final class ArtTasteColors {
  static const ink = Color(0xFF211C18);
  static const paper = Color(0xFFF7F1E7);
  static const surface = Color(0xFFFFFCF6);
  static const accent = Color(0xFFB55239);
  static const muted = Color(0xFF72675C);
  static const line = Color(0xFFE4D9CA);
  static const newToArtTasteOutline = Color(0xFFB7A18D);
  static const beyondFamiliarOutline = Color(0xFF94A095);
}

Color? discoveryOutlineForSection(String? sectionId) {
  return switch (sectionId) {
    'new_to_arttaste' => ArtTasteColors.newToArtTasteOutline,
    'beyond_familiar' => ArtTasteColors.beyondFamiliarOutline,
    _ => null,
  };
}

ThemeData buildArtTasteTheme() {
  final colorScheme =
      ColorScheme.fromSeed(
        seedColor: ArtTasteColors.accent,
        brightness: Brightness.light,
        surface: ArtTasteColors.surface,
      ).copyWith(
        primary: ArtTasteColors.ink,
        onPrimary: ArtTasteColors.paper,
        secondary: ArtTasteColors.accent,
        onSecondary: Colors.white,
        surface: ArtTasteColors.surface,
        onSurface: ArtTasteColors.ink,
        outline: ArtTasteColors.line,
      );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: ArtTasteColors.paper,
  );

  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      displayLarge: base.textTheme.displayLarge?.copyWith(
        fontSize: 56,
        height: 1.02,
        fontWeight: FontWeight.w600,
        letterSpacing: -1.6,
        color: ArtTasteColors.ink,
      ),
      displaySmall: base.textTheme.displaySmall?.copyWith(
        fontSize: 36,
        height: 1.08,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.8,
        color: ArtTasteColors.ink,
      ),
      headlineSmall: base.textTheme.headlineSmall?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        color: ArtTasteColors.ink,
      ),
      titleMedium: base.textTheme.titleMedium?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: ArtTasteColors.ink,
      ),
      bodyLarge: base.textTheme.bodyLarge?.copyWith(
        fontSize: 16,
        height: 1.55,
        color: ArtTasteColors.ink,
      ),
      bodyMedium: base.textTheme.bodyMedium?.copyWith(
        fontSize: 14,
        height: 1.5,
        color: ArtTasteColors.muted,
      ),
      labelLarge: base.textTheme.labelLarge?.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.4,
      ),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: ArtTasteColors.paper,
      foregroundColor: ArtTasteColors.ink,
      elevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: ArtTasteColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: const TextStyle(color: ArtTasteColors.muted),
      hintStyle: const TextStyle(color: ArtTasteColors.muted),
      prefixIconColor: ArtTasteColors.muted,
      suffixIconColor: ArtTasteColors.muted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: ArtTasteColors.line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: ArtTasteColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: ArtTasteColors.accent, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: colorScheme.error, width: 1.4),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: ArtTasteColors.ink,
        foregroundColor: ArtTasteColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: ArtTasteColors.accent,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    cardTheme: CardThemeData(
      color: ArtTasteColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: ArtTasteColors.line),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: ArtTasteColors.line,
      thickness: 1,
      space: 1,
    ),
  );
}
