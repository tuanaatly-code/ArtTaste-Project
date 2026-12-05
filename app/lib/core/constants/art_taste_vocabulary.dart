abstract final class ArtTasteVocabulary {
  static const int schemaVersion = 1;
  static const int preferencesVersion = 1;

  static const List<String> movements = [
    'impressionism',
    'post_impressionism',
    'surrealism',
    'cubism',
    'expressionism',
    'abstract_art',
    'baroque',
    'renaissance',
    'contemporary_art',
  ];

  static const List<String> artworkTypes = [
    'painting',
    'photography',
    'sculpture',
    'digital_art',
    'drawing',
    'printmaking',
  ];

  static const List<String> colors = [
    'warm',
    'cool',
    'pastel',
    'dark',
    'neutral',
  ];

  static const List<String> themes = [
    'nature',
    'portrait',
    'architecture',
    'landscape',
    'abstract',
    'mythology',
    'everyday_life',
  ];

  static const List<String> periods = [
    'renaissance',
    'baroque',
    '19th_century',
    'modern',
    'contemporary',
  ];

  static const List<String> preferenceKeys = [
    'movements',
    'artworkTypes',
    'colors',
    'themes',
    'periods',
    'version',
  ];
}
