import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/auth_error_mapper.dart';
import '../../../core/errors/profile_failure.dart';
import '../../profile/application/user_profile_providers.dart';
import '../domain/app_user.dart';
import 'auth_providers.dart';

class RegistrationErrorMessage extends Notifier<String?> {
  @override
  String? build() => null;

  void setMessage(String message) => state = message;

  void clear() => state = null;
}

final registrationErrorMessageProvider =
    NotifierProvider<RegistrationErrorMessage, String?>(
      RegistrationErrorMessage.new,
    );

class RegistrationController extends AsyncNotifier<void> {
  @override
  FutureOr<void> build() {}

  Future<void> register({
    required String email,
    required String password,
  }) async {
    ref.read(authControllerProvider.notifier).reset();
    ref.read(registrationErrorMessageProvider.notifier).clear();
    state = const AsyncLoading();

    state = await AsyncValue.guard(() async {
      late final AppUser user;
      try {
        user = await ref
            .read(authRepositoryProvider)
            .signUp(email: email, password: password);
      } catch (error) {
        throw AuthFailure(mapAuthError(error));
      }

      try {
        await ref.read(userProfileRepositoryProvider).createProfile(user);
        ref.read(registrationErrorMessageProvider.notifier).clear();
      } catch (error) {
        final profileError = error is ProfileFailure
            ? error
            : const ProfileFailure(
                'Your profile could not be saved. Please try again.',
              );

        final cleanup = await _cleanupFailedRegistration();
        final message = switch (cleanup) {
          _CleanupResult.deleted =>
            '${profileError.message} Your account was removed; please try again.',
          _CleanupResult.signedOut =>
            '${profileError.message} Your account may still exist, but you '
                'have been signed out. Please contact support.',
          _CleanupResult.failed =>
            '${profileError.message} Your account may still exist and automatic '
                'cleanup failed. Please contact support.',
        };

        ref.read(registrationErrorMessageProvider.notifier).setMessage(message);
        throw ProfileFailure(message);
      }
    });
  }

  void reset() {
    state = const AsyncData(null);
  }

  Future<_CleanupResult> _cleanupFailedRegistration() async {
    final repository = ref.read(authRepositoryProvider);
    try {
      await repository.deleteCurrentUser();
      return _CleanupResult.deleted;
    } catch (_) {
      try {
        await repository.signOut();
        return _CleanupResult.signedOut;
      } catch (_) {
        return _CleanupResult.failed;
      }
    }
  }
}

enum _CleanupResult { deleted, signedOut, failed }

final registrationControllerProvider =
    AsyncNotifierProvider<RegistrationController, void>(
      RegistrationController.new,
    );
