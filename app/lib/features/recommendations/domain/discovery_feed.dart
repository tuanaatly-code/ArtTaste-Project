import '../../catalog/domain/artwork.dart';
import '../../profile/domain/user_profile.dart';
import '../domain/recommendation.dart';

class DiscoveryItem {
  const DiscoveryItem({
    required this.artwork,
    required this.explanation,
    this.fallback = false,
  });

  final Artwork artwork;
  final String explanation;
  final bool fallback;
}

class DiscoverySection {
  const DiscoverySection({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.items,
    this.emptyMessage,
  });

  final String id;
  final String title;
  final String subtitle;
  final List<DiscoveryItem> items;
  final String? emptyMessage;
}

class DiscoveryFeed {
  const DiscoveryFeed(this.sections);

  final List<DiscoverySection> sections;

  bool get isEmpty => sections.every((section) => section.items.isEmpty);
}

const maxForYouItems = 12;
const maxDiscoverySectionItems = 6;

/// Builds independent discovery sections from the single catalog already
/// loaded by Home and the existing personalized recommendation response.
///
/// This is intentionally deterministic and metadata-only. It never invents
/// movement, theme, color, source, or artist-status values.
DiscoveryFeed buildDiscoveryFeed({
  required List<Artwork> catalog,
  required List<Recommendation> recommendations,
  required UserPreferences preferences,
  required Set<String> dislikedIds,
  required Set<String> hiddenIds,
  List<String> excludedTypes = const <String>[],
  int minFeelingItems = 3,
}) {
  final visibleCatalog = catalog
      .where((artwork) => !excludedTypes.contains(artwork.artworkType))
      .toList();
  final byId = <String, Artwork>{
    for (final artwork in visibleCatalog) artwork.artworkId: artwork,
  };
  final used = <String>{...dislikedIds, ...hiddenIds};
  final sections = <DiscoverySection>[];

  final forYou = <DiscoveryItem>[];
  for (final recommendation in recommendations) {
    final artwork = byId[recommendation.artworkId];
    if (artwork == null ||
        used.contains(artwork.artworkId) ||
        excludedTypes.contains(artwork.artworkType)) {
      continue;
    }
    used.add(artwork.artworkId);
    forYou.add(
      DiscoveryItem(
        artwork: artwork,
        explanation: recommendation.explanation,
        fallback: recommendation.fallback,
      ),
    );
    if (forYou.length == maxForYouItems) break;
  }
  if (forYou.isNotEmpty) {
    sections.add(
      DiscoverySection(
        id: 'for_you',
        title: 'For You',
        subtitle: 'A personalized starting point, not a boundary.',
        items: List.unmodifiable(forYou),
      ),
    );
  }

  final newToArtTaste =
      visibleCatalog
          .where(
            (artwork) =>
                artwork.sourceType != null &&
                artwork.sourceType != 'met_museum' &&
                !used.contains(artwork.artworkId),
          )
          .toList()
        ..sort(_byTitle);
  final newToArtTasteLimited = newToArtTaste
      .take(maxDiscoverySectionItems)
      .toList();
  if (newToArtTasteLimited.isNotEmpty) {
    used.addAll(newToArtTasteLimited.map((artwork) => artwork.artworkId));
    sections.add(
      DiscoverySection(
        id: 'new_to_arttaste',
        title: 'New to ArtTaste',
        subtitle: 'Independent and recently introduced catalog works.',
        items: List.unmodifiable([
          for (final artwork in newToArtTasteLimited)
            DiscoveryItem(
              artwork: artwork,
              explanation: 'New to ArtTaste · ${artwork.sourceMuseum}',
            ),
        ]),
      ),
    );
  }

  final beyond = _beyondFamiliar(
    visibleCatalog,
    preferences,
    used,
  ).take(maxDiscoverySectionItems).toList();
  if (beyond.isNotEmpty) {
    used.addAll(beyond.map((item) => item.artwork.artworkId));
    sections.add(
      DiscoverySection(
        id: 'beyond_familiar',
        title: 'Beyond the Familiar',
        subtitle: 'Connected to your taste through shared metadata.',
        items: List.unmodifiable(beyond),
      ),
    );
  }

  final feeling = _feelingSection(
    visibleCatalog,
    preferences,
    used,
    minFeelingItems,
  );
  if (feeling != null) {
    final feelingItems = feeling.items.take(maxDiscoverySectionItems).toList();
    if (feelingItems.isNotEmpty) {
      used.addAll(feelingItems.map((item) => item.artwork.artworkId));
      sections.add(
        DiscoverySection(
          id: feeling.id,
          title: feeling.title,
          subtitle: feeling.subtitle,
          items: List.unmodifiable(feelingItems),
        ),
      );
    }
  }

  if (visibleCatalog.isNotEmpty) {
    final hiddenGems = _hiddenGems(visibleCatalog, preferences, used);
    final hiddenSection = DiscoverySection(
      id: 'hidden_gems',
      title: 'Hidden Gems',
      subtitle:
          'Underrepresented works in our catalog, connected to your taste.',
      items: List.unmodifiable(hiddenGems),
      emptyMessage: hiddenGems.isEmpty
          ? 'No hidden gems yet. Add a few preferences or explore the '
                'other sections.'
          : null,
    );
    final forYouIndex = sections.indexWhere(
      (section) => section.id == 'for_you',
    );
    sections.insert(forYouIndex >= 0 ? forYouIndex + 1 : 0, hiddenSection);
  }

  return DiscoveryFeed(List.unmodifiable(sections));
}

