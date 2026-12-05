import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/app_config.dart';
import 'router.dart';
import 'theme.dart';

class ArtTasteApp extends ConsumerWidget {
  const ArtTasteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'ArtTaste',
      debugShowCheckedModeBanner: false,
      theme: buildArtTasteTheme(),
      routerConfig: router,
      builder: (context, child) {
        return MediaQuery.withClampedTextScaling(
          minScaleFactor: 0.9,
          maxScaleFactor: 1.3,
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}

/// Exposed for tests and diagnostics without importing the router.
String get configuredApiBaseUrl => AppConfig.apiBaseUrl;
