import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../auth/application/auth_providers.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/domain/artwork.dart';
import '../../catalog/presentation/artwork_image.dart';
import '../../interactions/application/interaction_providers.dart';
import '../../interactions/presentation/interaction_controls.dart';
import '../../profile/application/user_profile_providers.dart';
import '../../profile/domain/user_profile.dart';
import '../application/recommendation_providers.dart';
import '../data/recommendation_repository.dart';
import '../domain/demo_sponsored_artwork.dart';
import '../domain/discovery_feed.dart';
import '../domain/recommendation.dart';

class RecommendationFeedScreen extends ConsumerStatefulWidget {
  const RecommendationFeedScreen({super.key});

  @override
  ConsumerState<RecommendationFeedScreen> createState() =>
      _RecommendationFeedScreenState();
}

class _RecommendationFeedScreenState
    extends ConsumerState<RecommendationFeedScreen> {
  static const _pageSize = 6;

  final _scrollController = ScrollController();
  final _visibleCounts = <String, int>{};
  final _hiddenIds = <String>{};
  bool _isLoadingMore = false;
  Object? _loadMoreError;
  DiscoveryFeed? _lastFeed;
  DiscoveryFeed? _cachedFeed;
  String? _cachedFeedKey;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels <= 0) return;
    if (_scrollController.position.extentAfter < 320) {
      _loadMore();
    }
  }

  void _scrollToTop() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      0,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  bool _hasMore(DiscoveryFeed feed) {
    return feed.sections.any(
      (section) =>
          (_visibleCounts[section.id] ?? _pageSize) < section.items.length,
    );
  }

  Future<void> _loadMore() async {
    final feed = _lastFeed;
    if (feed == null || _isLoadingMore || !_hasMore(feed)) return;
    setState(() {
      _isLoadingMore = true;
      _loadMoreError = null;
    });
    try {
      // The catalog is already loaded once; pagination reveals the next local
      // slice without another Firestore read or recommendation request.
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
      setState(() {
        for (final section in feed.sections) {
          final current = _visibleCounts[section.id] ?? _pageSize;
          _visibleCounts[section.id] = math.min(
            current + _pageSize,
            section.items.length,
          );
        }
        _isLoadingMore = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingMore = false;
        _loadMoreError = error;
      });
    }
  }

  DiscoveryFeed _resolveFeed({
    required List<Artwork> catalog,
    required List<Recommendation> recommendations,
    required UserPreferences preferences,
    required Set<String> disliked,
    required List<String> excludedTypes,
  }) {
    final dislikedKey = (disliked.toList()..sort()).join(',');
    final hiddenKey = (_hiddenIds.toList()..sort()).join(',');
    final preferencesKey = [
      preferences.movements.join(','),
      preferences.artworkTypes.join(','),
      preferences.colors.join(','),
      preferences.themes.join(','),
      preferences.periods.join(','),
    ].join('|');
    final key = [
      identityHashCode(catalog),
      identityHashCode(recommendations),
      preferencesKey,
      dislikedKey,
      hiddenKey,
      excludedTypes.join(','),
    ].join('~');

    final cached = _cachedFeed;
    if (cached != null && _cachedFeedKey == key) return cached;

    final feed = buildDiscoveryFeed(
      catalog: catalog,
      recommendations: recommendations,
      preferences: preferences,
      dislikedIds: disliked,
      hiddenIds: _hiddenIds,
      excludedTypes: excludedTypes,
    );
    _cachedFeed = feed;
    _cachedFeedKey = key;
    return feed;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    final recommendations = ref.watch(recommendationFeedProvider);
    final catalog = ref.watch(artworkCatalogProvider);
    final profile = ref.watch(userProfileProvider).value;
    final disliked = ref.watch(dislikedArtworkIdsProvider).value ?? const {};
    final textTheme = Theme.of(context).textTheme;

    if (catalog.isLoading && !catalog.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (catalog.hasError) {
      return Scaffold(
        body: SafeArea(
          child: _FeedError(
            message: 'The artwork catalog could not be loaded.',
            onRetry: () {
              ref.invalidate(artworkCatalogProvider);
              ref.invalidate(recommendationFeedProvider);
            },
          ),
        ),
      );
    }

    final catalogList = catalog.value ?? const <Artwork>[];
    final recommendationList =
        recommendations.value ?? const <Recommendation>[];
    final preferences = profile?.preferences ?? UserPreferences.empty;
    final excludedTypes = profile?.excludedTypes ?? const <String>[];
    final feed = _resolveFeed(
      catalog: catalogList,
      recommendations: recommendationList,
      preferences: preferences,
      disliked: disliked,
      excludedTypes: excludedTypes,
    );
    _lastFeed = feed;
    for (final section in feed.sections) {
      _visibleCounts.putIfAbsent(section.id, () => _pageSize);
    }
    final sectionsForView = [
      if (!feed.sections.any((section) => section.id == 'for_you'))
        const DiscoverySection(
          id: 'for_you',
          title: 'For You',
          subtitle: 'A personalized starting point, not a boundary.',
          items: [],
        ),
      ...feed.sections,
    ];

    final hasMore = _hasMore(feed);
    final children = <Widget>[
      const SizedBox(height: 20),
      Text('Discover.', style: textTheme.displaySmall),
      const SizedBox(height: 8),
      Text(
        'Personalized starting points, then room to wander.',
        style: textTheme.bodyLarge,
      ),
      const SizedBox(height: 26),
    ];

    if (recommendations.isLoading && !recommendations.hasValue) {
      children.add(const _ForYouLoading());
    } else if (recommendations.hasError) {
      children.add(
        _SectionError(
          title: 'For You is temporarily unavailable.',
          message: _errorMessage(recommendations.error),
          onRetry: () => ref.invalidate(recommendationFeedProvider),
        ),
      );
    }

    for (final section in sectionsForView) {
      children.add(
        _DiscoverySectionView(
          section: section,
          visibleCount: _visibleCounts[section.id] ?? _pageSize,
          uid: user?.uid ?? '',
          leading: section.id == 'for_you'
              ? _SponsoredPost(
                  uid: user?.uid ?? '',
                  onOpen: () => context.push('/sponsored/the-wound'),
                )
              : null,
          onDisliked: (artworkId) {
            setState(() {
              _hiddenIds.add(artworkId);
            });
          },
          onOpen: (artworkId) => context.push('/artworks/$artworkId'),
        ),
      );
    }

    if (_isLoadingMore) {
      children.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 18),
          child: Center(
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      );
    } else if (_loadMoreError != null) {
      children.add(
        _SectionError(
          title: 'Could not load more works.',
          message: 'Please try again.',
          onRetry: _loadMore,
        ),
      );
    } else if (!hasMore && !feed.isEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 24),
          child: Center(
            child: Text(
              "You've reached the end of the collection.",
              style: textTheme.bodySmall?.copyWith(color: ArtTasteColors.muted),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth >= 720 ? 48.0 : 24.0;
            return Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    8,
                    horizontalPadding,
                    0,
                  ),
                  child: _Header(
                    onProfile: () => context.push('/profile'),
                    onTitleTap: _scrollToTop,
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: _scrollController,
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      12,
                      horizontalPadding,
                      40,
                    ),
                    children: children,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.onProfile, required this.onTitleTap});

  final VoidCallback onProfile;
  final VoidCallback onTitleTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Semantics(
          button: true,
          label: 'Back to top',
          child: Tooltip(
            message: 'Back to top',
            child: InkWell(
              onTap: onTitleTap,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'ARTTASTE',
                      style: textTheme.labelLarge?.copyWith(
                        letterSpacing: 2.4,
                        color: ArtTasteColors.accent,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.keyboard_arrow_up,
                      size: 15,
                      color: ArtTasteColors.muted,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const Spacer(),
        IconButton(
          tooltip: 'My ArtTaste',
          onPressed: onProfile,
          icon: const Icon(Icons.person_outline),
        ),
      ],
    );
  }
}

