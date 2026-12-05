import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/constants/art_taste_availability.dart';
import '../../auth/application/auth_providers.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/domain/artwork.dart';
import '../../catalog/presentation/artwork_image.dart';
import '../application/onboarding_controller.dart';
import '../domain/onboarding_artwork_image.dart';
import '../domain/onboarding_step.dart';

class OnboardingScreen extends ConsumerWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(authStateProvider);
    final state = ref.watch(onboardingControllerProvider);
    final catalog = ref.watch(artworkCatalogProvider).value ?? const <Artwork>[];
    final controller = ref.read(onboardingControllerProvider.notifier);
    final step = state.currentStep;
    final textTheme = Theme.of(context).textTheme;
    final progress = (state.stepIndex + 1) / OnboardingSteps.all.length;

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
                  constraints: const BoxConstraints(maxWidth: 720),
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
                          Text(
                            'ONBOARDING',
                            style: textTheme.labelSmall?.copyWith(
                              letterSpacing: 1.4,
                              color: ArtTasteColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 42),
                      Text(
                        'A collection shaped by you.',
                        style: textTheme.displaySmall,
                      ),
                      const SizedBox(height: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 590),
                        child: Text(
                          'Tell us what you love, and ArtTaste will use your '
                          'choices to shape the art you discover.',
                          style: textTheme.bodyLarge,
                        ),
                      ),
                      const SizedBox(height: 30),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'STEP ${state.stepIndex + 1} OF '
                            '${OnboardingSteps.all.length}',
                            style: textTheme.labelLarge?.copyWith(
                              letterSpacing: 1.2,
                              color: ArtTasteColors.muted,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            state.selectedCount == 0
                                ? 'No selections yet'
                                : '${state.selectedCount} selected',
                            style: textTheme.labelSmall?.copyWith(
                              color: ArtTasteColors.muted,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 6,
                          backgroundColor: ArtTasteColors.line,
                          color: ArtTasteColors.accent,
                        ),
                      ),
                      const SizedBox(height: 30),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                step.eyebrow.toUpperCase(),
                                style: textTheme.labelSmall?.copyWith(
                                  letterSpacing: 1.5,
                                  color: ArtTasteColors.accent,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(step.title, style: textTheme.headlineMedium),
                              const SizedBox(height: 10),
                              Text(
                                step.description,
                                style: textTheme.bodyMedium,
                              ),
                              const SizedBox(height: 22),
                              Wrap(
                                spacing: 10,
                                runSpacing: 10,
                                children: [
                                  for (final option
                                      in ArtTasteAvailability.optionsFor(
                                        step.category.name,
                                        step.options,
                                      ))
                                    step.category == OnboardingCategory.colors
                                        ? _ColorSwatch(
                                            key: ValueKey('color-$option'),
                                            label: _label(option),
                                            color: _colorFor(option),
                                            selected: _isSelected(
                                              state,
                                              step,
                                              option,
                                            ),
                                            enabled: !state.isSaving,
                                            onSelected: () =>
                                                controller.toggle(option),
                                          )
                                        : _VisualOption(
                                            option: option,
                                            label: _label(option),
                                            selected: _isSelected(
                                              state,
                                              step,
                                              option,
                                            ),
                                            enabled: !state.isSaving,
                                            image: resolveOnboardingArtworkImage(
                                              category: step.category,
                                              option: option,
                                              catalog: catalog,
                                            ),
                                            imageKey: ValueKey(
                                              'onboarding-image-${step.category.name}-$option',
                                            ),
                                            onSelected: () =>
                                                controller.toggle(option),
                                          ),
                                ],
                              ),
                              if (ArtTasteAvailability.hasLimitedOptions(
                                step.category.name,
                                step.options,
                              )) ...[
                                const SizedBox(height: 12),
                                Text(
                                  'Limited selection: some options have fewer '
                                  'works while the collection grows.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: ArtTasteColors.muted,
                                  ),
                                ),
                              ],
                              if (step.category ==
                                      OnboardingCategory.movements ||
                                  step.category ==
                                      OnboardingCategory.artworkTypes ||
                                  step.category ==
                                      OnboardingCategory.periods ||
                                  step.category ==
                                      OnboardingCategory.excludedTypes) ...[
                                const SizedBox(height: 12),
                                Text(
                                  switch (step.category) {
                                    OnboardingCategory.movements =>
                                      'Reference images: Nadezhda Udaltsova '
                                          '(public domain), Wassily Kandinsky '
                                          '(public domain), Manfred Jehle '
                                          '(CC BY 4.0), Tania Marmolejo '
                                          '(CC BY-SA 4.0).',
                                    OnboardingCategory.periods =>
                                      'Reference image: Tania Marmolejo '
                                          '(CC BY-SA 4.0), used as a '
                                          'contemporary example.',
                                    OnboardingCategory.artworkTypes ||
                                    OnboardingCategory.excludedTypes =>
                                      'Reference images include catalog works '
                                          'and a demo digital artwork by '
                                          'Tuana Atalay.',
                                    _ => '',
                                  },
                                  style: textTheme.bodySmall?.copyWith(
                                    color: ArtTasteColors.muted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (state.errorMessage != null) ...[
                        const SizedBox(height: 18),
                        _OnboardingErrorBanner(message: state.errorMessage!),
                      ],
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          OutlinedButton(
                            onPressed: state.isFirstStep || state.isSaving
                                ? null
                                : controller.back,
                            child: const Text('Back'),
                          ),
                          const Spacer(),
                          SizedBox(
                            height: 48,
                            child: FilledButton(
                              onPressed: state.isSaving
                                  ? null
                                  : () async {
                                      if (state.isLastStep) {
                                        await controller.complete();
                                      } else {
                                        controller.next();
                                      }
                                    },
                              child: state.isSaving
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: ArtTasteColors.paper,
                                      ),
                                    )
                                  : Text(
                                      state.isLastStep
                                          ? 'Finish onboarding'
                                          : 'Continue',
                                    ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      Text(
                        'Your selections will guide the artworks you see. '
                        'You can continue without choosing in any category.',
                        style: textTheme.bodySmall?.copyWith(
                          color: ArtTasteColors.muted,
                        ),
                      ),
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

  bool _isSelected(OnboardingState state, OnboardingStep step, String option) {
    return switch (step.category) {
      OnboardingCategory.movements => state.movements.contains(option),
      OnboardingCategory.artworkTypes => state.artworkTypes.contains(option),
      OnboardingCategory.colors => state.colors.contains(option),
      OnboardingCategory.themes => state.themes.contains(option),
      OnboardingCategory.periods => state.periods.contains(option),
      OnboardingCategory.excludedTypes => state.excludedTypes.contains(option),
    };
  }

  Color _colorFor(String option) {
    return switch (option) {
      'warm' => const Color(0xFFC96A4B),
      'cool' => const Color(0xFF5B7C99),
      'pastel' => const Color(0xFFE8C7D8),
      'dark' => const Color(0xFF2D2A2A),
      'neutral' => const Color(0xFFC9BBA8),
      _ => ArtTasteColors.line,
    };
  }

  String _label(String value) {
    return value
        .split('_')
        .map(
          (part) => part.isEmpty
              ? part
              : '${part.substring(0, 1).toUpperCase()}${part.substring(1)}',
        )
        .join(' ');
  }
}

class _VisualOption extends StatelessWidget {
  const _VisualOption({
    required this.option,
    required this.label,
    required this.selected,
    required this.enabled,
    required this.image,
    required this.imageKey,
    required this.onSelected,
  });

  final String option;
  final String label;
  final bool selected;
  final bool enabled;
  final OnboardingArtworkImage image;
  final Key imageKey;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final thumbnailCacheWidth =
        (104 * MediaQuery.devicePixelRatioOf(context)).round();

    return SizedBox(
      width: 108,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FilterChip(
            label: Text(label, overflow: TextOverflow.ellipsis),
            selected: selected,
            onSelected: enabled ? (_) => onSelected() : null,
            showCheckmark: true,
            checkmarkColor: ArtTasteColors.accent,
            selectedColor: const Color(0xFFF1DCD3),
            backgroundColor: ArtTasteColors.surface,
            side: BorderSide(
              color: selected ? ArtTasteColors.accent : ArtTasteColors.line,
            ),
            labelStyle: TextStyle(
              color: ArtTasteColors.ink,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              key: imageKey,
              width: 104,
              height: 100,
              child: image.assetPath != null
                  ? Image.asset(
                      image.assetPath!,
                      fit: BoxFit.contain,
                      width: 104,
                      height: 100,
                    )
                  : image.imageUrl != null
                  ? ArtworkImage(
                      imageUrl: image.imageUrl,
                      fit: BoxFit.contain,
                      expand: true,
                      memCacheWidth: thumbnailCacheWidth,
                    )
                  : const _VisualFallback(),
            ),
          ),
        ],
      ),
    );
  }
}

class _VisualFallback extends StatelessWidget {
  const _VisualFallback();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(
      color: ArtTasteColors.surface,
      child: Center(
        child: Icon(
          Icons.image_outlined,
          color: ArtTasteColors.muted,
          size: 26,
        ),
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({
    required this.label,
    required this.color,
    required this.selected,
    required this.enabled,
    required this.onSelected,
    super.key,
  });

  final String label;
  final Color color;
  final bool selected;
  final bool enabled;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? onSelected : null,
        child: SizedBox(
          width: 88,
          child: Column(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: selected
                        ? ArtTasteColors.accent
                        : ArtTasteColors.line,
                    width: selected ? 4 : 1.5,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check,
                        color: ArtTasteColors.paper,
                        size: 24,
                      )
                    : null,
              ),
              const SizedBox(height: 5),
              Text(
                label,
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OnboardingErrorBanner extends StatelessWidget {
  const _OnboardingErrorBanner({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8E7E1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE7B6A7)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline,
            size: 20,
            color: ArtTasteColors.accent,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: ArtTasteColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}
