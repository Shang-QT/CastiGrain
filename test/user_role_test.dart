import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/app_user.dart';

import 'support/fake_user_repository.dart';

void main() {
  group('role assignment', () {
    test('registration fields are always the customer role', () {
      final fields = AppUser.customerRegistrationFields(
        uid: 'uid-1',
        email: ' new.customer@example.com ',
        fullName: ' New Customer ',
      );

      expect(fields['role'], UserRole.customer.storageValue);
      expect(fields['role'], isNot(UserRole.admin.storageValue));
      expect(fields['uid'], 'uid-1');
      expect(fields['email'], 'new.customer@example.com');
      expect(fields['fullName'], 'New Customer');
    });

    test('unknown or malformed stored roles fall back to customer', () {
      expect(UserRole.fromStorage('admin'), UserRole.admin);
      expect(UserRole.fromStorage('customer'), UserRole.customer);
      expect(UserRole.fromStorage('superuser'), UserRole.customer);
      expect(UserRole.fromStorage(null), UserRole.customer);
      expect(UserRole.fromStorage(42), UserRole.customer);
    });

    test('a profile cannot be promoted to admin by editing fields', () async {
      final repository = FakeUserRepository(users: [testCustomerUser()]);

      final updated = await repository.updateProfile(
        uid: 'customer-uid',
        fullName: 'Juanita Cruz',
        contactNumber: '0917 123 4567',
      );

      expect(updated.role, UserRole.customer);
      expect(updated.email, 'juan@example.com');
      expect(repository.profileFor('customer-uid')!.role, UserRole.customer);
    });

    test('existing profiles keep their admin role during sign-in', () async {
      final repository = FakeUserRepository(users: [testAdminUser()]);

      final profile = await repository.ensureProfile(
        uid: 'admin-uid',
        email: 'admin@castigrain.com',
        displayName: 'Admin User',
      );

      expect(profile.role, UserRole.admin);
    });

    test('new sign-ins without a profile are created as customers', () async {
      final repository = FakeUserRepository();

      final profile = await repository.ensureProfile(
        uid: 'new-uid',
        email: 'new@example.com',
        displayName: 'New Person',
      );

      expect(profile.role, UserRole.customer);
      expect(profile.fullName, 'New Person');
      expect(repository.profileFor('new-uid')!.role, UserRole.customer);
    });
  });
}
