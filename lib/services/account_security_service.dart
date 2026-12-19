import 'package:firebase_auth/firebase_auth.dart';

/// Thrown when an account security operation cannot be completed.
class AccountSecurityException implements Exception {
  const AccountSecurityException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Account security operations used by Admin Settings.
abstract class AccountSecurityService {
  /// Reauthenticates the current account and changes its password.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// Signs the current account out of Firebase Authentication.
  Future<void> signOut();
}

/// Firebase Authentication implementation of [AccountSecurityService].
class FirebaseAccountSecurityService implements AccountSecurityService {
  FirebaseAccountSecurityService({this.auth});

  final FirebaseAuth? auth;

  FirebaseAuth get _firebaseAuth => auth ?? FirebaseAuth.instance;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final FirebaseAuth auth;
    try {
      auth = _firebaseAuth;
    } catch (_) {
      throw const AccountSecurityException(
        'Authentication is unavailable right now. Please try again.',
      );
    }

    final user = auth.currentUser;
    if (user == null) {
      throw const AccountSecurityException('You are not signed in.');
    }

    final hasPasswordProvider = user.providerData.any(
      (provider) => provider.providerId == 'password',
    );
    if (!hasPasswordProvider) {
      throw const AccountSecurityException(
        'This account signs in with Google and does not use a password.',
      );
    }

    final email = user.email ?? '';
    if (email.isEmpty) {
      throw const AccountSecurityException(
        'This account has no email address for password changes.',
      );
    }

    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: currentPassword),
      );
    } on FirebaseAuthException catch (error) {
      throw AccountSecurityException(_reauthenticationMessage(error));
    } catch (_) {
      throw const AccountSecurityException(
        'Your current password could not be verified. Please try again.',
      );
    }

    try {
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (error) {
      throw AccountSecurityException(_updatePasswordMessage(error));
    } catch (_) {
      throw const AccountSecurityException(
        'Unable to update your password. Please try again.',
      );
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _firebaseAuth.signOut();
    } on AccountSecurityException {
      rethrow;
    } catch (_) {
      throw const AccountSecurityException('Unable to log out right now.');
    }
  }

  String _reauthenticationMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-login-credentials':
      case 'user-not-found':
      case 'user-mismatch':
        return 'Current password is incorrect.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      default:
        return 'Your current password could not be verified. Please try again.';
    }
  }

  String _updatePasswordMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'weak-password':
        return 'New password is too weak. Use at least 6 characters.';
      case 'requires-recent-login':
        return 'Please verify your current password and try again.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
        return 'Network error. Check your connection and try again.';
      default:
        return 'Unable to update your password. Please try again.';
    }
  }
}
