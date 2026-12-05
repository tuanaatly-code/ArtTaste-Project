import 'package:arttaste/core/errors/auth_error_mapper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('authErrorMessage', () {
    test('maps invalid credentials to a safe generic message', () {
      expect(
        authErrorMessage('wrong-password'),
        'Email or password is incorrect.',
      );
      expect(
        authErrorMessage('user-not-found'),
        'Email or password is incorrect.',
      );
      expect(
        authErrorMessage('invalid-credential'),
        'Email or password is incorrect.',
      );
    });

    test('maps sign-up errors', () {
      expect(
        authErrorMessage('email-already-in-use'),
        'An account already exists for this email.',
      );
      expect(
        authErrorMessage('weak-password'),
        'Use a password with at least 6 characters.',
      );
      expect(authErrorMessage('invalid-email'), 'Enter a valid email address.');
    });

    test('maps network and rate-limit errors', () {
      expect(
        authErrorMessage('network-request-failed'),
        'Check your internet connection and try again.',
      );
      expect(
        authErrorMessage('too-many-requests'),
        'Too many attempts. Please try again later.',
      );
    });

    test('falls back to a generic message', () {
      expect(
        authErrorMessage('something-new'),
        'Something went wrong. Please try again.',
      );
    });
  });

  test('mapAuthError preserves AuthFailure messages', () {
    expect(
      mapAuthError(const AuthFailure('Custom message.')),
      'Custom message.',
    );
  });
}
