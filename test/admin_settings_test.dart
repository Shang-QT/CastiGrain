import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/app_user.dart';
import 'package:castigrain/models/business_info.dart';
import 'package:castigrain/screens/admin_settings_screen.dart';
import 'package:castigrain/services/account_security_service.dart';
import 'package:castigrain/theme/app_theme.dart';

import 'support/fake_account_security_service.dart';
import 'support/fake_business_info_repository.dart';
import 'support/fake_supplier_repository.dart';
import 'support/fake_user_repository.dart';

void main() {
  Future<void> pumpSettings(
    WidgetTester tester, {
    required FakeUserRepository users,
    required FakeSupplierRepository suppliers,
    required FakeBusinessInfoRepository business,
    required FakeAccountSecurityService security,
    AppUser? user,
    String? adminUid,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        routes: {'/login': (_) => const Scaffold(body: Text('Login Screen'))},
        home: AdminSettingsScreen(
          user: user,
          adminUid: adminUid,
          userRepository: users,
          supplierRepository: suppliers,
          businessInfoRepository: business,
          accountSecurityService: security,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('renders the settings menu with profile and all sections', (
    tester,
  ) async {
    final admin = testAdminUser();
    await pumpSettings(
      tester,
      users: FakeUserRepository(users: [admin]),
      suppliers: FakeSupplierRepository.seeded(),
      business: FakeBusinessInfoRepository(),
      security: FakeAccountSecurityService(),
      user: admin,
    );

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Admin Profile'), findsOneWidget);
    expect(find.text('Business Information'), findsOneWidget);
    expect(find.text('Supplier Management'), findsOneWidget);
    expect(find.text('Account Security'), findsOneWidget);
    expect(find.text('Log Out'), findsOneWidget);
    expect(find.text('Admin User'), findsOneWidget);
    expect(find.text('admin@castigrain.com'), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-profile-menu')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('settings-business-menu')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-suppliers-menu')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('settings-security-menu')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('security-logout')), findsOneWidget);
  });

  testWidgets('updates admin contact number through the profile repository', (
    tester,
  ) async {
    final admin = testAdminUser();
    final users = FakeUserRepository(users: [admin]);
    await pumpSettings(
      tester,
      users: users,
      suppliers: FakeSupplierRepository.seeded(),
      business: FakeBusinessInfoRepository(),
      security: FakeAccountSecurityService(),
      user: admin,
    );

    await tapVisible(
      tester,
      find.byKey(const ValueKey('settings-profile-menu')),
    );
    expect(find.text('admin@castigrain.com'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('admin-profile-contact-field')),
      '0917 000 1111',
    );
    await tester.tap(find.byKey(const ValueKey('admin-profile-save')));
    await tester.pumpAndSettle();

    expect(users.profileFor(admin.uid)?.contactNumber, '0917 000 1111');
    expect(find.text('Profile updated.'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-profile-menu')), findsOneWidget);
  });

  testWidgets('loads and saves business information', (tester) async {
    final admin = testAdminUser();
    final business = FakeBusinessInfoRepository(
      info: const BusinessInfo(
        name: 'CastiGrain Trading',
        address: '123 Rice Street',
        contactNumber: '0917 111 2222',
      ),
    );
    await pumpSettings(
      tester,
      users: FakeUserRepository(users: [admin]),
      suppliers: FakeSupplierRepository.seeded(),
      business: business,
      security: FakeAccountSecurityService(),
      user: admin,
    );

    await tapVisible(
      tester,
      find.byKey(const ValueKey('settings-business-menu')),
    );
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('business-name-field')),
          )
          .controller
          ?.text,
      'CastiGrain Trading',
    );

    await tester.enterText(
      find.byKey(const ValueKey('business-name-field')),
      'CastiGrain Rice Trading',
    );
    await tester.enterText(
      find.byKey(const ValueKey('business-address-field')),
      '456 Grain Avenue',
    );
    await tester.enterText(
      find.byKey(const ValueKey('business-contact-field')),
      '0918 222 3333',
    );
    await tester.tap(find.byKey(const ValueKey('business-save')));
    await tester.pumpAndSettle();

    expect(business.info?.name, 'CastiGrain Rice Trading');
    expect(business.info?.address, '456 Grain Avenue');
    expect(business.info?.contactNumber, '0918 222 3333');
    expect(find.text('Business information saved.'), findsOneWidget);
  });

  testWidgets('validates required business fields', (tester) async {
    final admin = testAdminUser();
    final business = FakeBusinessInfoRepository();
    await pumpSettings(
      tester,
      users: FakeUserRepository(users: [admin]),
      suppliers: FakeSupplierRepository.seeded(),
      business: business,
      security: FakeAccountSecurityService(),
      user: admin,
    );

    await tapVisible(
      tester,
      find.byKey(const ValueKey('settings-business-menu')),
    );
    await tester.tap(find.byKey(const ValueKey('business-save')));
    await tester.pumpAndSettle();

    expect(find.text('Business name is required.'), findsOneWidget);
    expect(find.text('Business address is required.'), findsOneWidget);
    expect(find.text('Business contact number is required.'), findsOneWidget);
    expect(business.saveCount, 0);
  });

  testWidgets('searches suppliers by name or phone and handles empty results', (
    tester,
  ) async {
    final admin = testAdminUser();
    await pumpSettings(
      tester,
      users: FakeUserRepository(users: [admin]),
      suppliers: FakeSupplierRepository.seeded(),
      business: FakeBusinessInfoRepository(),
      security: FakeAccountSecurityService(),
      user: admin,
    );

    await tapVisible(
      tester,
      find.byKey(const ValueKey('settings-suppliers-menu')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('suppliers-search-field')),
      '0918',
    );
    await tester.pump();

    expect(find.text('Bulacan Rice Mill'), findsNothing);
    expect(find.text('Central Luzon Grains'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('suppliers-search-field')),
      'does not exist',
    );
    await tester.pump();

    expect(find.text('No suppliers found'), findsOneWidget);

    await tester.ensureVisible(find.text('Clear search'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Clear search'));
    await tester.pumpAndSettle();

    expect(find.text('Bulacan Rice Mill'), findsOneWidget);
    expect(find.text('Central Luzon Grains'), findsOneWidget);
  });

  testWidgets('adds, edits, archives, and restores suppliers', (tester) async {
    final admin = testAdminUser();
    final suppliers = FakeSupplierRepository.seeded();
    await pumpSettings(
      tester,
      users: FakeUserRepository(users: [admin]),
      suppliers: suppliers,
      business: FakeBusinessInfoRepository(),
      security: FakeAccountSecurityService(),
      user: admin,
    );

    await tapVisible(
      tester,
      find.byKey(const ValueKey('settings-suppliers-menu')),
    );
    await tapVisible(tester, find.byKey(const ValueKey('add-supplier-button')));

    await tester.enterText(
      find.byKey(const ValueKey('supplier-name-field')),
      'Batangas Grain Co.',
    );
    await tester.enterText(
      find.byKey(const ValueKey('supplier-phone-field')),
      '0919 555 0300',
    );
    await tester.tap(find.byKey(const ValueKey('supplier-save-button')));
    await tester.pumpAndSettle();

    expect(find.text('Batangas Grain Co.'), findsOneWidget);
    expect(find.text('Supplier added.'), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('supplier-edit-sup1')));
    await tester.enterText(
      find.byKey(const ValueKey('supplier-name-field')),
      'Bulacan Rice Mill Inc.',
    );
    await tester.tap(find.byKey(const ValueKey('supplier-save-button')));
    await tester.pumpAndSettle();

    expect(find.text('Bulacan Rice Mill Inc.'), findsOneWidget);
    expect(suppliers.findSupplier('sup1')?.name, 'Bulacan Rice Mill Inc.');

    await tapVisible(
      tester,
      find.byKey(const ValueKey('supplier-archive-sup1')),
    );

    expect(find.text('Archive supplier?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('confirm-destructive-action')));
    await tester.pumpAndSettle();

    expect(suppliers.findSupplier('sup1')?.isArchived, isTrue);
    expect(find.text('Archived'), findsOneWidget);

    await tapVisible(
      tester,
      find.byKey(const ValueKey('supplier-archive-sup1')),
    );

    expect(suppliers.findSupplier('sup1')?.isArchived, isFalse);
  });

  testWidgets('validates and changes the administrator password', (
    tester,
  ) async {
    final admin = testAdminUser();
    final security = FakeAccountSecurityService();
    await pumpSettings(
      tester,
      users: FakeUserRepository(users: [admin]),
      suppliers: FakeSupplierRepository.seeded(),
      business: FakeBusinessInfoRepository(),
      security: security,
      user: admin,
    );

    await tapVisible(
      tester,
      find.byKey(const ValueKey('settings-security-menu')),
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('security-change-password')),
    );

    await tester.enterText(
      find.byKey(const ValueKey('current-password-field')),
      'oldpassword',
    );
    await tester.enterText(
      find.byKey(const ValueKey('new-password-field')),
      'newpassword',
    );
    await tester.enterText(
      find.byKey(const ValueKey('confirm-password-field')),
      'different',
    );
    await tester.tap(find.byKey(const ValueKey('password-save-button')));
    await tester.pump();

    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(security.changePasswordCalls, 0);

    await tester.enterText(
      find.byKey(const ValueKey('confirm-password-field')),
      'newpassword',
    );
    await tester.tap(find.byKey(const ValueKey('password-save-button')));
    await tester.pumpAndSettle();

    expect(security.currentPassword, 'oldpassword');
    expect(security.newPassword, 'newpassword');
    expect(find.text('Password updated.'), findsOneWidget);
  });

  testWidgets('shows password change errors from the security service', (
    tester,
  ) async {
    final admin = testAdminUser();
    final security = FakeAccountSecurityService()
      ..changePasswordError = const AccountSecurityException(
        'Current password is incorrect.',
      );
    await pumpSettings(
      tester,
      users: FakeUserRepository(users: [admin]),
      suppliers: FakeSupplierRepository.seeded(),
      business: FakeBusinessInfoRepository(),
      security: security,
      user: admin,
    );

    await tapVisible(
      tester,
      find.byKey(const ValueKey('settings-security-menu')),
    );
    await tapVisible(
      tester,
      find.byKey(const ValueKey('security-change-password')),
    );
    await tester.enterText(
      find.byKey(const ValueKey('current-password-field')),
      'wrongpassword',
    );
    await tester.enterText(
      find.byKey(const ValueKey('new-password-field')),
      'newpassword',
    );
    await tester.enterText(
      find.byKey(const ValueKey('confirm-password-field')),
      'newpassword',
    );
    await tester.tap(find.byKey(const ValueKey('password-save-button')));
    await tester.pumpAndSettle();

    expect(find.text('Current password is incorrect.'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('current-password-field')),
      findsOneWidget,
    );
  });

  testWidgets('confirms logout and returns to the login screen', (
    tester,
  ) async {
    final admin = testAdminUser();
    final security = FakeAccountSecurityService();
    await pumpSettings(
      tester,
      users: FakeUserRepository(users: [admin]),
      suppliers: FakeSupplierRepository.seeded(),
      business: FakeBusinessInfoRepository(),
      security: security,
      user: admin,
    );

    await tapVisible(tester, find.byKey(const ValueKey('security-logout')));

    expect(find.text('Log out?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(security.signedOut, isFalse);
    expect(find.text('Admin Profile'), findsOneWidget);

    await tapVisible(tester, find.byKey(const ValueKey('security-logout')));
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();

    expect(security.signedOut, isTrue);
    expect(find.text('Login Screen'), findsOneWidget);
  });

  testWidgets('loads profile from the user repository when no user is passed', (
    tester,
  ) async {
    final admin = testAdminUser();
    final users = FakeUserRepository(users: [admin]);
    await pumpSettings(
      tester,
      users: users,
      suppliers: FakeSupplierRepository.seeded(),
      business: FakeBusinessInfoRepository(),
      security: FakeAccountSecurityService(),
      user: null,
      adminUid: admin.uid,
    );

    expect(find.text('Admin Profile'), findsOneWidget);
    expect(find.text('Admin User'), findsWidgets);
  });

  testWidgets('renders on a compact screen without overflow', (tester) async {
    final admin = testAdminUser();
    await pumpSettings(
      tester,
      users: FakeUserRepository(users: [admin]),
      suppliers: FakeSupplierRepository.seeded(),
      business: FakeBusinessInfoRepository(
        info: const BusinessInfo(
          name: 'CastiGrain Trading',
          address: '123 Rice Street',
          contactNumber: '0917 111 2222',
        ),
      ),
      security: FakeAccountSecurityService(),
      user: admin,
      size: const Size(320, 568),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Account Security'), findsOneWidget);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('settings-suppliers-menu')),
    );
    expect(tester.takeException(), isNull);
    expect(
      find.byKey(const ValueKey('suppliers-search-field')),
      findsOneWidget,
    );
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -900),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Bulacan Rice Mill'), findsOneWidget);
  });
}
