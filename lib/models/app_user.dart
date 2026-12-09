import 'package:cloud_firestore/cloud_firestore.dart';

/// Application role stored in `users/{uid}`.
///
/// Registration always creates a [customer]. Admin accounts must be provisioned
/// by an operator (Firebase Console or trusted server code); the client never
/// offers a role picker.
enum UserRole {
  admin('admin', 'Administrator'),
  customer('customer', 'Customer');

  const UserRole(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static UserRole fromStorage(
    Object? value, {
    UserRole fallback = UserRole.customer,
  }) {
    for (final role in values) {
      if (role.storageValue == value) return role;
    }
    return fallback;
  }
}

/// Account profile associated with a Firebase Authentication UID.
class AppUser {
  const AppUser({
    required this.uid,
    required this.email,
    required this.fullName,
    required this.role,
    this.contactNumber,
    this.photoUrl,
    this.createdAt,
    this.updatedAt,
  });

  final String uid;
  final String email;
  final String fullName;
  final String? contactNumber;

  /// Download URL of the customer's uploaded profile image, if any.
  final String? photoUrl;
  final UserRole role;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get hasPhoto => (photoUrl ?? '').trim().isNotEmpty;

  bool get isAdmin => role == UserRole.admin;

  bool get isCustomer => role == UserRole.customer;

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      final emailName = email.split('@').first;
      return emailName.isEmpty ? '?' : emailName.substring(0, 1).toUpperCase();
    }
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  AppUser copyWith({
    String? fullName,
    String? contactNumber,
    bool clearContactNumber = false,
    String? photoUrl,
    bool clearPhotoUrl = false,
    UserRole? role,
    DateTime? updatedAt,
  }) {
    return AppUser(
      uid: uid,
      email: email,
      fullName: fullName ?? this.fullName,
      contactNumber: clearContactNumber
          ? null
          : contactNumber ?? this.contactNumber,
      photoUrl: clearPhotoUrl ? null : photoUrl ?? this.photoUrl,
      role: role ?? this.role,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory AppUser.fromMap(String uid, Map<String, dynamic> map) {
    final rawEmail = map['email'];
    final rawName = map['fullName'];
    final email = rawEmail is String && rawEmail.trim().isNotEmpty
        ? rawEmail.trim()
        : '';
    final fullName = rawName is String && rawName.trim().isNotEmpty
        ? rawName.trim()
        : email.split('@').first;

    return AppUser(
      uid: uid,
      email: email,
      fullName: fullName,
      contactNumber: _optionalString(map['contactNumber']),
      photoUrl: _optionalString(map['photoUrl']),
      role: UserRole.fromStorage(map['role']),
      createdAt: _optionalDate(map['createdAt']),
      updatedAt: _optionalDate(map['updatedAt']),
    );
  }

  /// Fields written for every new customer registration.
  ///
  /// Kept as a named helper so tests can assert that registration can only
  /// create the [UserRole.customer] role.
  static Map<String, dynamic> customerRegistrationFields({
    required String uid,
    required String email,
    required String fullName,
  }) {
    return {
      'uid': uid,
      'email': email.trim(),
      'fullName': fullName.trim(),
      'contactNumber': null,
      'photoUrl': null,
      'role': UserRole.customer.storageValue,
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }
}

DateTime? _optionalDate(Object? value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return null;
}

String? _optionalString(Object? value) {
  if (value is String && value.trim().isNotEmpty) return value.trim();
  return null;
}