class _ForYouLoading extends StatelessWidget {
  const _ForYouLoading();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        children: [
          const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: 12),
          Text(
            'Finding your starting point…',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _DiscoverySectionView extends StatelessWidget {
  const _DiscoverySectionView({
    required this.section,
    required this.visibleCount,
    required this.uid,
    required this.onDisliked,
    required this.onOpen,
    this.leading,
  });

  final DiscoverySection section;
  final int visibleCount;
  final String uid;
  final ValueChanged<String> onDisliked;
  final ValueChanged<String> onOpen;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final items = section.items.take(visibleCount).toList();
    final isHiddenGems = section.id == 'hidden_gems';
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: isHiddenGems
                ? const EdgeInsets.only(left: 10)
                : EdgeInsets.zero,
            decoration: isHiddenGems
                ? const BoxDecoration(
                    border: Border(
                      left: BorderSide(color: ArtTasteColors.accent, width: 2),
                    ),
                  )
                : null,
            child: Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (isHiddenGems) ...[
                        const Icon(
                          Icons.auto_awesome_outlined,
                          size: 16,
                          color: ArtTasteColors.accent,
                        ),
                        const SizedBox(width: 6),
                      ],
                      Text(
                        section.title.toUpperCase(),
                        style: textTheme.labelLarge?.copyWith(
                          letterSpacing: 1.6,
                          color: ArtTasteColors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    section.subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: ArtTasteColors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (items.isEmpty && section.emptyMessage != null)
            _HiddenGemsEmpty(message: section.emptyMessage!),
          if (leading != null) ...[
            leading!,
            if (items.isNotEmpty)
              const Divider(height: 28, color: ArtTasteColors.line),
          ],
          for (var index = 0; index < items.length; index++) ...[
            _DiscoveryCard(
              key: ValueKey('${section.id}-${items[index].artwork.artworkId}'),
              artwork: items[index].artwork,
              explanation: items[index].explanation,
              fallback: items[index].fallback,
              uid: uid,
              sectionId: section.id,
              onDisliked: () => onDisliked(items[index].artwork.artworkId),
              onTap: () => onOpen(items[index].artwork.artworkId),
            ),
            if (index != items.length - 1)
              const Divider(height: 28, color: ArtTasteColors.line),
          ],
        ],
      ),
    );
  }
}

