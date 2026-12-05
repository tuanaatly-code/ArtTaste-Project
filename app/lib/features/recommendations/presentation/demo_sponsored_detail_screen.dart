import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../domain/demo_sponsored_artwork.dart';

class DemoSponsoredDetailScreen extends StatelessWidget {
  const DemoSponsoredDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Sponsored artwork')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              DemoSponsoredArtwork.assetPath,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            DemoSponsoredArtwork.label.toUpperCase(),
            style: textTheme.labelLarge?.copyWith(
              letterSpacing: 1.4,
              color: ArtTasteColors.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(DemoSponsoredArtwork.artistName, style: textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(DemoSponsoredArtwork.title, style: textTheme.headlineMedium),
          const SizedBox(height: 10),
          Text(
            'Digital art · Demo sponsored placement',
            style: textTheme.bodyMedium?.copyWith(color: ArtTasteColors.muted),
          ),
          const SizedBox(height: 16),
          Text(
            'This is a demonstration of how sponsored artist content could '
            'appear. It is not part of the organic recommendation ranking.',
            style: textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}
