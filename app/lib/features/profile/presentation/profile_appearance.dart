import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../domain/profile_design.dart';

Color profileAccentColor(String id) {
  return switch (id) {
    ProfileAccents.cool => const Color(0xFF4F758B),
    ProfileAccents.pastel => const Color(0xFFE0B8C8),
    ProfileAccents.dark => const Color(0xFF2D2A27),
    ProfileAccents.neutral => const Color(0xFF9A8F80),
    _ => ArtTasteColors.accent,
  };
}

/// Page background for a template, tinted by the selected palette.
///
/// Every palette produces a distinct value while retaining each template's
/// base paper identity. The tint is deliberately restrained; headers, rules,
/// icon containers, and bands carry the stronger accent.
Color profileBackgroundColor(String templateId, String accentId) {
  final base = switch (templateId) {
    ProfileTemplates.artJournal => const Color(0xFFF3EBDD),
    ProfileTemplates.vintageMuseum => const Color(0xFFF3E9D6),
    ProfileTemplates.colorfulScrapbook => const Color(0xFFFDF1EE),
    ProfileTemplates.modernCurator => const Color(0xFFEFEAE2),
    _ => ArtTasteColors.paper,
  };
  return Color.lerp(base, profileAccentColor(accentId), 0.09)!;
}

/// Accent color suitable for text/icons on a light paper surface.
Color profileAccentOnLight(String id) {
  final accent = profileAccentColor(id);
  if (_contrast(accent, ArtTasteColors.paper) >= 4.5) return accent;
  return switch (id) {
    ProfileAccents.pastel => const Color(0xFF7A4D5E),
    ProfileAccents.neutral => const Color(0xFF60584D),
    _ => ArtTasteColors.ink,
  };
}

/// Accent color suitable for text/icons on the dark Modern Curator panel.
Color profileAccentOnDark(String id) {
  final accent = profileAccentColor(id);
  if (_contrast(accent, ArtTasteColors.ink) >= 3) return accent;
  return ArtTasteColors.paper;
}

/// Accent surface used for filled colorful panels.
///
/// The two mid-tone accents need a small amount of darkening to carry paper
/// text at normal body size; otherwise retain the palette's true color.
Color profileAccentSurface(String id) {
  final accent = profileAccentColor(id);
  if (profileOnAccent(id) == ArtTasteColors.paper &&
      _contrast(accent, ArtTasteColors.paper) < 4.5) {
    return Color.lerp(accent, Colors.black, 0.12)!;
  }
  return accent;
}

/// Highest-contrast foreground for a surface filled with the accent color.
Color profileOnAccent(String id) {
  final accent = profileAccentColor(id);
  return _contrast(ArtTasteColors.ink, accent) >=
          _contrast(ArtTasteColors.paper, accent)
      ? ArtTasteColors.ink
      : ArtTasteColors.paper;
}

double _contrast(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter = firstLuminance > secondLuminance
      ? firstLuminance
      : secondLuminance;
  final darker = firstLuminance > secondLuminance
      ? secondLuminance
      : firstLuminance;
  return (lighter + 0.05) / (darker + 0.05);
}
