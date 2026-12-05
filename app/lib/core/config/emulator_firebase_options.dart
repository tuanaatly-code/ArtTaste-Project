import 'package:firebase_core/firebase_core.dart';

/// Firebase options used only when the explicit Emulator flag is enabled.
///
/// These are deliberately demo-only values. They must never be used as a
/// production Firebase configuration and must match the backend's required
/// `demo-arttaste` project identity.
abstract final class EmulatorFirebaseOptions {
  static const FirebaseOptions currentPlatform = FirebaseOptions(
    apiKey: 'demo-api-key',
    appId: '1:000000000000:android:0000000000000000000000',
    messagingSenderId: '000000000000',
    projectId: 'demo-arttaste',
    storageBucket: 'demo-arttaste.appspot.com',
  );
}
