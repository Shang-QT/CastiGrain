import 'dart:async';

import 'package:castigrain/models/app_user.dart';
import 'package:castigrain/services/user_repository.dart';

/// In-memory user profile repository for widget tests.
class FakeUserRepository implements UserRepository {
  FakeUserRepository({List<AppUser>? users}) : _users = [...?users];

  final List<AppUser> _users;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  List<AppUser> get users => List.unmodifiable(_users);

  AppUser? profileFor(String uid) {
    for (final user in _users) {
      if (user.uid == uid) return user;
    }
    return null;
  }

  void seed(AppUser user) {
    _users.removeWhere((existing) => existing.uid == user.uid);
    _users.add(user);
    _notify();
  }

  @override
  Future<AppUser?> fetchProfile(String uid) async => profileFor(uid);

  @override
  Stream<AppUser?> watchProfile(String uid) async* {
    yield profileFor(uid);
    await for (final _ in _changes.stream) {
      yield profileFor(uid);
    }
  }

  @override
  Future<AppUser> ensureProfile({
    required String uid,
    required String email,
    required String? displayName,
  }) async {
    final existing = profileFor(uid);
    if (existing != null) return existing;
    return createCustomerProfile(
      uid: uid,
      email: email,
      fullName: (displayName == null || displayName.trim().isEmpty)
          ? email.split('@').first
          : displayName,
    );
  }

  @override
  Future<AppUser> createCustomerProfile({
    required String uid,
    required String email,
    required String fullName,
  }) async {
    final existing = profileFor(uid);
    if (existing != null) return existing;
    final now = DateTime(2026, 12, 8);
    final user = AppUser(
      uid: uid,
      email: email.trim(),
      fullName: fullName.trim(),
      role: UserRole.customer,
      createdAt: now,
      updatedAt: now,
    );
    _users.add(user);
    _notify();
    return user;
  }

  @override
  Future<AppUser> updateProfile({
    required String uid,
    required String fullName,
    String? contactNumber,
    String? photoUrl,
    bool removePhoto = false,
  }) async {
    final index = _users.indexWhere((user) => user.uid == uid);
    if (index == -1) {
      throw const UserProfileException('This profile no longer exists.');
    }
    final trimmedName = fullName.trim();
    if (trimmedName.isEmpty) {
      throw const UserProfileException('Enter your full name.');
    }
    final updated = _users[index].copyWith(
      fullName: trimmedName,
      contactNumber: contactNumber,
      clearContactNumber: (contactNumber ?? '').trim().isEmpty,
      photoUrl: photoUrl,
      clearPhotoUrl: removePhoto,
      updatedAt: DateTime(2026, 12, 9),
    );
    _users[index] = updated;
    _notify();
    return updated;
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }
}

AppUser testAdminUser({String uid = 'admin-uid'}) => AppUser(
  uid: uid,
  email: 'admin@castigrain.com',
  fullName: 'Admin User',
  role: UserRole.admin,
  createdAt: DateTime(2026, 1, 2),
  updatedAt: DateTime(2026, 1, 2),
);

AppUser testCustomerUser({
  String uid = 'customer-uid',
  String fullName = 'Juan Dela Cruz',
  String? contactNumber,
  String? photoUrl,
}) => AppUser(
  uid: uid,
  email: 'juan@example.com',
  fullName: fullName,
  contactNumber: contactNumber,
  photoUrl: photoUrl,
  role: UserRole.customer,
  createdAt: DateTime(2026, 2, 3),
  updatedAt: DateTime(2026, 2, 3),
);
