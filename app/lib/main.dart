import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'core/config/app_config.dart';
import 'core/config/firebase_bootstrap.dart';
import 'core/config/firebase_emulator_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FirebaseEmulatorConfig.assertAllowed();
  assert(() {
    debugPrint(
      'MMC_CONFIG emulator=${FirebaseEmulatorConfig.enabled} '
      'host=${FirebaseEmulatorConfig.host} '
      'api=${AppConfig.apiBaseUrl}',
    );
    return true;
  }());
  final app = await Firebase.initializeApp(
    options: FirebaseBootstrap.optionsFor(
      useEmulator: FirebaseEmulatorConfig.enabled,
    ),
  );
  await FirebaseEmulatorConfig.configure();
  debugPrint('Firebase initialized: ${app.name}');

  runApp(
    ProviderScope(
      retry: (retryCount, error) => null,
      child: const ArtTasteApp(),
    ),
  );
}
