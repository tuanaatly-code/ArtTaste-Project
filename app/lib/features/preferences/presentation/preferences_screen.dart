import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../../core/constants/art_taste_availability.dart';
import '../../../core/constants/art_taste_vocabulary.dart';
import '../../auth/application/auth_providers.dart';
import '../../onboarding/domain/onboarding_step.dart';
import '../../recommendations/application/recommendation_providers.dart';
import '../../profile/application/user_profile_providers.dart';
import '../../profile/domain/user_profile.dart';

class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({super.key});

  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  var _initialized = false;
  var _saving = false;
  String? _error;
  final _movements = <String>{};
  final _artworkTypes = <String>{};
  final _colors = <String>{};
  final _themes = <String>{};
  final _periods = <String>{};
  final _excludedTypes = <String>{};
  UserPreferences _initialPreferences = UserPreferences.empty;
  List<String> _initialExcluded = const [];

  void _initialize(UserProfile profile) {
    _initialized = true;
    _initialPreferences = profile.preferences;
    _initialExcluded = List<String>.from(profile.excludedTypes);
    _movements.addAll(profile.preferences.movements);
    _artworkTypes.addAll(profile.preferences.artworkTypes);
    _colors.addAll(profile.preferences.colors);
    _themes.addAll(profile.preferences.themes);
    _periods.addAll(profile.preferences.periods);
    _excludedTypes.addAll(profile.excludedTypes);
  }

  bool get _dirty {
    if (!_initialized) return false;
    final preferences = _currentPreferences;
    return !_sameList(preferences.movements, _initialPreferences.movements) ||
        !_sameList(preferences.artworkTypes, _initialPreferences.artworkTypes) ||
        !_sameList(preferences.colors, _initialPreferences.colors) ||
        !_sameList(preferences.themes, _initialPreferences.themes) ||
        !_sameList(preferences.periods, _initialPreferences.periods) ||
        !_sameList(_excludedTypes.toList(), _initialExcluded);
  }

  UserPreferences get _currentPreferences => UserPreferences(
    movements: _ordered(ArtTasteVocabulary.movements, _movements),
    artworkTypes: _ordered(ArtTasteVocabulary.artworkTypes, _artworkTypes),
    colors: _ordered(ArtTasteVocabulary.colors, _colors),
    themes: _ordered(ArtTasteVocabulary.themes, _themes),
    periods: _ordered(ArtTasteVocabulary.periods, _periods),
    version: ArtTasteVocabulary.preferencesVersion,
  );

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(userProfileProvider);
    final profile = profileState.value;
    if (profile != null && !_initialized) {
      _initialize(profile);
    }
    final textTheme = Theme.of(context).textTheme;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscard();
        if (discard && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('My Preferences')),
        body: profileState.isLoading && !_initialized
            ? const Center(child: CircularProgressIndicator())
            : profileState.hasError
            ? _ErrorState(
                message: 'Your preferences could not be loaded.',
                onRetry: () => ref.invalidate(userProfileProvider),
              )
            : _buildEditor(context, textTheme),
      ),
    );
  }

  Widget _buildEditor(BuildContext context, TextTheme textTheme) {
    final sections = <(String, String, OnboardingCategory, Set<String>)>[
      ('Art movements', 'What catches your eye.', OnboardingCategory.movements, _movements),
      ('Artwork types', 'Forms you want to see more of.', OnboardingCategory.artworkTypes, _artworkTypes),
      ('Colors', 'Palettes that feel like you.', OnboardingCategory.colors, _colors),
      ('Themes', 'Subjects you return to.', OnboardingCategory.themes, _themes),
      ('Historical periods', 'Eras you want represented.', OnboardingCategory.periods, _periods),
      ('Excluded artwork types', 'Types you would rather not see.', OnboardingCategory.excludedTypes, _excludedTypes),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 40),
      children: [
        Text('My Preferences', style: textTheme.displaySmall),
        const SizedBox(height: 8),
        Text(
          'The choices you made during onboarding. Update them whenever you '
          'want; this is separate from any taste insights inferred later.',
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: 20),
        if (_error != null) ...[
          _InlineError(message: _error!),
          const SizedBox(height: 16),
        ],
        for (final section in sections) ...[
          _PreferenceSection(
            title: section.$1,
            subtitle: section.$2,
            category: section.$3,
            selected: section.$4,
            enabled: !_saving,
            onToggle: (value) {
              setState(() {
                if (!section.$4.add(value)) section.$4.remove(value);
              });
            },
          ),
          const SizedBox(height: 20),
        ],
        Row(
          children: [
            OutlinedButton(
              onPressed: _saving ? null : _cancel,
              child: const Text('Cancel'),
            ),
            const Spacer(),
            FilledButton(
              onPressed: _saving || !_dirty ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Save Changes'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _save() async {
    final user = ref.read(authStateProvider).value;
    if (user == null) {
      setState(() => _error = 'You need to be signed in to save preferences.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(userProfileRepositoryProvider)
          .updatePreferences(
            uid: user.uid,
            preferences: _currentPreferences,
            excludedTypes: _ordered(
              ArtTasteVocabulary.artworkTypes,
              _excludedTypes,
            ),
          );
      ref.invalidate(userProfileProvider);
      ref.invalidate(recommendationFeedProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preferences saved.')),
      );
      Navigator.of(context).pop();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Your preferences could not be saved. Please try again.';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your preferences could not be saved. Please try again.',
          ),
        ),
      );
    }
  }

  Future<void> _cancel() async {
    if (!_dirty || await _confirmDiscard()) {
      if (mounted) Navigator.of(context).pop();
    }
  }

  Future<bool> _confirmDiscard() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('Your unsaved preference changes will be lost.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  List<String> _ordered(List<String> canonical, Set<String> selected) {
    return canonical.where(selected.contains).toList();
  }

  bool _sameList(List<String> left, List<String> right) {
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      if (left[i] != right[i]) return false;
    }
    return true;
  }
}

class _PreferenceSection extends StatelessWidget {
  const _PreferenceSection({
    required this.title,
    required this.subtitle,
    required this.category,
    required this.selected,
    required this.enabled,
    required this.onToggle,
  });

  final String title;
  final String subtitle;
  final OnboardingCategory category;
  final Set<String> selected;
  final bool enabled;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final step = OnboardingSteps.all.firstWhere((item) => item.category == category);
    final options = ArtTasteAvailability.optionsFor(
      category.name,
      step.options,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(subtitle, style: textTheme.bodySmall),
        const SizedBox(height: 10),
        Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            for (final option in options)
              FilterChip(
                label: Text(_label(option)),
                selected: selected.contains(option),
                onSelected: enabled ? (_) => onToggle(option) : null,
                selectedColor: const Color(0xFFF1DCD3),
                checkmarkColor: ArtTasteColors.accent,
                side: BorderSide(
                  color: selected.contains(option)
                      ? ArtTasteColors.accent
                      : ArtTasteColors.line,
                ),
              ),
          ],
        ),
        if (ArtTasteAvailability.hasLimitedOptions(category.name, step.options))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Limited selection: some options have fewer works while the '
              'collection grows.',
              style: textTheme.bodySmall?.copyWith(color: ArtTasteColors.muted),
            ),
          ),
      ],
    );
  }

  String _label(String value) {
    return value
        .split('_')
        .map((part) => part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}')
        .join(' ');
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8E7E1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7B6A7)),
      ),
      child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(message),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}
