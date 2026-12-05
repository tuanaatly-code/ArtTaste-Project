import 'user_profile.dart';

/// A deterministic, preference-based identity. It describes the current
/// selections only and never infers personality or percentages.
class ArtTasteIdentity {
  const ArtTasteIdentity({
    required this.id,
    required this.title,
    required this.description,
  });

  final String id;
  final String title;
  final String description;
}

ArtTasteIdentity identifyArtTaste(UserPreferences preferences) {
  final movements = preferences.movements.toSet();
  final types = preferences.artworkTypes.toSet();
  final colors = preferences.colors.toSet();
  final themes = preferences.themes.toSet();
  final periods = preferences.periods.toSet();

  final activeCategories = [
    movements,
    types,
    colors,
    themes,
    periods,
  ].where((values) => values.isNotEmpty).length;
  final totalSelections =
      movements.length +
      types.length +
      colors.length +
      themes.length +
      periods.length;

  if (totalSelections == 0 || activeCategories == 0) {
    return const ArtTasteIdentity(
      id: 'curious_beginner',
      title: 'The Curious Beginner',
      description:
          'Your ArtTaste is just beginning; a few selections will reveal its direction.',
    );
  }

  // Breadth is measured by how many different preference dimensions are
  // represented, not by raw option counts across categories with different
  // numbers of choices.
  if (activeCategories >= 4) {
    return const ArtTasteIdentity(
      id: 'eclectic_explorer',
      title: 'The Eclectic Explorer',
      description:
          'Your taste spans several movements, subjects and eras; you prefer a collection with range.',
    );
  }

  if (movements.contains('renaissance') || periods.contains('renaissance')) {
    return const ArtTasteIdentity(
      id: 'renaissance_romantic',
      title: 'The Renaissance Romantic',
      description:
          'You are drawn to Renaissance balance, classical subjects and measured compositions.',
    );
  }

  if (themes.contains('nature') || themes.contains('landscape')) {
    return const ArtTasteIdentity(
      id: 'nature_seeker',
      title: 'The Nature Seeker',
      description:
          'Landscapes, natural forms and open-air scenes are central to your current taste.',
    );
  }

  if (movements.contains('abstract_art') || themes.contains('abstract')) {
    return const ArtTasteIdentity(
      id: 'abstract_thinker',
      title: 'The Abstract Thinker',
      description:
          'You gravitate toward abstraction and work that rewards looking beyond recognizable subjects.',
    );
  }

  final movementIdentity = _movementIdentity(movements);
  if (movementIdentity != null) return movementIdentity;

  if (colors.isNotEmpty && movements.isEmpty && themes.isEmpty) {
    return const ArtTasteIdentity(
      id: 'color_dreamer',
      title: 'The Color Dreamer',
      description:
          'Color and atmosphere are your strongest entry points into a work.',
    );
  }

  if (activeCategories >= 3) {
    return const ArtTasteIdentity(
      id: 'open_minded_explorer',
      title: 'The Open-Minded Explorer',
      description:
          'You are gathering signals across several directions and keeping your options open.',
    );
  }

  return const ArtTasteIdentity(
    id: 'open_minded_explorer',
    title: 'The Open-Minded Explorer',
    description:
        'Your selections point in a few directions; your ArtTaste is open to discovery.',
  );
}

ArtTasteIdentity? _movementIdentity(Set<String> movements) {
  if (movements.length != 1) return null;
  return switch (movements.single) {
    'impressionism' || 'post_impressionism' => const ArtTasteIdentity(
      id: 'light_chaser',
      title: 'The Light Chaser',
      description:
          'You respond to light, atmosphere and the Impressionist approach to everyday scenes.',
    ),
    'surrealism' => const ArtTasteIdentity(
      id: 'dreamlike_wanderer',
      title: 'The Dreamlike Wanderer',
      description:
          'Uncanny, dreamlike and symbolic images are what pull you into a work.',
    ),
    'cubism' => const ArtTasteIdentity(
      id: 'shape_shifter',
      title: 'The Shape Shifter',
      description:
          'You are interested in fractured forms, geometry and multiple viewpoints.',
    ),
    'expressionism' => const ArtTasteIdentity(
      id: 'emotional_expressionist',
      title: 'The Emotional Expressionist',
      description:
          'Bold feeling, gesture and psychological intensity guide your eye.',
    ),
    'baroque' => const ArtTasteIdentity(
      id: 'dramatic_classicist',
      title: 'The Dramatic Classicist',
      description:
          'You are drawn to drama, contrast and the theatricality of the Baroque.',
    ),
    'contemporary_art' => const ArtTasteIdentity(
      id: 'contemporary_curator',
      title: 'The Contemporary Curator',
      description:
          'You are curious about contemporary practices and new ways of making.',
    ),
    _ => null,
  };
}

String artTasteLabel(String value) {
  const labels = <String, String>{
    'impressionism': 'Impressionism',
    'post_impressionism': 'Post-Impressionism',
    'surrealism': 'Surrealism',
    'cubism': 'Cubism',
    'expressionism': 'Expressionism',
    'abstract_art': 'Abstract Art',
    'baroque': 'Baroque',
    'renaissance': 'Renaissance',
    'contemporary_art': 'Contemporary Art',
    'painting': 'Painting',
    'photography': 'Photography',
    'sculpture': 'Sculpture',
    'digital_art': 'Digital Art',
    'drawing': 'Drawing',
    'printmaking': 'Printmaking',
    'warm': 'Warm',
    'cool': 'Cool',
    'pastel': 'Pastel',
    'dark': 'Dark',
    'neutral': 'Neutral',
    'nature': 'Nature',
    'portrait': 'Portrait',
    'architecture': 'Architecture',
    'landscape': 'Landscape',
    'abstract': 'Abstract',
    'mythology': 'Mythology',
    'everyday_life': 'Everyday Life',
    '19th_century': '19th Century',
    'modern': 'Modern',
    'contemporary': 'Contemporary',
  };
  return labels[value] ??
      value
          .split('_')
          .map((word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}')
          .join(' ');
}