class _HiddenGemsEmpty extends StatelessWidget {
  const _HiddenGemsEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: ArtTasteColors.surface,
        border: Border.all(color: ArtTasteColors.line),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: ArtTasteColors.muted),
      ),
    );
  }
}

class _SponsoredPost extends StatelessWidget {
  const _SponsoredPost({required this.uid, required this.onOpen});

  final String uid;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return _DiscoveryCard(
      artwork: DemoSponsoredArtwork.artwork,
      explanation: 'A demo sponsored placement, separate from organic ranking.',
      fallback: false,
      uid: uid,
      assetPath: DemoSponsoredArtwork.assetPath,
      sponsored: true,
      showDislike: false,
      onDisliked: () {},
      onTap: onOpen,
    );
  }
}

class _DiscoveryCard extends StatelessWidget {
  const _DiscoveryCard({
    required this.artwork,
    required this.explanation,
    required this.fallback,
    required this.uid,
    required this.onDisliked,
    required this.onTap,
    this.sectionId,
    this.assetPath,
    this.sponsored = false,
    this.showDislike = true,
    super.key,
  });

  final Artwork artwork;
  final String explanation;
  final bool fallback;
  final String uid;
  final String? sectionId;
  final VoidCallback onDisliked;
  final VoidCallback onTap;
  final String? assetPath;
  final bool sponsored;
  final bool showDislike;

  Color? get _outlineColor => discoveryOutlineForSection(sectionId);

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final outlineColor = _outlineColor;
    return InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            key: sectionId == null
                ? null
                : ValueKey(
                    'discovery-outline-${sectionId!}-${artwork.artworkId}',
                  ),
            decoration: outlineColor == null
                ? null
                : BoxDecoration(
                    border: Border.all(color: outlineColor, width: 1.2),
                    borderRadius: BorderRadius.circular(2),
                  ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 180),
              child: SizedBox(
                width: double.infinity,
                child: assetPath == null
                    ? ArtworkImage(
                        imageUrl: artwork.imageUrl,
                        fit: BoxFit.contain,
                        expand: false,
                        memCacheWidth:
                            (MediaQuery.sizeOf(context).width *
                                    MediaQuery.devicePixelRatioOf(context))
                                .round(),
                      )
                    : Image.asset(
                        assetPath!,
                        fit: BoxFit.contain,
                        width: double.infinity,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            artwork.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.labelLarge?.copyWith(
              color: ArtTasteColors.accent,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            artwork.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 6),
          Text(
            _label(artwork.artworkType),
            style: textTheme.labelSmall?.copyWith(
              letterSpacing: 1.1,
              color: ArtTasteColors.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            explanation,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMedium?.copyWith(color: ArtTasteColors.ink),
          ),
          if (artwork.sourceMuseum.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              artwork.sourceMuseum,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(color: ArtTasteColors.muted),
            ),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              if (sponsored)
                Text(
                  'SPONSORED',
                  style: textTheme.labelSmall?.copyWith(
                    letterSpacing: 1,
                    color: ArtTasteColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                )
              else if (fallback)
                Text(
                  'DISCOVERY',
                  style: textTheme.labelSmall?.copyWith(
                    letterSpacing: 1,
                    color: ArtTasteColors.accent,
                  ),
                ),
              const Spacer(),
              InteractionControls(
                uid: uid,
                artworkId: artwork.artworkId,
                showDislike: showDislike,
                onDisliked: onDisliked,
              ),
              IconButton(
                tooltip: 'Open artwork details',
                onPressed: onTap,
                icon: const Icon(Icons.open_in_new),
                color: ArtTasteColors.muted,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionError extends StatelessWidget {
  const _SectionError({
    required this.title,
    required this.message,
    required this.onRetry,
  });

  final String title;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.cloud_off_outlined, color: ArtTasteColors.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleSmall),
                  const SizedBox(height: 4),
                  Text(message, style: textTheme.bodySmall),
                ],
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _FeedError extends StatelessWidget {
  const _FeedError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return SizedBox(
      height: 320,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 34,
              color: ArtTasteColors.muted,
            ),
            const SizedBox(height: 12),
            Text(
              'Recommendations could not be loaded.',
              style: textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

String _errorMessage(Object? error) {
  if (error is RecommendationFailure) return error.message;
  return 'Check your connection and try again.';
}

String _label(String value) {
  return value.replaceAll('_', ' ').toUpperCase();
}
