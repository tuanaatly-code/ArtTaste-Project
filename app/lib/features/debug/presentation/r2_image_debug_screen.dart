import 'package:material_ui/material_ui.dart';

import '../../catalog/presentation/artwork_image.dart';

/// TEMPORARY device-only diagnostic for the first R2 artwork.
///
/// This route exists only in debug builds and is not part of the normal app
/// flow. Remove this file, its router import/route/redirect exception, and the
/// debug widget test after R2 delivery verification.
const debugR2ImageUrl =
    'https://pub-0ab9021e4840497896cd32b80f3bfdc6.r2.dev/'
    'artworks/commons_ithaka_darin_pappas_amanari.jpg';
const debugR2ImageWidth = 4632;
const debugR2ImageHeight = 3469;
const debugR2ImageAspectRatio = debugR2ImageWidth / debugR2ImageHeight;

class R2ImageDebugScreen extends StatelessWidget {
  const R2ImageDebugScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('R2 image check')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Amanari — Ithaka Darin Pappas', style: textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Source: 4632 × 3469 px (4:3 landscape). The frame below matches '
            'that aspect so the complete file is visible without letterboxing.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Expected: a JPEG image. A broken-image icon means the request '
            'failed or Cloudflare blocked it.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          AspectRatio(
            aspectRatio: debugR2ImageAspectRatio,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: const ArtworkImage(imageUrl: debugR2ImageUrl),
            ),
          ),
          const SizedBox(height: 16),
          Text('User-Agent', style: textTheme.labelLarge),
          const SizedBox(height: 4),
          SelectableText(artworkImageUserAgent, style: textTheme.bodySmall),
          const SizedBox(height: 12),
          Text('URL', style: textTheme.labelLarge),
          const SizedBox(height: 4),
          const SelectableText(debugR2ImageUrl),
        ],
      ),
    );
  }
}
