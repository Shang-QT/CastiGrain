import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/app_user.dart';
import 'package:castigrain/models/customer_order.dart';
import 'package:castigrain/models/product.dart';
import 'package:castigrain/models/sale.dart';
import 'package:castigrain/screens/customer/customer_shell.dart';
import 'package:castigrain/theme/app_theme.dart';
import 'package:castigrain/widgets/app_bottom_nav.dart';

import 'support/fake_customer_order_repository.dart';
import 'support/fake_inventory_repository.dart';
import 'support/fake_profile_photo_repository.dart';
import 'support/fake_user_repository.dart';

CustomerOrder _order({
  required String id,
  required String reference,
  required String createdBy,
  CustomerOrderStatus status = CustomerOrderStatus.pending,
  String productName = 'Dinorado Rice',
  SackSize sackSize = SackSize.kg25,
  int quantity = 1,
  double price = 800,
  DateTime? createdAt,
  String? rejectionReason,
}) {
  final created = createdAt ?? DateTime(2026, 12, 8, 10, 15);
  return CustomerOrder(
    id: id,
    reference: reference,
    createdAt: created,
    createdBy: createdBy,
    items: [
      SaleItem(
        productId: 'p1',
        productName: productName,
        sackSize: sackSize,
        quantitySacks: quantity,
        pricePerSack: price,
        subtotal: quantity * price,
      ),
    ],
    totalAmount: quantity * price,
    status: status,
    confirmedAt:
        status == CustomerOrderStatus.confirmed ||
            status == CustomerOrderStatus.completed
        ? created
        : null,
    rejectedAt: status == CustomerOrderStatus.rejected ? created : null,
    rejectionReason: rejectionReason,
    completedAt: status == CustomerOrderStatus.completed ? created : null,
    saleId: status == CustomerOrderStatus.completed ? 'sale-1' : null,
  );
}

