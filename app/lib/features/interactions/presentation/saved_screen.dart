import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../auth/application/auth_providers.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/domain/artwork.dart';
import '../../catalog/presentation/artwork_image.dart';
import '../../interactions/application/interaction_providers.dart';
import '../../interactions/domain/user_interaction.dart';
import '../../interactions/presentation/interaction_controls.dart';

class SavedScreen extends ConsumerStatefulWidget {
  const SavedScreen({super.key});

  @override
  ConsumerState<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends ConsumerState<SavedScreen> {
  var _showLiked = false;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateProvider).value;
    final collection = _showLiked
        ? ref.watch(likedInteractionsProvider)
        : ref.watch(savedInteractionsProvider);
    final catalog = ref.watch(artworkCatalogProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'MY COLLECTION',
          style: textTheme.labelLarge?.copyWith(
            letterSpacing: 2,
            color: ArtTasteColors.accent,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Saved')),
                    ButtonSegment(value: true, label: Text('Liked')),
                  ],
                  selected: {_showLiked},
                  onSelectionChanged: (selection) {
                    setState(() => _showLiked = selection.first);
                  },
                ),
              ),
            ),
            Expanded(
              child: collection.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${_showLiked ? 'Liked' : 'Saved'} works could not '
                          'be loaded.',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () => ref.invalidate(
                            _showLiked
                                ? likedInteractionsProvider
                                : savedInteractionsProvider,
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (interactions) => _collectionBody(
                  context,
                  ref,
                  interactions,
                  catalog,
                  user?.uid ?? '',
                  textTheme,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _collectionBody(
    BuildContext context,
    WidgetRef ref,
    List<UserInteraction> interactions,
    AsyncValue<List<Artwork>> catalog,
    String uid,
    TextTheme textTheme,
  ) {
    final catalogById = {
      for (final artwork in catalog.value ?? const <Artwork>[])
        artwork.artworkId: artwork,
    };
    final available = <Artwork>[];
    var unavailable = 0;
    for (final interaction in interactions) {
      final artwork = catalogById[interaction.artworkId];
      if (artwork == null) {
        unavailable++;
      } else {
        available.add(artwork);
      }
    }

    if (catalog.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (catalog.hasError) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'The artwork catalog could not be loaded.',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.invalidate(artworkCatalogProvider),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (available.isEmpty && unavailable == 0) {
      return _SavedEmpty(
        textTheme: textTheme,
        liked: _showLiked,
      );
    }

    final noun = _showLiked ? 'liked' : 'saved';
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
      children: [
        Text(
          unavailable == 0
              ? '${available.length} $noun '
                    '${available.length == 1 ? 'work' : 'works'}.'
              : '${available.length} $noun works. '
                    '$unavailable unavailable.',
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        for (final artwork in available)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: _SavedCard(
              artwork: artwork,
              uid: uid,
              onTap: () => context.push('/artworks/${artwork.artworkId}'),
            ),
          ),
      ],
    );
  }
}

class _SavedCard extends StatelessWidget {
  const _SavedCard({
    required this.artwork,
    required this.uid,
    required this.onTap,
  });

  final Artwork artwork;
  final String uid;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final thumbnailCacheWidth =
        (104 * MediaQuery.devicePixelRatioOf(context)).round();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 104,
                  height: 128,
                  child: ArtworkImage(
                    imageUrl: artwork.imageUrl,
                    memCacheWidth: thumbnailCacheWidth,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      artwork.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      artwork.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 8),
                    InteractionControls(
                      uid: uid,
                      artworkId: artwork.artworkId,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavedEmpty extends StatelessWidget {
  const _SavedEmpty({required this.textTheme, required this.liked});

  final TextTheme textTheme;
  final bool liked;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              liked ? Icons.favorite_border : Icons.bookmark_border,
              size: 34,
              color: ArtTasteColors.muted,
            ),
            const SizedBox(height: 12),
            Text(
              liked ? 'Nothing liked yet.' : 'Nothing saved yet.',
              style: textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              liked
                  ? 'Like a work and it will appear here.'
                  : 'Save a work and it will appear here.',
              style: textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
