import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_user.dart';
import 'user_repository.dart';

/// Firestore-backed account profiles.
///
/// `users/{uid}` stores `role`, `fullName`, `email`, `contactNumber`, and
/// lifecycle timestamps. Security rules make `role` immutable for the account
/// owner after creation.
class FirestoreUserRepository implements UserRepository {
  FirestoreUserRepository({this.firestore});

  static const String usersCollection = 'users';

  final FirebaseFirestore? firestore;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection(usersCollection);

  @override
  Future<AppUser?> fetchProfile(String uid) async {
    final snapshot = await _users.doc(uid).get();
    final data = snapshot.data();
    if (!snapshot.exists || data == null) return null;
    return AppUser.fromMap(snapshot.id, data);
  }

  @override
  Stream<AppUser?> watchProfile(String uid) {
    return _users.doc(uid).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) return null;
      return AppUser.fromMap(snapshot.id, data);
    });
  }

  @override
  Future<AppUser> ensureProfile({
    required String uid,
    required String email,
    required String? displayName,
  }) async {
    final existing = await fetchProfile(uid);
    if (existing != null) return existing;

    final trimmedName = displayName?.trim();
    final fullName = (trimmedName == null || trimmedName.isEmpty)
        ? email.split('@').first
        : trimmedName;
    return createCustomerProfile(uid: uid, email: email, fullName: fullName);
  }

  @override
  Future<AppUser> createCustomerProfile({
    required String uid,
    required String email,
    required String fullName,
  }) async {
    final trimmedEmail = email.trim();
    final trimmedName = fullName.trim();
    if (uid.isEmpty) {
      throw const UserProfileException('The account could not be prepared.');
    }
    if (trimmedEmail.isEmpty) {
      throw const UserProfileException('An email address is required.');
    }
    if (trimmedName.isEmpty) {
      throw const UserProfileException('A full name is required.');
    }

    final reference = _users.doc(uid);
    final existing = await reference.get();
    final existingData = existing.data();
    // Never overwrite an existing profile (especially an administrator) just
    // because a stale client retried registration.
    if (existing.exists && existingData != null) {
      return AppUser.fromMap(existing.id, existingData);
    }

    await reference.set(
      AppUser.customerRegistrationFields(
        uid: uid,
        email: trimmedEmail,
        fullName: trimmedName,
      ),
    );

    final now = DateTime.now();
    return AppUser(
      uid: uid,
      email: trimmedEmail,
      fullName: trimmedName,
      role: UserRole.customer,
      createdAt: now,
      updatedAt: now,
    );
  }

  @override
  Future<AppUser> updateProfile({
    required String uid,
    required String fullName,
    String? contactNumber,
    String? photoUrl,
    bool removePhoto = false,
  }) async {
    final trimmedName = fullName.trim();
    if (trimmedName.isEmpty) {
      throw const UserProfileException('Enter your full name.');
    }
    final trimmedContact = contactNumber?.trim();
    if (trimmedContact != null && trimmedContact.length > 40) {
      throw const UserProfileException(
        'Contact number must be 40 characters or fewer.',
      );
    }
    final trimmedPhoto = photoUrl?.trim();
    if (!removePhoto &&
        trimmedPhoto != null &&
        trimmedPhoto.isNotEmpty &&
        !trimmedPhoto.startsWith('https://')) {
      throw const UserProfileException(
        'The profile photo link is not valid. Please try again.',
      );
    }

    final reference = _users.doc(uid);
    await reference.update({
      'fullName': trimmedName,
      'contactNumber': (trimmedContact == null || trimmedContact.isEmpty)
          ? null
          : trimmedContact,
      if (removePhoto)
        'photoUrl': null
      else if (trimmedPhoto != null && trimmedPhoto.isNotEmpty)
        'photoUrl': trimmedPhoto,
      'updatedAt': FieldValue.serverTimestamp(),
    });

    final updated = await fetchProfile(uid);
    if (updated == null) {
      throw const UserProfileException('Your profile could not be reloaded.');
    }
    return updated;
  }
}
