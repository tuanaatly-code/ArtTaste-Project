import 'package:firebase_core/firebase_core.dart';

import '../../firebase_options.dart';
import 'emulator_firebase_options.dart';

abstract final class FirebaseBootstrap {
  /// Keep the production path exactly as before.
  ///
  /// Emulator mode deliberately uses a separate project identity so the
  /// Auth Emulator audience and Firestore namespace match the backend.
  static FirebaseOptions optionsFor({required bool useEmulator}) {
    return useEmulator
        ? EmulatorFirebaseOptions.currentPlatform
        : DefaultFirebaseOptions.currentPlatform;
  }
}
