import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../auth/application/auth_providers.dart';
import '../../catalog/application/catalog_providers.dart';
import '../../catalog/domain/artwork.dart';
import '../../catalog/presentation/artwork_image.dart';
import '../../interactions/application/interaction_providers.dart';
import '../application/user_profile_providers.dart';
import '../domain/art_taste_identity.dart';
import '../domain/profile_design.dart';
import '../domain/user_profile.dart';
import 'profile_appearance.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final profileState = ref.watch(userProfileProvider);
    final authAction = ref.watch(authControllerProvider);
    final savedCount = ref.watch(savedCountProvider).value;
    final likedCount = ref.watch(likedCountProvider).value;
    final textTheme = Theme.of(context).textTheme;

    if (profileState.isLoading && !profileState.hasValue) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (profileState.hasError) {
      return Scaffold(
        appBar: AppBar(title: const Text('My ArtTaste')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Your profile could not be loaded.',
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.invalidate(userProfileProvider),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final profile = profileState.value;
    final preferences = profile?.preferences ?? UserPreferences.empty;
    final identity = identifyArtTaste(preferences);
    final email = profile?.email ?? user?.email ?? 'Not signed in';
    final excluded = profile?.excludedTypes ?? const <String>[];
    final design = profile?.design ?? ProfileDesign.defaults;
    final accentSurface = profileAccentSurface(design.accentId);
    final accentOnLight = profileAccentOnLight(design.accentId);
    final accentOnDark = profileAccentOnDark(design.accentId);
    final onAccent = profileOnAccent(design.accentId);
    final background = profileBackgroundColor(
      design.templateId,
      design.accentId,
    );

    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: background,
        title: Text(
          'MY ARTTASTE',
          style: textTheme.labelLarge?.copyWith(
            letterSpacing: 2,
            color: accentOnLight,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 40),
          children: [
            _ProfileHeader(
              templateId: design.templateId,
              accent: accentSurface,
              accentOnLight: accentOnLight,
              accentOnDark: accentOnDark,
              onAccent: onAccent,
              email: email,
              onDesign: () => context.push('/profile/design'),
            ),
            const SizedBox(height: 22),
            _FeaturedArtworks(
              templateId: design.templateId,
              accent: design.accentId == ProfileAccents.dark
                  ? accentOnDark
                  : accentOnLight,
              featuredArtworkIds: design.featuredArtworkIds,
            ),
            const SizedBox(height: 24),
            _IdentityCard(identity: identity, accent: accentOnLight),
            const SizedBox(height: 28),
            _SectionHeading(
              title: 'Your Art Taste',
              subtitle: 'The preferences currently shaping your collection.',
            ),
            const SizedBox(height: 12),
            _PreferenceGroup(
              title: 'Art movements',
              values: preferences.movements,
            ),
            _PreferenceGroup(
              title: 'Artwork types',
              values: preferences.artworkTypes,
            ),
            _PreferenceGroup(title: 'Colors', values: preferences.colors),
            _PreferenceGroup(title: 'Themes', values: preferences.themes),
            _PreferenceGroup(title: 'Periods', values: preferences.periods),
            if (excluded.isNotEmpty)
              _PreferenceGroup(
                title: 'Excluded artwork types',
                values: excluded,
              ),
            const SizedBox(height: 18),
            _SectionHeading(
              title: 'My Collection',
              subtitle: 'Saved and liked works, kept together.',
            ),
            const SizedBox(height: 10),
            Card(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => context.push('/saved'),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.collections_bookmark_outlined,
                        color: ArtTasteColors.accent,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Open my collection',
                          style: textTheme.titleMedium,
                        ),
                      ),
                      Flexible(
                        child: Text(
                          _countLabel(saved: savedCount, liked: likedCount),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: textTheme.bodySmall,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(
                        Icons.chevron_right,
                        color: ArtTasteColors.muted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 22),
            FilledButton.tonalIcon(
              onPressed: () => context.push('/preferences'),
              icon: const Icon(Icons.tune),
              label: const Text('Edit My Preferences'),
            ),
            const SizedBox(height: 30),
            _SectionHeading(title: 'Account', subtitle: null),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(email, style: textTheme.bodyMedium),
                    const SizedBox(height: 12),
                    if (user != null)
                      OutlinedButton.icon(
                        onPressed: authAction.isLoading
                            ? null
                            : () => ref
                                  .read(authControllerProvider.notifier)
                                  .signOut(),
                        icon: authAction.isLoading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.logout_outlined),
                        label: const Text('Log out'),
                      )
                    else
                      FilledButton.icon(
                        onPressed: () => context.go('/sign-in'),
                        icon: const Icon(Icons.login),
                        label: const Text('Log in'),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _countLabel({required int? saved, required int? liked}) {
    if (saved == null && liked == null) return 'Collection';
    return '${saved ?? 0} saved · ${liked ?? 0} liked';
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({
    required this.templateId,
    required this.accent,
    required this.accentOnLight,
    required this.accentOnDark,
    required this.onAccent,
    required this.email,
    required this.onDesign,
  });

  final String templateId;
  final Color accent;
  final Color accentOnLight;
  final Color accentOnDark;
  final Color onAccent;
  final String email;
  final VoidCallback onDesign;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final designButton = _DesignButton(
      accent: accentOnLight,
      onPressed: onDesign,
    );

    if (templateId == ProfileTemplates.artJournal) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: const Color(0xFFF2E7D6),
          border: Border(
            left: BorderSide(color: accentOnLight, width: 3),
            top: BorderSide(color: ArtTasteColors.line),
            right: BorderSide(color: ArtTasteColors.line),
            bottom: BorderSide(color: ArtTasteColors.line),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'A personal art journal',
              style: textTheme.labelSmall?.copyWith(
                letterSpacing: 1.4,
                color: accentOnLight,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'My ArtTaste',
              style: textTheme.displaySmall?.copyWith(
                fontFamily: 'Georgia',
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 6),
            Text(email, style: textTheme.bodyMedium),
            const SizedBox(height: 14),
            designButton,
          ],
        ),
      );
    }

    if (templateId == ProfileTemplates.vintageMuseum) {
      return Column(
        children: [
          Container(
            width: 70,
            height: 70,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accentOnLight, width: 2),
            ),
            child: Text(
              'AT',
              style: textTheme.titleLarge?.copyWith(
                fontFamily: 'Georgia',
                color: accentOnLight,
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'My ArtTaste',
            style: textTheme.displaySmall?.copyWith(fontFamily: 'Georgia'),
          ),
          const SizedBox(height: 6),
          Text(email, style: textTheme.bodyMedium),
          const SizedBox(height: 8),
          Container(width: 70, height: 1, color: accentOnLight),
          const SizedBox(height: 10),
          designButton,
        ],
      );
    }

    if (templateId == ProfileTemplates.colorfulScrapbook) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: accent,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MY ART SPACE',
              style: textTheme.labelSmall?.copyWith(
                letterSpacing: 1.5,
                color: onAccent,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'My ArtTaste',
              style: textTheme.displaySmall?.copyWith(color: onAccent),
            ),
            const SizedBox(height: 5),
            Text(email, style: textTheme.bodyMedium?.copyWith(color: onAccent)),
            const SizedBox(height: 14),
            _DesignButton(
              accent: onAccent,
              foreground: onAccent,
              onPressed: onDesign,
            ),
          ],
        ),
      );
    }

    if (templateId == ProfileTemplates.modernCurator) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: ArtTasteColors.ink,
          borderRadius: BorderRadius.circular(4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(width: 36, height: 4, color: accentOnDark),
            const SizedBox(height: 12),
            Text(
              'CURATED BY YOU',
              style: textTheme.labelSmall?.copyWith(
                letterSpacing: 1.6,
                color: accentOnDark,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              'My ArtTaste',
              style: textTheme.displaySmall?.copyWith(
                color: ArtTasteColors.paper,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              email,
              style: textTheme.bodyMedium?.copyWith(
                color: ArtTasteColors.paper,
              ),
            ),
            const SizedBox(height: 14),
            _DesignButton(
              accent: ArtTasteColors.paper,
              foreground: ArtTasteColors.paper,
              onPressed: onDesign,
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: Color.lerp(ArtTasteColors.surface, accentOnLight, 0.10),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: accentOnLight.withValues(alpha: 0.35)),
          ),
          child: Icon(Icons.palette_outlined, size: 30, color: accentOnLight),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('My ArtTaste', style: textTheme.displaySmall),
              const SizedBox(height: 4),
              Text(
                email,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Design my profile',
          onPressed: onDesign,
          icon: const Icon(Icons.design_services_outlined),
        ),
      ],
    );
  }
}

