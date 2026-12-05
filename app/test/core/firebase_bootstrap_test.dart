import 'package:arttaste/core/config/emulator_firebase_options.dart';
import 'package:arttaste/core/config/firebase_bootstrap.dart';
import 'package:arttaste/firebase_options.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('Emulator options use the dedicated demo project', () {
    final options = FirebaseBootstrap.optionsFor(useEmulator: true);

    expect(options.projectId, 'demo-arttaste');
    expect(options, same(EmulatorFirebaseOptions.currentPlatform));
  });

  test('Emulator mode does not reuse production Firebase values', () {
    final options = EmulatorFirebaseOptions.currentPlatform;

    expect(options.projectId, 'demo-arttaste');
    expect(options.apiKey, isNot(DefaultFirebaseOptions.android.apiKey));
    expect(options.appId, isNot(DefaultFirebaseOptions.android.appId));
    expect(
      options.messagingSenderId,
      isNot(DefaultFirebaseOptions.android.messagingSenderId),
    );
  });

  test('Default mode selects the existing production options', () {
    final options = FirebaseBootstrap.optionsFor(useEmulator: false);

    expect(options, same(DefaultFirebaseOptions.currentPlatform));
    expect(options.projectId, 'arttaste-5f8bc');
  });
}
