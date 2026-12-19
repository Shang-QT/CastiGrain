import 'package:castigrain/services/account_security_service.dart';

/// In-memory account security service for widget tests.
class FakeAccountSecurityService implements AccountSecurityService {
  String? currentPassword;
  String? newPassword;
  int changePasswordCalls = 0;
  bool signedOut = false;
  int signOutCalls = 0;
  AccountSecurityException? changePasswordError;

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    changePasswordCalls++;
    final error = changePasswordError;
    if (error != null) throw error;
    this.currentPassword = currentPassword;
    this.newPassword = newPassword;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
    signedOut = true;
  }
}