class _DesignButton extends StatelessWidget {
  const _DesignButton({
    required this.accent,
    required this.onPressed,
    this.foreground,
  });

  final Color accent;
  final Color? foreground;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: foreground ?? accent,
        side: BorderSide(color: accent),
        visualDensity: VisualDensity.compact,
      ),
      icon: const Icon(Icons.design_services_outlined, size: 17),
      label: const Text('Design my profile'),
    );
  }
}

class _FeaturedArtworks extends ConsumerWidget {
  const _FeaturedArtworks({
    required this.templateId,
    required this.accent,
    required this.featuredArtworkIds,
  });

  final String templateId;
  final Color accent;
  final List<String> featuredArtworkIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (featuredArtworkIds.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: ArtTasteColors.surface.withValues(alpha: 0.7),
          border: Border.all(color: ArtTasteColors.line),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          'Feature a few works from My Collection to make this space yours.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      );
    }

    final catalog = ref.watch(artworkCatalogProvider);
    if (catalog.isLoading && !catalog.hasValue) {
      return const SizedBox(
        height: 100,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    final byId = {
      for (final artwork in catalog.value ?? const <Artwork>[])
        artwork.artworkId: artwork,
    };
    final works = [
      for (final id in featuredArtworkIds)
        if (byId[id] != null) byId[id]!,
    ];
    if (works.isEmpty) {
      return Text(
        'Your featured works are not available in the catalog.',
        style: Theme.of(context).textTheme.bodySmall,
      );
    }

    return _featuredLayout(context, works);
  }

  Widget _featuredLayout(BuildContext context, List<Artwork> works) {
    final textTheme = Theme.of(context).textTheme;
    final cacheWidth = (120 * MediaQuery.devicePixelRatioOf(context)).round();

    Widget tile(Artwork artwork, {double width = 120, double height = 150}) {
      return SizedBox(
        width: width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () => context.push('/artworks/${artwork.artworkId}'),
              child: SizedBox(
                width: width,
                height: height,
                child: ArtworkImage(
                  imageUrl: artwork.imageUrl,
                  memCacheWidth: cacheWidth,
                ),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              artwork.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall,
            ),
          ],
        ),
      );
    }

