import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/async/first_event_timeout.dart';
import '../../../core/errors/auth_error_mapper.dart';
import '../data/auth_repository.dart';
import '../domain/app_user.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => FirebaseAuthRepository(),
);

const authLoadTimeout = Duration(seconds: 15);

final authStateProvider = StreamProvider<AppUser?>(
  (ref) => timeoutFirstEvent(
    ref.watch(authRepositoryProvider).authStateChanges(),
    authLoadTimeout,
  ),
  retry: (retryCount, error) => null,
);

enum AuthAction { signIn, signOut }

class AuthController extends AsyncNotifier<void> {
  AuthAction? _lastAction;

  AuthAction? get lastAction => _lastAction;

  @override
  FutureOr<void> build() {
    ref.listen<AsyncValue<AppUser?>>(authStateProvider, (previous, next) {
      if (next.value != null) {
        state = const AsyncData(null);
        _lastAction = null;
      }
    });
  }

  Future<void> signIn({required String email, required String password}) {
    _lastAction = AuthAction.signIn;
    return _run(
      () => ref
          .read(authRepositoryProvider)
          .signIn(email: email, password: password),
    );
  }

  Future<void> signOut() {
    _lastAction = AuthAction.signOut;
    return _run(() => ref.read(authRepositoryProvider).signOut());
  }

  void reset() {
    _lastAction = null;
    state = const AsyncData(null);
  }

  Future<void> _run(Future<void> Function() action) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      try {
        await action();
      } catch (error) {
        throw AuthFailure(mapAuthError(error));
      }
    });
  }
}

final authControllerProvider = AsyncNotifierProvider<AuthController, void>(
  AuthController.new,
);