void main() {
  Future<FakeCustomerOrderRepository> pumpCustomerShell(
    WidgetTester tester, {
    Size size = const Size(390, 1000),
    int initialIndex = 0,
    List<CustomerOrder>? orders,
    FakeUserRepository? userRepository,
    AppUser? user,
    Future<void> Function()? onLogout,
    FakeProfilePhotoRepository? photoRepository,
    Future<Uint8List?> Function()? pickImage,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final customer = user ?? testCustomerUser();
    final users = userRepository ?? FakeUserRepository(users: [customer]);
    final orderRepository = FakeCustomerOrderRepository(orders: orders);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        routes: {'/login': (_) => const Scaffold(body: Text('Login route'))},
        home: CustomerShell(
          user: customer,
          initialIndex: initialIndex,
          inventoryRepository: FakeInventoryRepository.seeded(),
          customerOrderRepository: orderRepository,
          userRepository: users,
          onLogout: onLogout ?? () async {},
          photoRepository: photoRepository,
          pickImage: pickImage,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return orderRepository;
  }

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('customer shell exposes only customer navigation', (
    tester,
  ) async {
    await pumpCustomerShell(tester);

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('My Orders'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Dashboard'), findsNothing);
    expect(find.text('Inventory'), findsNothing);
    expect(find.text('Purchases'), findsNothing);
    expect(find.textContaining('Hi,'), findsOneWidget);
  });

  testWidgets('customer browses inventory and adds a sack size', (
    tester,
  ) async {
    await pumpCustomerShell(tester);

    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(find.text('₱800.00'), findsOneWidget);
    expect(find.text('25 kg'), findsWidgets);
    expect(find.text('50 kg'), findsWidgets);
    expect(find.text('Old Crop Rice'), findsNothing);

    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();
    expect(
      find.byKey(const ValueKey('customer-add-product-dialog')),
      findsOneWidget,
    );
    expect(find.text('Product details'), findsOneWidget);
    expect(find.text('₱800.00 / sack'), findsOneWidget);
    expect(find.text('₱32.00 / kg'), findsOneWidget);
    expect(find.text('Quantity'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('customer-add-to-cart')));
    await tester.pumpAndSettle();

    await tapTab(tester, 'Cart');
    expect(find.text('Shopping Cart'), findsOneWidget);
    expect(find.byKey(const ValueKey('customer-cart-total')), findsOneWidget);
  });

  testWidgets('clear button empties the cart', (tester) async {
    await pumpCustomerShell(tester);

    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('customer-add-to-cart')));
    await tester.pumpAndSettle();

    await tapTab(tester, 'Cart');
    expect(find.byKey(const ValueKey('customer-cart-total')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('customer-clear-cart')));
    await tester.pumpAndSettle();

    expect(find.text('Your cart is empty.'), findsOneWidget);
  });

  testWidgets('submitting stores the order for the signed-in customer', (
    tester,
  ) async {
    final repository = await pumpCustomerShell(tester);

    await tester.tap(find.text('Add').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('customer-add-to-cart')));
    await tester.pumpAndSettle();

    await tapTab(tester, 'Cart');
    await tester.tap(find.byKey(const ValueKey('customer-submit-order')));
    await tester.pumpAndSettle();

    expect(find.text('Order Submitted'), findsOneWidget);
    expect(find.textContaining('ORD-'), findsOneWidget);

    final order = repository.orders.single;
    expect(order.status, CustomerOrderStatus.pending);
    expect(order.createdBy, 'customer-uid');
    expect(order.items, hasLength(1));
    expect(order.totalAmount, 800);

    await tester.tap(find.byKey(const ValueKey('customer-new-order')));
    await tester.pumpAndSettle();

    expect(find.textContaining('Hi,'), findsOneWidget);
    await tapTab(tester, 'Cart');
    expect(find.text('Your cart is empty.'), findsOneWidget);
  });

  testWidgets('My Orders shows only this customer and all statuses', (
    tester,
  ) async {
    await pumpCustomerShell(
      tester,
      size: const Size(390, 2200),
      initialIndex: 2,
      orders: [
        _order(
          id: 'own-1',
          reference: 'ORD-OWN-PENDING',
          createdBy: 'customer-uid',
        ),
        _order(
          id: 'own-2',
          reference: 'ORD-OWN-CONFIRMED',
          createdBy: 'customer-uid',
          status: CustomerOrderStatus.confirmed,
        ),
        _order(
          id: 'own-4',
          reference: 'ORD-OWN-COMPLETED',
          createdBy: 'customer-uid',
          status: CustomerOrderStatus.completed,
        ),
        _order(
          id: 'own-5',
          reference: 'ORD-OWN-REJECTED',
          createdBy: 'customer-uid',
          status: CustomerOrderStatus.rejected,
          rejectionReason: 'Out of stock',
        ),
        _order(
          id: 'other-1',
          reference: 'ORD-OTHER-CUSTOMER',
          createdBy: 'someone-else',
        ),
      ],
    );

    expect(find.text('ORD-OWN-PENDING'), findsOneWidget);
    expect(find.text('ORD-OWN-CONFIRMED'), findsOneWidget);
    expect(find.text('ORD-OWN-COMPLETED'), findsOneWidget);
    expect(find.text('ORD-OWN-REJECTED'), findsOneWidget);
    expect(find.text('ORD-OTHER-CUSTOMER'), findsNothing);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Confirmed'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('Store pickup'), findsWidgets);
    expect(find.text('Reason: Out of stock'), findsOneWidget);
    expect(
      find.text('Store pickup only · submitted orders are read-only'),
      findsNothing,
    );
    // Submitted orders are read-only.
    expect(find.byType(TextFormField), findsNothing);
  });

  testWidgets('My Orders hides extra products behind View more', (
    tester,
  ) async {
    final order = CustomerOrder(
      id: 'multi',
      reference: 'ORD-MULTI-ITEMS',
      createdAt: DateTime(2026, 12, 8, 10, 15),
      createdBy: 'customer-uid',
      items: [
        for (var i = 1; i <= 5; i++)
          SaleItem(
            productId: 'p$i',
            productName: 'Product $i',
            sackSize: SackSize.kg25,
            quantitySacks: 1,
            pricePerSack: 800,
            subtotal: 800,
          ),
      ],
      totalAmount: 4000,
      status: CustomerOrderStatus.pending,
    );
    await pumpCustomerShell(
      tester,
      size: const Size(390, 1400),
      initialIndex: 2,
      orders: [order],
    );

    expect(find.text('Product 1'), findsOneWidget);
    expect(find.text('Product 2'), findsOneWidget);
    expect(find.text('Product 3'), findsOneWidget);
    expect(find.text('Product 4'), findsNothing);
    expect(find.text('Product 5'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('order-view-more-multi')));
    await tester.pumpAndSettle();
    expect(find.text('Product 4'), findsOneWidget);
    expect(find.text('Product 5'), findsOneWidget);
    expect(find.text('View less'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('order-view-more-multi')));
    await tester.pumpAndSettle();
    expect(find.text('Product 4'), findsNothing);
    expect(find.text('View more'), findsOneWidget);
  });

  testWidgets('My Orders paginates orders ten per page', (tester) async {
    await pumpCustomerShell(
      tester,
      size: const Size(390, 4000),
      initialIndex: 2,
      orders: [
        for (var i = 1; i <= 12; i++)
          _order(
            id: 'page-$i',
            reference: 'ORD-PAGE-${i.toString().padLeft(2, '0')}',
            createdBy: 'customer-uid',
            createdAt: DateTime(2026, 12, 8, 10).add(Duration(minutes: i)),
          ),
      ],
    );

    expect(find.text('Page 1 of 2'), findsOneWidget);
    expect(find.text('ORD-PAGE-12'), findsOneWidget);
    expect(find.text('ORD-PAGE-03'), findsOneWidget);
    expect(find.text('ORD-PAGE-02'), findsNothing);
    expect(find.text('ORD-PAGE-01'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('orders-next-page')));
    await tester.pumpAndSettle();

    expect(find.text('Page 2 of 2'), findsOneWidget);
    expect(find.text('ORD-PAGE-02'), findsOneWidget);
    expect(find.text('ORD-PAGE-01'), findsOneWidget);
    expect(find.text('ORD-PAGE-12'), findsNothing);
  });

  testWidgets('customer updates profile and logs out', (tester) async {
    var loggedOut = false;
    final users = FakeUserRepository(users: [testCustomerUser()]);
    await pumpCustomerShell(
      tester,
      initialIndex: 3,
      userRepository: users,
      onLogout: () async {
        loggedOut = true;
      },
    );

    expect(find.text('Profile'), findsWidgets);
    expect(find.text('juan@example.com'), findsWidgets);
    expect(find.text('Customer'), findsWidgets);
    // Fields are read-only until the customer chooses Edit Details.
    expect(
      tester
          .widget<TextFormField>(
            find.byKey(const ValueKey('profile-full-name')),
          )
          .enabled,
      isFalse,
    );

    await tester.drag(
      find.byKey(const ValueKey('profile-scroll')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-edit')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('profile-full-name')),
      'Juanita Cruz',
    );
    await tester.enterText(
      find.byKey(const ValueKey('profile-contact')),
      '0917 123 4567',
    );
    await tester.drag(
      find.byKey(const ValueKey('profile-scroll')),
      const Offset(0, -260),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-save')));
    await tester.pumpAndSettle();

    expect(users.profileFor('customer-uid')!.fullName, 'Juanita Cruz');
    expect(users.profileFor('customer-uid')!.contactNumber, '0917 123 4567');
    expect(find.text('Profile updated.'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-edit')), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('profile-scroll')),
      const Offset(0, -220),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-logout')));
    await tester.pumpAndSettle();
    expect(find.text('Log out?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Log out'));
    await tester.pumpAndSettle();
    expect(loggedOut, isTrue);
  });

  testWidgets('customer uploads a profile photo while editing', (tester) async {
    final users = FakeUserRepository(users: [testCustomerUser()]);
    final photos = FakeProfilePhotoRepository(
      url: 'https://example.com/avatar.jpg',
    );
    await pumpCustomerShell(
      tester,
      initialIndex: 3,
      userRepository: users,
      photoRepository: photos,
      pickImage: () async => Uint8List.fromList([1, 2, 3, 4]),
    );

    await tester.drag(
      find.byKey(const ValueKey('profile-scroll')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-edit')));
    await tester.pumpAndSettle();

    // The avatar is at the top of the sheet; scroll back up to reach the
    // camera button.
    await tester.drag(
      find.byKey(const ValueKey('profile-scroll')),
      const Offset(0, 400),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('profile-photo-button')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('profile-photo-button')));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);

    await tester.drag(
      find.byKey(const ValueKey('profile-scroll')),
      const Offset(0, -660),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-save')));
    await tester.pumpAndSettle();

    expect(photos.uploadCount, 1);
    expect(photos.uploads.single, [1, 2, 3, 4]);
    expect(
      users.profileFor('customer-uid')!.photoUrl,
      'https://example.com/avatar.jpg',
    );
  });

  testWidgets('customer can remove an existing profile photo', (tester) async {
    final customer = testCustomerUser(
      photoUrl: 'https://example.com/old-avatar.jpg',
    );
    final users = FakeUserRepository(users: [customer]);
    await pumpCustomerShell(
      tester,
      initialIndex: 3,
      userRepository: users,
      user: customer,
    );

    await tester.drag(
      find.byKey(const ValueKey('profile-scroll')),
      const Offset(0, -400),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-edit')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const ValueKey('profile-scroll')),
      const Offset(0, 400),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-photo-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-photo-remove')));
    await tester.pumpAndSettle();

    await tester.drag(
      find.byKey(const ValueKey('profile-scroll')),
      const Offset(0, -660),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-save')));
    await tester.pumpAndSettle();

    expect(users.profileFor('customer-uid')!.photoUrl, isNull);
  });

  testWidgets('customer flow fits a compact phone screen', (tester) async {
    await pumpCustomerShell(
      tester,
      size: const Size(320, 720),
      orders: [
        _order(
          id: 'own-1',
          reference: 'ORD-COMPACT',
          createdBy: 'customer-uid',
        ),
      ],
    );

    expect(tester.takeException(), isNull);
    for (final tab in ['Cart', 'My Orders', 'Profile', 'Home']) {
      await tapTab(tester, tab);
      final exception = tester.takeException();
      expect(
        exception,
        isNull,
        reason: exception?.toStringDeep() ?? '$tab overflowed',
      );
    }
  });
}
