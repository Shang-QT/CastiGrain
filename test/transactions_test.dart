import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/customer_order.dart';
import 'package:castigrain/models/product.dart';
import 'package:castigrain/models/sale.dart';
import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/theme/app_theme.dart';

import 'support/fake_customer_order_repository.dart';
import 'support/fake_dashboard_repository.dart';
import 'support/fake_inventory_repository.dart';
import 'support/fake_sales_repository.dart';

CustomerOrder _order({
  String id = 'order-1',
  String reference = 'ORD-20261208-ABC1234',
  CustomerOrderStatus status = CustomerOrderStatus.pending,
  DateTime? createdAt,
}) {
  final created = createdAt ?? DateTime(2026, 12, 8, 10, 15);
  return CustomerOrder(
    id: id,
    reference: reference,
    createdAt: created,
    createdBy: 'customer-uid',
    items: const [
      SaleItem(
        productId: 'p1',
        productName: 'Dinorado Rice',
        sackSize: SackSize.kg25,
        quantitySacks: 2,
        pricePerSack: 800,
        subtotal: 1600,
      ),
    ],
    totalAmount: 1600,
    status: status,
    confirmedAt:
        status == CustomerOrderStatus.confirmed ||
            status == CustomerOrderStatus.completed
        ? created
        : null,
  );
}

void main() {
  Future<FakeCustomerOrderRepository> pumpTransactions(
    WidgetTester tester, {
    List<CustomerOrder>? orders,
    FakeSalesRepository? salesRepository,
    Size size = const Size(390, 1000),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final orderRepository = FakeCustomerOrderRepository(orders: orders);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainShell(
          initialIndex: 2,
          inventoryRepository: FakeInventoryRepository.seeded(),
          dashboardRepository: FakeDashboardRepository(),
          salesRepository: salesRepository ?? FakeSalesRepository(),
          customerOrderRepository: orderRepository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return orderRepository;
  }

  testWidgets('sales page shows customer orders and a sales history action', (
    tester,
  ) async {
    await pumpTransactions(tester, orders: [_order()]);

    expect(find.text('Sales'), findsWidgets);
    expect(find.text('New Sale'), findsNothing);
    expect(find.text('New Customer Orders'), findsOneWidget);
    expect(find.text('Sales History'), findsOneWidget);
    expect(find.text('ORD-20261208-ABC1234'), findsOneWidget);
    expect(find.text('1 pending'), findsOneWidget);
    expect(find.text('Pending'), findsWidgets);
    expect(find.byKey(const ValueKey('orders-filter-button')), findsOneWidget);
  });

  testWidgets('admin confirms then completes an order without editing items', (
    tester,
  ) async {
    final repository = await pumpTransactions(tester, orders: [_order()]);

    await tester.tap(find.text('ORD-20261208-ABC1234'));
    await tester.pumpAndSettle();

    expect(find.text('Customer Order'), findsOneWidget);
    expect(find.text('Ordered products · 2 sacks'), findsOneWidget);
    expect(find.text('Confirm Order'), findsOneWidget);
    expect(find.text('Reject Order'), findsOneWidget);
    // Submitted lines are read-only snapshots.
    expect(find.byType(TextFormField), findsNothing);

    await tester.tap(find.byKey(const ValueKey('admin-confirm-order')));
    await tester.pumpAndSettle();
    expect(find.textContaining('deducted immediately'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm order'));
    await tester.pumpAndSettle();

    expect(repository.orders.single.status, CustomerOrderStatus.confirmed);
    expect(find.text('Complete Sale'), findsOneWidget);
    expect(find.text('Confirm Order'), findsNothing);
    expect(find.text('Mark as Preparing'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('admin-complete-order')));
    await tester.pumpAndSettle();
    expect(find.text('Complete this sale?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Complete sale'));
    await tester.pumpAndSettle();

    final completed = repository.orders.single;
    expect(completed.status, CustomerOrderStatus.completed);
    expect(completed.saleId, isNotNull);
    expect(find.textContaining('Sales History'), findsWidgets);
    expect(find.text('Complete Sale'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    // Completed orders leave the queue and live in Sales History instead.
    expect(find.text('ORD-20261208-ABC1234'), findsNothing);
    expect(find.text('No pending customer orders.'), findsOneWidget);
  });

  testWidgets('customer order filter button switches status groups', (
    tester,
  ) async {
    await pumpTransactions(
      tester,
      orders: [
        _order(),
        _order(
          id: 'order-2',
          reference: 'ORD-CONFIRMED-123',
          status: CustomerOrderStatus.confirmed,
        ),
      ],
    );

    await tester.tap(find.byKey(const ValueKey('orders-filter-button')));
    await tester.pumpAndSettle();
    expect(find.text('All (2)'), findsOneWidget);
    expect(find.text('Pending (1)'), findsOneWidget);
    expect(find.text('Confirmed (1)'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('orders-filter-confirmed')));
    await tester.pumpAndSettle();
    expect(find.text('ORD-CONFIRMED-123'), findsOneWidget);
    expect(find.text('ORD-20261208-ABC1234'), findsNothing);
  });

  testWidgets('rejecting removes the order from pending but keeps a record', (
    tester,
  ) async {
    final repository = await pumpTransactions(tester, orders: [_order()]);

    await tester.tap(find.text('ORD-20261208-ABC1234'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-reject-order')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Out of stock');
    await tester.tap(find.widgetWithText(FilledButton, 'Reject order'));
    await tester.pumpAndSettle();

    expect(repository.orders.single.status, CustomerOrderStatus.rejected);
    expect(repository.orders.single.rejectionReason, 'Out of stock');

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('ORD-20261208-ABC1234'), findsNothing);
    expect(find.text('No pending customer orders.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('orders-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('orders-filter-rejected')));
    await tester.pumpAndSettle();
    expect(find.text('ORD-20261208-ABC1234'), findsOneWidget);
    expect(repository.orders, hasLength(1));
  });

  testWidgets('sales history button opens the recorded sales list', (
    tester,
  ) async {
    final salesRepository = FakeSalesRepository();
    await salesRepository.completeSale(
      items: const [
        SaleCartItem(
          productId: 'p1',
          productName: 'Dinorado Rice',
          sackSize: SackSize.kg25,
          quantitySacks: 1,
          pricePerSack: 800,
        ),
      ],
      paymentMethod: SalePaymentMethod.cash,
    );

    await pumpTransactions(tester, salesRepository: salesRepository);

    await tester.tap(find.text('Sales History'));
    await tester.pumpAndSettle();

    expect(find.text('SAL-sale-1'), findsOneWidget);
    expect(find.text('No sales recorded yet.'), findsNothing);
    expect(
      find.byKey(const ValueKey('sales-history-date-filter')),
      findsOneWidget,
    );
  });

  testWidgets('customer order queue fits a compact screen', (tester) async {
    await pumpTransactions(
      tester,
      orders: [_order()],
      size: const Size(320, 720),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('New Customer Orders'), findsOneWidget);
    expect(find.text('ORD-20261208-ABC1234'), findsOneWidget);
  });
}
