import 'package:arttaste/core/config/firebase_emulator_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Firebase Emulator mode is disabled by default', () {
    expect(FirebaseEmulatorConfig.enabled, isFalse);
    expect(FirebaseEmulatorConfig.host, '10.0.2.2');
    expect(FirebaseEmulatorConfig.authPort, 9099);
    expect(FirebaseEmulatorConfig.firestorePort, 8080);
  });

  test('disabled configuration performs no Firebase emulator calls', () async {
    await FirebaseEmulatorConfig.configure();
  });
}
