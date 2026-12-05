import 'package:firebase_auth/firebase_auth.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

String authErrorMessage(String? code) {
  switch (code) {
    case 'invalid-email':
      return 'Enter a valid email address.';
    case 'user-disabled':
      return 'This account has been disabled.';
    case 'user-not-found':
    case 'wrong-password':
    case 'invalid-credential':
      return 'Email or password is incorrect.';
    case 'email-already-in-use':
      return 'An account already exists for this email.';
    case 'weak-password':
      return 'Use a password with at least 6 characters.';
    case 'operation-not-allowed':
      return 'Email and password sign-in is not enabled.';
    case 'too-many-requests':
      return 'Too many attempts. Please try again later.';
    case 'network-request-failed':
      return 'Check your internet connection and try again.';
    case 'requires-recent-login':
      return 'Please sign in again to continue.';
    default:
      return 'Something went wrong. Please try again.';
  }
}

String mapAuthError(Object error) {
  if (error is AuthFailure) {
    return error.message;
  }
  if (error is FirebaseAuthException) {
    return authErrorMessage(error.code);
  }
  return 'Something went wrong. Please try again.';
}
