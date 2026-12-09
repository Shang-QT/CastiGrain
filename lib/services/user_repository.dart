import '../models/app_user.dart';

/// Thrown when an account/profile operation cannot be completed.
class UserProfileException implements Exception {
  const UserProfileException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Storage for `users/{uid}` account profiles and roles.
abstract class UserRepository {
  /// Reads a profile without creating one.
  Future<AppUser?> fetchProfile(String uid);

  /// Watches a profile. Emits null when the document does not exist.
  Stream<AppUser?> watchProfile(String uid);

  /// Resolves the profile for a signed-in account.
  ///
  /// Existing accounts without a profile document are treated as customers so
  /// legacy accounts cannot accidentally gain administrative access.
  Future<AppUser> ensureProfile({
    required String uid,
    required String email,
    required String? displayName,
  });

  /// Creates the Firestore profile for a newly registered account.
  ///
  /// The role is always [UserRole.customer]; the UI never accepts a role.
  Future<AppUser> createCustomerProfile({
    required String uid,
    required String email,
    required String fullName,
  });

  /// Updates customer-editable profile fields only.
  ///
  /// Pass [photoUrl] to replace the profile image, or [removePhoto] to clear it.
  /// Role, email, UID, and creation time are never changed.
  Future<AppUser> updateProfile({
    required String uid,
    required String fullName,
    String? contactNumber,
    String? photoUrl,
    bool removePhoto = false,
  });
}
