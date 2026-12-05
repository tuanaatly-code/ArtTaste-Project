import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/async/first_event_timeout.dart';
import '../../auth/application/auth_providers.dart';
import '../data/user_profile_repository.dart';
import '../domain/user_profile.dart';

const profileLoadTimeout = Duration(seconds: 15);

final profileLoadTimeoutProvider = Provider<Duration>(
  (ref) => profileLoadTimeout,
);

final userProfileRepositoryProvider = Provider<UserProfileRepository>(
  (ref) => FirestoreUserProfileRepository(),
);

final userProfileProvider = StreamProvider<UserProfile?>((ref) {
  final user = ref.watch(authStateProvider).value;
  if (user == null) {
    return Stream<UserProfile?>.value(null);
  }
  return timeoutFirstEvent(
    ref.watch(userProfileRepositoryProvider).watchProfile(user.uid),
    ref.watch(profileLoadTimeoutProvider),
  );
}, retry: (retryCount, error) => null);
