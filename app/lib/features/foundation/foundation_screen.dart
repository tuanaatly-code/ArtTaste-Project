import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../core/config/app_config.dart';

class FoundationScreen extends StatelessWidget {
  const FoundationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final horizontalPadding = constraints.maxWidth >= 720 ? 48.0 : 24.0;

            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                24,
                horizontalPadding,
                40,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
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
                          const _StatusPill(label: 'PHASE 0'),
                        ],
                      ),
                      const SizedBox(height: 48),
                      Text(
                        'A personal way\nto discover art.',
                        style: textTheme.displayLarge,
                      ),
                      const SizedBox(height: 20),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Text(
                          'The cross-platform foundation is running. '
                          'Authentication, onboarding, the artwork catalog, '
                          'and recommendations are the next vertical slices.',
                          style: textTheme.bodyLarge,
                        ),
                      ),
                      const SizedBox(height: 32),
                      const _FoundationCard(),
                      const SizedBox(height: 28),
                      Text(
                        'Planned vertical slices',
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 12),
                      const _SliceList(),
                      const SizedBox(height: 28),
                      const _EnvironmentNote(),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FoundationCard extends StatelessWidget {
  const _FoundationCard();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: const [
                _StatusPill(label: 'FLUTTER 3.50'),
                _StatusPill(label: 'ANDROID + iOS'),
                _StatusPill(label: 'FASTAPI'),
              ],
            ),
            const SizedBox(height: 22),
            Text('Foundation build', style: textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'This screen verifies routing, theming, Riverpod bootstrapping, '
              'and the compile-time API configuration. It intentionally has no '
              'product features yet.',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 16),
            Text('RECOMMENDATION API', style: textTheme.labelLarge),
            const SizedBox(height: 6),
            SelectableText(
              AppConfig.apiBaseUrl,
              style: textTheme.bodyMedium?.copyWith(
                fontFamily: 'monospace',
                color: ArtTasteColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SliceList extends StatelessWidget {
  const _SliceList();

  @override
  Widget build(BuildContext context) {
    const slices = [
      ('01', 'Identity', 'Registration, login, persistent session'),
      ('02', 'Onboarding', 'Movements, types, colors, themes, periods'),
      ('03', 'Catalog', 'Artwork details, Explore, saved works'),
      ('04', 'Personalization', 'Interactions and ranked recommendations'),
      ('05', 'Taste profile', 'A data-driven My Art Taste screen'),
    ];

    return Card(
      child: Column(
        children: [
          for (var index = 0; index < slices.length; index++) ...[
            _SliceRow(
              number: slices[index].$1,
              title: slices[index].$2,
              description: slices[index].$3,
            ),
            if (index != slices.length - 1)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20),
                child: Divider(),
              ),
          ],
        ],
      ),
    );
  }
}

class _SliceRow extends StatelessWidget {
  const _SliceRow({
    required this.number,
    required this.title,
    required this.description,
  });

  final String number;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 36,
            child: Text(
              number,
              style: textTheme.labelLarge?.copyWith(
                color: ArtTasteColors.accent,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: textTheme.titleMedium),
                const SizedBox(height: 2),
                Text(description, style: textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EnvironmentNote extends StatelessWidget {
  const _EnvironmentNote();

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: ArtTasteColors.ink,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DEVELOPMENT NOTE',
            style: textTheme.labelLarge?.copyWith(
              color: ArtTasteColors.accent,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Android is the primary local target on Windows. '
            'The iOS target is generated and maintained, but it must be built '
            'on macOS with Xcode.',
            style: textTheme.bodyMedium?.copyWith(
              color: ArtTasteColors.paper.withValues(alpha: 0.86),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: ArtTasteColors.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: ArtTasteColors.line),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: ArtTasteColors.muted,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}
