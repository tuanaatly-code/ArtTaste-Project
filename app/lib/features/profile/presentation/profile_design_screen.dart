import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../auth/application/auth_providers.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/presentation/artwork_image.dart';
import '../../interactions/application/interaction_providers.dart';
import '../application/user_profile_providers.dart';
import '../domain/profile_design.dart';
import '../domain/user_profile.dart';
import 'profile_appearance.dart';

class ProfileDesignScreen extends ConsumerStatefulWidget {
  const ProfileDesignScreen({super.key});

  @override
  ConsumerState<ProfileDesignScreen> createState() =>
      _ProfileDesignScreenState();
}

class _ProfileDesignScreenState extends ConsumerState<ProfileDesignScreen> {
  ProfileDesign? _draft;
  Set<String> _featured = <String>{};
  bool _initialized = false;
  bool _saving = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final profileState = ref.watch(userProfileProvider);
    final profile = profileState.value;
    if (profile != null && !_initialized) {
      _draft = profile.design;
      _featured = profile.design.featuredArtworkIds.toSet();
      _initialized = true;
    }

    final textTheme = Theme.of(context).textTheme;
    if (profileState.isLoading && !_initialized) {
      return Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'Back to profile',
            icon: const Icon(Icons.arrow_back),
            onPressed: _leaveEditor,
          ),
          title: const Text('Profile Design'),
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (profile == null) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back to profile',
            icon: const Icon(Icons.arrow_back),
            onPressed: _leaveEditor,
          ),
          title: const Text('Profile Design'),
        ),
        body: const Center(child: Text('Sign in to design your profile.')),
      );
    }

    final draft = _draft ?? ProfileDesign.defaults;
    final saved = ref.watch(savedInteractionsProvider).value ?? const [];
    final liked = ref.watch(likedInteractionsProvider).value ?? const [];
    final catalog = ref.watch(artworkCatalogProvider).value ?? const [];
    final candidateIds = <String>{
      ...saved.map((interaction) => interaction.artworkId),
      ...liked.map((interaction) => interaction.artworkId),
      ...draft.featuredArtworkIds,
    };
    final artworkById = {
      for (final artwork in catalog) artwork.artworkId: artwork,
    };
    final candidates = [
      for (final id in candidateIds)
        if (artworkById[id] != null) artworkById[id]!,
    ]..sort((left, right) => left.title.compareTo(right.title));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leaveEditor();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          leading: IconButton(
            tooltip: 'Back to profile',
            icon: const Icon(Icons.arrow_back),
            onPressed: _leaveEditor,
          ),
          title: const Text('Profile Design'),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
            Text('Make it yours.', style: textTheme.displaySmall),
            const SizedBox(height: 6),
            Text(
              'Choose a template, an accent, and a few works to feature. '
              'Saved and liked works stay private unless you select them here.',
              style: textTheme.bodyMedium,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 24),
            Text('Template', style: textTheme.titleLarge),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final template in ProfileTemplates.all)
                  _TemplateChoice(
                    id: template,
                    accentId: draft.accentId,
                    selected: draft.templateId == template,
                    onTap: () {
                      setState(() {
                        _draft = draft.copyWith(templateId: template);
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 26),
            Text('Accent', style: textTheme.titleLarge),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 12,
              children: [
                for (final accent in ProfileAccents.all)
                  _AccentChoice(
                    id: accent,
                    selected: draft.accentId == accent,
                    onTap: () {
                      setState(() {
                        _draft = draft.copyWith(accentId: accent);
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 26),
            Row(
              children: [
                Expanded(
                  child: Text('Featured works', style: textTheme.titleLarge),
                ),
                Text(
                  '${_featured.length}/$maxFeaturedArtworks',
                  style: textTheme.bodySmall,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Only these selected works appear on your profile. '
              'This does not make your saved collection public.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 10),
            if (candidates.isEmpty)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: ArtTasteColors.surface,
                  border: Border.all(color: ArtTasteColors.line),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Save or like a few works first, then choose them here.',
                  style: textTheme.bodyMedium,
                ),
              )
            else
              for (final artwork in candidates)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: CheckboxListTile(
                    value: _featured.contains(artwork.artworkId),
                    onChanged: (selected) {
                      if (selected == null) return;
                      if (selected &&
                          _featured.length >= maxFeaturedArtworks) {
                        return;
                      }
                      setState(() {
                        if (selected) {
                          _featured.add(artwork.artworkId);
                        } else {
                          _featured.remove(artwork.artworkId);
                        }
                      });
                    },
                    secondary: SizedBox(
                      width: 56,
                      height: 56,
                      child: ArtworkImage(
                        imageUrl: artwork.imageUrl,
                        memCacheWidth:
                            (56 * MediaQuery.devicePixelRatioOf(context))
                                .round(),
                      ),
                    ),
                    title: Text(
                      artwork.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      artwork.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            const SizedBox(height: 24),
            Row(
              children: [
                TextButton(
                  onPressed: _saving ? null : _leaveEditor,
                  child: const Text('Cancel'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _saving ? null : () => _save(profile),
                  child: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save profile design'),
                ),
              ],
            ),
          ],
        ),
      ),
      ),
    );
  }

  /// Returns to Profile through the active GoRouter stack when possible.
  ///
  /// The editor can also be the first route after a direct link/restoration.
  /// In that case there is nothing to pop, so route explicitly to Profile
  /// rather than leaving the user without a visible return action.
  void _leaveEditor() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
      return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
      return;
    }
    if (router != null) {
      router.go('/profile');
    }
  }

  Future<void> _save(UserProfile profile) async {
    final user = ref.read(authStateProvider).value;
    if (user == null) {
      setState(() => _error = 'You need to be signed in to save.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final design = (_draft ?? ProfileDesign.defaults).copyWith(
        featuredArtworkIds: _featured.toList(),
      );
      await ref
          .read(userProfileRepositoryProvider)
          .updateProfileDesign(uid: user.uid, design: design);
      // The profile is already a live Firestore stream. Invalidating it here
      // briefly puts the provider in loading state, and the global router
      // guard redirects this route to /splash until it resolves. Let the
      // stream deliver the saved design instead; this keeps the route stack
      // and avoids a visible loading detour.
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile design saved.')),
      );
      // Return to the profile route explicitly. A plain Navigator.pop() was
      // not reliable inside the GoRouter page stack, leaving the design route
      // visible after a successful write.
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go('/profile');
      } else {
        Navigator.of(context).pop();
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Your profile design could not be saved. Please try again.';
      });
    }
  }
}

class _TemplateChoice extends StatelessWidget {
  const _TemplateChoice({
    required this.id,
    required this.accentId,
    required this.selected,
    required this.onTap,
  });

  final String id;
  final String accentId;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 160,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: profileBackgroundColor(id, accentId),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? ArtTasteColors.ink : ArtTasteColors.line,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(ProfileTemplates.label(id), style: textTheme.titleMedium),
            const SizedBox(height: 5),
            Text(
              ProfileTemplates.description(id),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _AccentChoice extends StatelessWidget {
  const _AccentChoice({
    required this.id,
    required this.selected,
    required this.onTap,
  });

  final String id;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: ProfileAccents.label(id),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(3),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: profileAccentColor(id),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? ArtTasteColors.ink : ArtTasteColors.line,
                    width: selected ? 3 : 1,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check, color: Colors.white, size: 20)
                    : null,
              ),
              const SizedBox(height: 5),
              Text(
                ProfileAccents.label(id),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