List<DiscoveryItem> _hiddenGems(
  List<Artwork> catalog,
  UserPreferences preferences,
  Set<String> used,
) {
  final artistCounts = <String, int>{};
  final movementCounts = <String, int>{};
  for (final artwork in catalog) {
    artistCounts.update(
      artwork.artistId,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    final movement = artwork.artMovement;
    if (movement != null) {
      movementCounts.update(movement, (count) => count + 1, ifAbsent: () => 1);
    }
  }

  final candidates =
      <
        ({
          DiscoveryItem item,
          int relevance,
          double rarity,
          String artistId,
          String? movement,
          String sourceMuseum,
        })
      >[];
  for (final artwork in catalog) {
    if (used.contains(artwork.artworkId)) continue;
    final signals = _hiddenSignals(artwork, preferences);
    if (signals.isEmpty) continue;

    final artistCount = artistCounts[artwork.artistId] ?? 1;
    final movement = artwork.artMovement;
    final movementCount = movement == null ? 0 : movementCounts[movement] ?? 1;
    final independent =
        artwork.sourceType != null && artwork.sourceType != 'met_museum';
    final artistRare = artistCount <= 2;
    final movementRare = movementCount > 0 && movementCount <= 2;
    if (!artistRare && !movementRare && !independent) continue;

    final label = artistRare
        ? 'Underrepresented Artist'
        : movementRare
        ? 'Rare in Our Collection'
        : 'Unexpected Discovery';
    final rarity =
        (1 / artistCount) * 2 +
        (movementCount > 0 ? 1 / movementCount : 0) +
        (independent ? 0.35 : 0);
    candidates.add((
      item: DiscoveryItem(
        artwork: artwork,
        explanation: '$label · ${signals.join(', ')}',
      ),
      relevance: _hiddenRelevance(artwork, preferences),
      rarity: rarity,
      artistId: artwork.artistId,
      movement: movement,
      sourceMuseum: artwork.sourceMuseum,
    ));
  }

  candidates.sort((left, right) {
    final byRelevance = right.relevance.compareTo(left.relevance);
    if (byRelevance != 0) return byRelevance;
    final byRarity = right.rarity.compareTo(left.rarity);
    if (byRarity != 0) return byRarity;
    return _byTitle(left.item.artwork, right.item.artwork);
  });

  final selected = <DiscoveryItem>[];
  final selectedArtists = <String>{};
  final selectedMovements = <String, int>{};
  final selectedSources = <String, int>{};
  for (final candidate in candidates) {
    if (selected.length >= 6) break;
    if (selectedArtists.contains(candidate.artistId)) continue;
    if (candidate.movement != null &&
        (selectedMovements[candidate.movement] ?? 0) >= 2) {
      continue;
    }
    if ((selectedSources[candidate.sourceMuseum] ?? 0) >= 2) continue;

    selected.add(candidate.item);
    selectedArtists.add(candidate.artistId);
    final movement = candidate.movement;
    if (movement != null) {
      selectedMovements.update(
        movement,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    selectedSources.update(
      candidate.sourceMuseum,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
  }
  return selected;
}

int _hiddenRelevance(Artwork artwork, UserPreferences preferences) {
  var relevance = 0;
  if (artwork.artMovement != null &&
      preferences.movements.contains(artwork.artMovement)) {
    relevance += 3;
  }
  if (artwork.themes.any(preferences.themes.contains)) relevance += 3;
  if (artwork.colors.any(preferences.colors.contains)) relevance += 1;
  if (preferences.artworkTypes.contains(artwork.artworkType)) relevance += 1;
  if (artwork.historicalPeriod != null &&
      preferences.periods.contains(artwork.historicalPeriod)) {
    relevance += 1;
  }
  return relevance;
}

List<String> _hiddenSignals(Artwork artwork, UserPreferences preferences) {
  final signals = <String>[];
  if (artwork.artMovement != null &&
      preferences.movements.contains(artwork.artMovement)) {
    signals.add('movement: ${_humanize(artwork.artMovement!)}');
  }
  final themes = artwork.themes
      .where(preferences.themes.contains)
      .toSet()
      .toList();
  if (themes.isNotEmpty) {
    signals.add('theme: ${themes.map(_humanize).join(', ')}');
  }
  final colors = artwork.colors
      .where(preferences.colors.contains)
      .toSet()
      .toList();
  if (colors.isNotEmpty) {
    signals.add('color: ${colors.map(_humanize).join(', ')}');
  }
  if (preferences.artworkTypes.contains(artwork.artworkType)) {
    signals.add('medium: ${_humanize(artwork.artworkType)}');
  }
  if (artwork.historicalPeriod != null &&
      preferences.periods.contains(artwork.historicalPeriod)) {
    signals.add('period: ${_humanize(artwork.historicalPeriod!)}');
  }
  return signals;
}

List<DiscoveryItem> _beyondFamiliar(
  List<Artwork> catalog,
  UserPreferences preferences,
  Set<String> used,
) {
  final hasSignals =
      preferences.movements.isNotEmpty ||
      preferences.artworkTypes.isNotEmpty ||
      preferences.colors.isNotEmpty ||
      preferences.themes.isNotEmpty ||
      preferences.periods.isNotEmpty;
  if (!hasSignals) return const [];

  final candidates = <({DiscoveryItem item, int strength})>[];
  for (final artwork in catalog) {
    if (used.contains(artwork.artworkId)) continue;
    final signals = <String>[];
    final movementIsFamiliar =
        artwork.artMovement != null &&
        preferences.movements.contains(artwork.artMovement);
    if (movementIsFamiliar) continue;

    final sharedColors = artwork.colors
        .where(preferences.colors.contains)
        .toList();
    final sharedThemes = artwork.themes
        .where(preferences.themes.contains)
        .toList();
    if (sharedColors.isNotEmpty) {
      signals.add('color ${sharedColors.first}');
    }
    if (sharedThemes.isNotEmpty) {
      signals.add('theme ${sharedThemes.first}');
    }
    if (preferences.artworkTypes.contains(artwork.artworkType)) {
      signals.add('medium ${artwork.artworkType}');
    }
    if (artwork.historicalPeriod != null &&
        preferences.periods.contains(artwork.historicalPeriod)) {
      signals.add('period ${artwork.historicalPeriod}');
    }
    if (signals.isEmpty) continue;
    candidates.add((
      item: DiscoveryItem(
        artwork: artwork,
        explanation: 'A familiar thread: ${signals.join(', ')}',
      ),
      strength: signals.length,
    ));
  }
  candidates.sort((left, right) {
    final byStrength = right.strength.compareTo(left.strength);
    if (byStrength != 0) return byStrength;
    return _byTitle(left.item.artwork, right.item.artwork);
  });
  return candidates.map((candidate) => candidate.item).toList();
}

DiscoverySection? _feelingSection(
  List<Artwork> catalog,
  UserPreferences preferences,
  Set<String> used,
  int minimum,
) {
  final groups = <String, List<Artwork>>{};
  for (final artwork in catalog) {
    if (used.contains(artwork.artworkId)) continue;
    for (final theme in artwork.themes.toSet()) {
      groups.putIfAbsent(theme, () => []).add(artwork);
    }
  }
  final eligible = groups.entries
      .where((entry) => entry.value.length >= minimum)
      .toList();
  if (eligible.isEmpty) return null;
  eligible.sort((left, right) {
    final preferredLeft = preferences.themes.contains(left.key) ? 0 : 1;
    final preferredRight = preferences.themes.contains(right.key) ? 0 : 1;
    final byPreference = preferredLeft.compareTo(preferredRight);
    if (byPreference != 0) return byPreference;
    final byCount = right.value.length.compareTo(left.value.length);
    if (byCount != 0) return byCount;
    return left.key.compareTo(right.key);
  });
  final selected = eligible.first;
  final items = selected.value.toList()..sort(_byTitle);
  return DiscoverySection(
    id: 'feeling_${selected.key}',
    title: 'Explore a Feeling',
    subtitle: 'Works sharing the theme: ${_humanize(selected.key)}.',
    items: List.unmodifiable([
      for (final artwork in items)
        DiscoveryItem(
          artwork: artwork,
          explanation: 'Theme: ${_humanize(selected.key)}',
        ),
    ]),
  );
}

int _byTitle(Artwork left, Artwork right) {
  final byTitle = left.title.compareTo(right.title);
  return byTitle != 0 ? byTitle : left.artworkId.compareTo(right.artworkId);
}

String _humanize(String value) {
  final words = value.replaceAll('_', ' ');
  return words.isEmpty
      ? value
      : '${words[0].toUpperCase()}${words.substring(1)}';
}
