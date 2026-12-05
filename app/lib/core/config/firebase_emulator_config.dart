import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

/// Explicit development-only switch for the Firebase Emulator Suite.
///
/// Example:
/// `flutter run --dart-define=USE_FIREBASE_EMULATOR=true`
///
/// Android emulator default: 10.0.2.2.
/// Physical Android: pass FIREBASE_EMULATOR_HOST set to the host LAN IP.
/// iOS simulator: pass FIREBASE_EMULATOR_HOST=127.0.0.1.
abstract final class FirebaseEmulatorConfig {
  static const bool enabled = bool.fromEnvironment(
    'USE_FIREBASE_EMULATOR',
    defaultValue: false,
  );

  static const String host = String.fromEnvironment(
    'FIREBASE_EMULATOR_HOST',
    defaultValue: '10.0.2.2',
  );

  static const int authPort = int.fromEnvironment(
    'FIREBASE_AUTH_EMULATOR_PORT',
    defaultValue: 9099,
  );

  static const int firestorePort = int.fromEnvironment(
    'FIREBASE_FIRESTORE_EMULATOR_PORT',
    defaultValue: 8080,
  );

  static void assertAllowed() {
    if (!enabled) {
      return;
    }
    if (kReleaseMode) {
      throw StateError(
        'Firebase Emulator mode cannot be enabled in a release build.',
      );
    }
    if (host.trim().isEmpty) {
      throw StateError('FIREBASE_EMULATOR_HOST must not be empty.');
    }
  }

  static Future<void> configure() async {
    if (!enabled) {
      return;
    }
    assertAllowed();
    await FirebaseAuth.instance.useAuthEmulator(
      host,
      authPort,
      automaticHostMapping: false,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(
      host,
      firestorePort,
      automaticHostMapping: false,
    );
  }
}
