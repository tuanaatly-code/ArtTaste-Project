import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/errors/profile_failure.dart';
import '../../auth/domain/app_user.dart';
import '../domain/profile_design.dart';
import '../domain/user_profile.dart';

abstract interface class UserProfileRepository {
  Future<void> createProfile(AppUser user);

  Stream<UserProfile?> watchProfile(String uid);

  Future<void> updatePreferences({
    required String uid,
    required UserPreferences preferences,
    required List<String> excludedTypes,
  });

  Future<void> completeOnboarding({
    required String uid,
    required UserPreferences preferences,
    required List<String> excludedTypes,
  });

  Future<void> updateProfileDesign({
    required String uid,
    required ProfileDesign design,
  });
}

class FirestoreUserProfileRepository implements UserProfileRepository {
  FirestoreUserProfileRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  @override
  Future<void> createProfile(AppUser user) async {
    final email = user.email;
    if (email == null || email.isEmpty) {
      throw const ProfileFailure(
        'Your authenticated account has no email address.',
      );
    }

    final document = _firestore.collection('users').doc(user.uid);
    final profile = UserProfile.initial(uid: user.uid, email: email);

    try {
      await _firestore.runTransaction((transaction) async {
        final existing = await transaction.get(document);
        if (existing.exists) {
          return;
        }
        transaction.set(document, profile.toCreateMap());
      });
    } catch (error) {
      throw _mapProfileError(error);
    }
  }

  @override
  Stream<UserProfile?> watchProfile(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((document) {
      final data = document.data();
      return data == null ? null : UserProfile.fromMap(data);
    });
  }

  @override
  Future<void> updatePreferences({
    required String uid,
    required UserPreferences preferences,
    required List<String> excludedTypes,
  }) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'preferences': preferences.toMap(),
        'excludedTypes': List<String>.from(excludedTypes),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw _mapProfileError(error);
    }
  }

  @override
  Future<void> completeOnboarding({
    required String uid,
    required UserPreferences preferences,
    required List<String> excludedTypes,
  }) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'preferences': preferences.toMap(),
        'excludedTypes': List<String>.from(excludedTypes),
        'onboardingCompleted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw _mapProfileError(error);
    }
  }

  @override
  Future<void> updateProfileDesign({
    required String uid,
    required ProfileDesign design,
  }) async {
    try {
      await _firestore.collection('users').doc(uid).update({
        'profileDesign': {
          'templateId': design.templateId,
          'accentId': design.accentId,
          'featuredArtworkIds': List<String>.from(
            design.featuredArtworkIds,
          ),
        },
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw _mapProfileError(error);
    }
  }

  ProfileFailure _mapProfileError(Object error) {
    if (error is ProfileFailure) {
      return error;
    }
    if (error is FirebaseException && error.code == 'permission-denied') {
      return const ProfileFailure(
        'Profile updates were denied. Please contact support.',
      );
    }
    return const ProfileFailure(
      'Your profile could not be saved. Please try again.',
    );
  }
}
