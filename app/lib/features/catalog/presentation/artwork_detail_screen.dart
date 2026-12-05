import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../application/catalog_providers.dart';
import '../domain/artist.dart';
import '../domain/artwork.dart';
import 'artwork_image.dart';

class ArtworkDetailScreen extends ConsumerWidget {
  const ArtworkDetailScreen({required this.artworkId, super.key});

  final String artworkId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final artworkState = ref.watch(artworkByIdProvider(artworkId));

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'ARTWORK',
          style: Theme.of(context).textTheme.labelLarge?.copyWith(
            letterSpacing: 2,
            color: ArtTasteColors.accent,
          ),
        ),
      ),
      body: SafeArea(
        child: artworkState.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) => _DetailError(
            onRetry: () => ref.invalidate(artworkByIdProvider(artworkId)),
          ),
          data: (artwork) {
            if (artwork == null) {
              return const _ArtworkUnavailable();
            }
            return _ArtworkDetail(
              artwork: artwork,
              artistState: ref.watch(artistByIdProvider(artwork.artistId)),
            );
          },
        ),
      ),
    );
  }
}

class _ArtworkDetail extends StatelessWidget {
  const _ArtworkDetail({required this.artwork, required this.artistState});

  final Artwork artwork;
  final AsyncValue<Artist?> artistState;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final artist = artistState.value;
    final artistName = artist?.name;
    final artistBiography = artist?.biography;

    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = constraints.maxWidth >= 720 ? 48.0 : 24.0;

        return ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            8,
            horizontalPadding,
            40,
          ),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: AspectRatio(
                        aspectRatio: 4 / 5,
                        child: ArtworkImage(imageUrl: artwork.imageUrl),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(artwork.title, style: textTheme.displaySmall),
                    const SizedBox(height: 8),
                    Text(
                      artistName == null || artistName.isEmpty
                          ? artwork.artist
                          : artistName,
                      style: textTheme.headlineSmall,
                    ),
                    if (artistBiography != null &&
                        artistBiography.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(artistBiography, style: textTheme.bodyMedium),
                    ],
                    const SizedBox(height: 24),
                    _Metadata(artwork: artwork),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Metadata extends StatelessWidget {
  const _Metadata({required this.artwork});

  final Artwork artwork;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final metadata = <(String, String)>[
      if (artwork.creationDate case final value?) ('Date', value),
      ('Type', _humanize(artwork.artworkType)),
      if (artwork.artMovement case final value?)
        ('Movement', _humanize(value)),
      if (artwork.historicalPeriod case final value?)
        ('Period', _humanize(value)),
      ('Museum', artwork.sourceMuseum),
      if (artwork.creditLine case final value?) ('Credit', value),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (metadata.isNotEmpty) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  for (var index = 0; index < metadata.length; index++) ...[
                    _MetadataRow(
                      label: metadata[index].$1,
                      value: metadata[index].$2,
                    ),
                    if (index != metadata.length - 1) const Divider(height: 24),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (artwork.colors.isNotEmpty || artwork.themes.isNotEmpty) ...[
          Text('TAGS', style: textTheme.labelLarge),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final color in artwork.colors)
                _Tag(label: _humanize(color)),
              for (final theme in artwork.themes)
                _Tag(label: _humanize(theme)),
            ],
          ),
          const SizedBox(height: 20),
        ],
        Text('SOURCE', style: textTheme.labelLarge),
        const SizedBox(height: 6),
        Text(artwork.sourceMuseum, style: textTheme.bodyMedium),
        const SizedBox(height: 4),
        SelectableText(
          artwork.sourceUrl,
          style: textTheme.bodyMedium?.copyWith(
            color: ArtTasteColors.accent,
            decoration: TextDecoration.underline,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '${artwork.license} · ${artwork.isPublicDomain ? 'Public domain' : 'Rights restricted'}',
          style: textTheme.bodySmall?.copyWith(color: ArtTasteColors.muted),
        ),
        _Attribution(artwork: artwork),
      ],
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution({required this.artwork});

  final Artwork artwork;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasAttribution =
        artwork.attribution != null ||
        artwork.licenseUrl != null ||
        artwork.sourceFileId != null ||
        artwork.imageModified == true;
    if (!hasAttribution) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        Text('IMAGE CREDIT', style: textTheme.labelLarge),
        const SizedBox(height: 6),
        if (artwork.attribution case final value?)
          Text(value, style: textTheme.bodyMedium),
        if (artwork.sourceMuseum.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(artwork.sourceMuseum, style: textTheme.bodySmall),
        ],
        if (artwork.licenseUrl case final value?) ...[
          const SizedBox(height: 8),
          Text(
            artwork.license,
            style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
          ),
          SelectableText(
            value,
            style: textTheme.bodySmall?.copyWith(
              color: ArtTasteColors.accent,
              decoration: TextDecoration.underline,
            ),
          ),
        ],
        if (artwork.imageModified == true) ...[
          const SizedBox(height: 8),
          Text(
            'This image was modified for display.',
            style: textTheme.bodySmall?.copyWith(
              color: ArtTasteColors.muted,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
        if (artwork.sourceFileId case final value?) ...[
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: ArtTasteColors.muted),
          ),
        ],
      ],
    );
  }
}

class _MetadataRow extends StatelessWidget {
  const _MetadataRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label.toUpperCase(),
            style: textTheme.labelSmall?.copyWith(
              letterSpacing: 1,
              color: ArtTasteColors.muted,
            ),
          ),
        ),
        Expanded(child: Text(value, style: textTheme.bodyMedium)),
      ],
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: ArtTasteColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ArtTasteColors.line),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: ArtTasteColors.muted,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _DetailError extends StatelessWidget {
  const _DetailError({required this.onRetry});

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
            Text('This artwork could not be loaded.', style: textTheme.titleMedium),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}

class _ArtworkUnavailable extends StatelessWidget {
  const _ArtworkUnavailable();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.image_not_supported_outlined,
              size: 34,
              color: ArtTasteColors.muted,
            ),
            const SizedBox(height: 12),
            Text(
              'Artwork not found.',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'This work may no longer be available in the collection.',
              style: Theme.of(context).textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

String _humanize(String value) {
  return value
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}
