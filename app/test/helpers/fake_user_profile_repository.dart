import 'dart:async';

import 'package:arttaste/features/auth/domain/app_user.dart';
import 'package:arttaste/features/profile/data/user_profile_repository.dart';
import 'package:arttaste/features/profile/domain/profile_design.dart';
import 'package:arttaste/features/profile/domain/user_profile.dart';

class FakeUserProfileRepository implements UserProfileRepository {
  final _controller = StreamController<UserProfile?>.broadcast();

  int createCalls = 0;
  int completeCalls = 0;
  AppUser? lastUser;
  String? lastUid;
  UserPreferences? lastPreferences;
  List<String>? lastExcludedTypes;
  ProfileDesign? lastDesign;
  UserProfile? currentProfile;
  bool delayProfile = false;
  Object? error;
  Object? completeError;

  @override
  Future<void> createProfile(AppUser user) async {
    createCalls++;
    lastUser = user;
    if (error case final failure?) {
      throw failure;
    }
  }

  @override
  Stream<UserProfile?> watchProfile(String uid) {
    if (delayProfile) {
      return _controller.stream;
    }
    return _initialProfileStream();
  }

  Stream<UserProfile?> _initialProfileStream() async* {
    yield currentProfile;
    yield* _controller.stream;
  }

  void emitProfile(UserProfile? profile) => _controller.add(profile);

  void emitProfileError(Object error, [StackTrace? stackTrace]) {
    _controller.addError(error, stackTrace ?? StackTrace.empty);
  }

  @override
  Future<void> updatePreferences({
    required String uid,
    required UserPreferences preferences,
    required List<String> excludedTypes,
  }) async {
    completeCalls++;
    lastUid = uid;
    lastPreferences = preferences;
    lastExcludedTypes = excludedTypes;
    if (completeError case final failure?) {
      throw failure;
    }
    currentProfile = UserProfile(
      uid: uid,
      email: currentProfile?.email ?? 'test@example.com',
      preferences: preferences,
      excludedTypes: List<String>.from(excludedTypes),
      schemaVersion: currentProfile?.schemaVersion ?? 1,
      onboardingCompleted: currentProfile?.onboardingCompleted ?? true,
      design: currentProfile?.design ?? ProfileDesign.defaults,
    );
    _controller.add(currentProfile);
  }

  @override
  Future<void> completeOnboarding({
    required String uid,
    required UserPreferences preferences,
    required List<String> excludedTypes,
  }) async {
    completeCalls++;
    lastUid = uid;
    lastPreferences = preferences;
    lastExcludedTypes = excludedTypes;
    if (completeError case final failure?) {
      throw failure;
    }
    currentProfile = UserProfile(
      uid: uid,
      email: currentProfile?.email ?? 'test@example.com',
      preferences: preferences,
      excludedTypes: List<String>.from(excludedTypes),
      schemaVersion: 1,
      onboardingCompleted: true,
      design: currentProfile?.design ?? ProfileDesign.defaults,
    );
    _controller.add(currentProfile);
  }

  @override
  Future<void> updateProfileDesign({
    required String uid,
    required ProfileDesign design,
  }) async {
    lastUid = uid;
    lastDesign = design;
    if (completeError case final failure?) {
      throw failure;
    }
    final current = currentProfile;
    currentProfile = UserProfile(
      uid: uid,
      email: current?.email ?? 'test@example.com',
      preferences: current?.preferences ?? UserPreferences.empty,
      excludedTypes: current?.excludedTypes ?? const [],
      schemaVersion: current?.schemaVersion ?? 1,
      onboardingCompleted: current?.onboardingCompleted ?? true,
      design: design,
    );
    _controller.add(currentProfile);
  }

  Future<void> dispose() => _controller.close();
}
