import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/errors/auth_error_mapper.dart';
import '../../auth/application/auth_providers.dart';
import '../../auth/presentation/auth_scaffold.dart';
import '../application/catalog_providers.dart';
import '../domain/artwork.dart';
import 'artwork_image.dart';

class CatalogScreen extends ConsumerWidget {
  const CatalogScreen({this.onArtworkTap, super.key});

  final void Function(Artwork artwork)? onArtworkTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(artworkCatalogProvider);
    final authAction = ref.watch(authControllerProvider);
    final authController = ref.read(authControllerProvider.notifier);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth >= 720 ? 48.0 : 24.0;

            return ListView(
              padding: const EdgeInsets.only(bottom: 40),
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    horizontalPadding,
                    24,
                    horizontalPadding,
                    20,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'ARTTASTE',
                                style: textTheme.labelLarge?.copyWith(
                                  letterSpacing: 2.4,
                                  color: ArtTasteColors.accent,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Sign out',
                                onPressed: authAction.isLoading
                                    ? null
                                    : () => ref
                                          .read(authControllerProvider.notifier)
                                          .signOut(),
                                icon: authAction.isLoading
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.logout_outlined),
                              ),
                            ],
                          ),
                          const SizedBox(height: 40),
                          Text('The collection.', style: textTheme.displaySmall),
                          const SizedBox(height: 12),
                          Text(
                            catalog.value == null
                                ? 'Works from the Metropolitan Museum of Art.'
                                : '${catalog.value!.length} works from the '
                                      'Metropolitan Museum of Art.',
                            style: textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 18),
                          Text(
                            'A quiet place to look closer.',
                            style: textTheme.bodyMedium,
                          ),
                          if (authAction.hasError &&
                              authController.lastAction ==
                                  AuthAction.signOut) ...[
                            const SizedBox(height: 18),
                            AuthErrorBanner(
                              message: mapAuthError(authAction.error!),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                ...catalog.when(
                  loading: () => [
                    const SizedBox(
                      height: 300,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  ],
                  error: (error, stackTrace) => [
                    SizedBox(
                      height: 300,
                      child: _CatalogError(
                        onRetry: () => ref.invalidate(artworkCatalogProvider),
                      ),
                    ),
                  ],
                  data: (artworks) => artworks.isEmpty
                      ? const [
                          SizedBox(height: 300, child: _CatalogEmpty()),
                        ]
                      : [
                          for (final artwork in artworks)
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                horizontalPadding,
                                4,
                                horizontalPadding,
                                12,
                              ),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 820,
                                  ),
                                  child: _ArtworkCard(
                                    key: ValueKey(artwork.artworkId),
                                    artwork: artwork,
                                    onTap: () {
                                      if (onArtworkTap case final callback?) {
                                        callback(artwork);
                                      } else {
                                        context.push(
                                          '/artworks/${artwork.artworkId}',
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                        ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ArtworkCard extends StatelessWidget {
  const _ArtworkCard({required this.artwork, required this.onTap, super.key});

  final Artwork artwork;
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
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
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
                      const SizedBox(height: 10),
                      Text(
                        _label(artwork.artworkType),
                        style: textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.1,
                          color: ArtTasteColors.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios,
                size: 14,
                color: ArtTasteColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogError extends StatelessWidget {
  const _CatalogError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 34,
              color: ArtTasteColors.muted,
            ),
            const SizedBox(height: 12),
            Text('The collection could not be loaded.', style: textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              'Check your connection and try again.',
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

class _CatalogEmpty extends StatelessWidget {
  const _CatalogEmpty();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.collections_outlined,
              size: 34,
              color: ArtTasteColors.muted,
            ),
            const SizedBox(height: 12),
            Text('No artworks are available yet.', style: textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              'The collection will appear here when it is ready.',
              style: textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

String _label(String value) {
  return value.replaceAll('_', ' ').toUpperCase();
}
