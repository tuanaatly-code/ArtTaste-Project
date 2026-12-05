import 'dart:async';

import 'package:arttaste/features/auth/data/auth_repository.dart';
import 'package:arttaste/features/auth/domain/app_user.dart';

class FakeAuthRepository implements AuthRepository {
  final _controller = StreamController<AppUser?>.broadcast();

  AppUser? currentUser;
  Object? signInError;
  Object? signUpError;
  Object? signOutError;
  Object? deleteError;
  int deleteCalls = 0;

  @override
  Stream<AppUser?> authStateChanges() async* {
    yield currentUser;
    yield* _controller.stream;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (signInError case final error?) {
      throw error;
    }
    currentUser = AppUser(uid: 'test-uid', email: email);
    _controller.add(currentUser);
  }

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
  }) async {
    if (signUpError case final error?) {
      throw error;
    }
    final user = AppUser(uid: 'test-uid', email: email);
    currentUser = user;
    _controller.add(user);
    return user;
  }

  @override
  Future<void> signOut() async {
    if (signOutError case final error?) {
      throw error;
    }
    currentUser = null;
    _controller.add(null);
  }

  @override
  Future<void> deleteCurrentUser() async {
    deleteCalls++;
    if (deleteError case final error?) {
      throw error;
    }
    currentUser = null;
    _controller.add(null);
  }

  Future<void> dispose() => _controller.close();
}
