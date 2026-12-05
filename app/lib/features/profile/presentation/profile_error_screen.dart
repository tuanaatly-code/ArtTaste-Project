import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/theme.dart';
import '../../auth/application/auth_providers.dart';
import '../application/user_profile_providers.dart';

class ProfileErrorScreen extends ConsumerWidget {
  const ProfileErrorScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authAction = ref.watch(authControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ARTTASTE',
                        style: textTheme.labelLarge?.copyWith(
                          letterSpacing: 2.4,
                          color: ArtTasteColors.accent,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'We could not load your profile.',
                        style: textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Check your connection and try again. Your saved '
                        'preferences have not been changed.',
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 24),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: FilledButton(
                          onPressed: authAction.isLoading
                              ? null
                              : () {
                                  ref.invalidate(userProfileProvider);
                                  context.go('/splash');
                                },
                          child: const Text('Retry'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: OutlinedButton(
                          onPressed: authAction.isLoading
                              ? null
                              : () => ref
                                    .read(authControllerProvider.notifier)
                                    .signOut(),
                          child: const Text('Sign out'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
