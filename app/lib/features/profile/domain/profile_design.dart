const maxFeaturedArtworks = 6;

abstract final class ProfileTemplates {
  static const minimalGallery = 'minimal_gallery';
  static const artJournal = 'art_journal';
  static const vintageMuseum = 'vintage_museum';
  static const colorfulScrapbook = 'colorful_scrapbook';
  static const modernCurator = 'modern_curator';

  static const all = [
    minimalGallery,
    artJournal,
    vintageMuseum,
    colorfulScrapbook,
    modernCurator,
  ];

  static String label(String id) {
    return switch (id) {
      minimalGallery => 'Minimal Gallery',
      artJournal => 'Art Journal',
      vintageMuseum => 'Vintage Museum',
      colorfulScrapbook => 'Colorful Scrapbook',
      modernCurator => 'Modern Curator',
      _ => 'Minimal Gallery',
    };
  }

  static String description(String id) {
    return switch (id) {
      minimalGallery => 'Clean lines, generous space, and a quiet grid.',
      artJournal => 'Layered images, handwritten-feeling accents, and notes.',
      vintageMuseum => 'Warm paper, classical framing, and centered type.',
      colorfulScrapbook => 'Playful color blocks and collected-art energy.',
      modernCurator => 'Bold type, dark accents, and a curated strip.',
      _ => 'Clean lines, generous space, and a quiet grid.',
    };
  }
}

abstract final class ProfileAccents {
  static const warm = 'warm';
  static const cool = 'cool';
  static const pastel = 'pastel';
  static const dark = 'dark';
  static const neutral = 'neutral';

  static const all = [warm, cool, pastel, dark, neutral];

  static String label(String id) {
    return switch (id) {
      warm => 'Warm',
      cool => 'Cool',
      pastel => 'Pastel',
      dark => 'Dark',
      neutral => 'Neutral',
      _ => 'Warm',
    };
  }
}

class ProfileDesign {
  const ProfileDesign({
    required this.templateId,
    required this.accentId,
    required this.featuredArtworkIds,
  });

  static const defaults = ProfileDesign(
    templateId: ProfileTemplates.minimalGallery,
    accentId: ProfileAccents.warm,
    featuredArtworkIds: [],
  );

  factory ProfileDesign.fromMap(Map<String, Object?>? data) {
    final template = data?['templateId'];
    final accent = data?['accentId'];
    final featured = data?['featuredArtworkIds'];
    return ProfileDesign(
      templateId: ProfileTemplates.all.contains(template)
          ? template as String
          : ProfileTemplates.minimalGallery,
      accentId: ProfileAccents.all.contains(accent)
          ? accent as String
          : ProfileAccents.warm,
      featuredArtworkIds: (featured as List?)
              ?.whereType<String>()
              .toSet()
              .take(maxFeaturedArtworks)
              .toList() ??
          const [],
    );
  }

  final String templateId;
  final String accentId;
  final List<String> featuredArtworkIds;

  ProfileDesign copyWith({
    String? templateId,
    String? accentId,
    List<String>? featuredArtworkIds,
  }) {
    return ProfileDesign(
      templateId: templateId ?? this.templateId,
      accentId: accentId ?? this.accentId,
      featuredArtworkIds: featuredArtworkIds ??
          List<String>.from(this.featuredArtworkIds),
    );
  }

  bool get isDefault =>
      templateId == ProfileTemplates.minimalGallery &&
      accentId == ProfileAccents.warm &&
      featuredArtworkIds.isEmpty;

  @override
  bool operator ==(Object other) {
    return other is ProfileDesign &&
        other.templateId == templateId &&
        other.accentId == accentId &&
        _sameList(other.featuredArtworkIds, featuredArtworkIds);
  }

  @override
  int get hashCode => Object.hash(
    templateId,
    accentId,
    Object.hashAll(featuredArtworkIds),
  );

  Map<String, Object?> toMap() {
    return {
      'templateId': templateId,
      'accentId': accentId,
      'featuredArtworkIds': List<String>.from(featuredArtworkIds),
    };
  }
}

bool _sameList(List<String> left, List<String> right) {
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}