    if (templateId == ProfileTemplates.artJournal) {
      return SizedBox(
        height: 210,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: works.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            return Transform.rotate(
              angle: index.isEven ? -0.025 : 0.025,
              child: Container(
                padding: const EdgeInsets.all(6),
                color: const Color(0xFFF7ECDD),
                child: tile(works[index]),
              ),
            );
          },
        ),
      );
    }

    if (templateId == ProfileTemplates.vintageMuseum) {
      return Wrap(
        alignment: WrapAlignment.center,
        spacing: 12,
        runSpacing: 12,
        children: [
          for (final artwork in works)
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                border: Border.all(color: accent, width: 1.5),
                color: const Color(0xFFF7EFDf),
              ),
              child: tile(artwork, width: 108, height: 136),
            ),
        ],
      );
    }

    if (templateId == ProfileTemplates.colorfulScrapbook) {
      return Wrap(
        spacing: 10,
        runSpacing: 12,
        children: [
          for (var index = 0; index < works.length; index++)
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: index.isEven
                    ? const Color(0xFFF7D9D0)
                    : const Color(0xFFE6E6D0),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent, width: 1),
              ),
              child: tile(works[index], width: 104, height: 126),
            ),
        ],
      );
    }

    if (templateId == ProfileTemplates.modernCurator) {
      return SizedBox(
        height: 170,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: works.length,
          separatorBuilder: (_, _) => const SizedBox(width: 10),
          itemBuilder: (context, index) =>
              tile(works[index], width: 92, height: 112),
        ),
      );
    }

    return Wrap(
      spacing: 10,
      runSpacing: 14,
      children: [for (final artwork in works) tile(artwork)],
    );
  }
}

class _IdentityCard extends StatelessWidget {
  const _IdentityCard({required this.identity, required this.accent});

  final ArtTasteIdentity identity;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: ArtTasteColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: ArtTasteColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_awesome_outlined, color: accent, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'YOUR ARTTASTE IDENTITY',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelSmall?.copyWith(
                    letterSpacing: 1.3,
                    color: accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(identity.title, style: textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(identity.description, style: textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.titleLarge),
        if (subtitle != null) ...[
          const SizedBox(height: 4),
          Text(subtitle!, style: textTheme.bodySmall),
        ],
      ],
    );
  }
}

class _PreferenceGroup extends StatelessWidget {
  const _PreferenceGroup({required this.title, required this.values});

  final String title;
  final List<String> values;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.labelLarge?.copyWith(
              color: ArtTasteColors.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          if (values.isEmpty)
            Text('Not selected yet.', style: textTheme.bodySmall)
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final value in values)
                  Chip(
                    label: Text(artTasteLabel(value)),
                    side: const BorderSide(color: ArtTasteColors.line),
                    backgroundColor: ArtTasteColors.surface,
                    labelStyle: textTheme.bodySmall,
                    visualDensity: VisualDensity.compact,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
