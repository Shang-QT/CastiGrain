import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/customer_order.dart';
import 'package:castigrain/models/product.dart';
import 'package:castigrain/models/sale.dart';
import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/services/sales_repository.dart';
import 'package:castigrain/theme/app_theme.dart';

import 'support/fake_customer_order_repository.dart';
import 'support/fake_dashboard_repository.dart';
import 'support/fake_inventory_repository.dart';
import 'support/fake_sales_repository.dart';

class _FixedSalesRepository implements SalesRepository {
  _FixedSalesRepository(this.sales);

  final List<SaleTransaction> sales;

  @override
  Stream<List<SaleTransaction>> watchSales() => Stream.value(sales);

  @override
  Stream<List<SaleCustomer>> watchCustomers() => Stream.value(const []);

  @override
  Future<String> completeSale({
    required List<SaleCartItem> items,
    required SalePaymentMethod paymentMethod,
    SaleCustomer? customer,
  }) => throw UnimplementedError();

  @override
  Future<void> voidSale({required String saleId, required String reason}) =>
      throw UnimplementedError();
}

SaleTransaction _sale({
  required String id,
  required DateTime date,
  required double total,
}) => SaleTransaction(
  id: id,
  transactionNumber: 'SAL-$id',
  transactionDate: date,
  createdAt: date,
  items: [
    SaleItem(
      productId: 'p1',
      productName: 'Dinorado Rice',
      sackSize: SackSize.kg25,
      quantitySacks: 1,
      pricePerSack: total,
      subtotal: total,
    ),
  ],
  grandTotal: total,
  paymentMethod: SalePaymentMethod.cash,
  paymentStatus: SalePaymentStatus.paid,
  status: SaleStatus.completed,
);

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
    SalesRepository? salesRepository,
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
    // Confirming switched the queue to Confirmed; completed orders then leave
    // the queue and live in Sales History instead.
    expect(find.text('ORD-20261208-ABC1234'), findsNothing);
    expect(
      find.text('No confirmed orders waiting to be completed.'),
      findsOneWidget,
    );
  });

  testWidgets('confirming an order switches the queue to confirmed', (
    tester,
  ) async {
    final repository = await pumpTransactions(tester, orders: [_order()]);

    await tester.tap(find.text('ORD-20261208-ABC1234'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('admin-confirm-order')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Confirm order'));
    await tester.pumpAndSettle();
    expect(repository.orders.single.status, CustomerOrderStatus.confirmed);

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('ORD-20261208-ABC1234'), findsOneWidget);
    expect(find.text('No pending customer orders.'), findsNothing);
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
    expect(find.text('Confirm to deduct stock automatically'), findsNothing);
  });

  testWidgets('sales history filters by range and sorts the results', (
    tester,
  ) async {
    final sales = [
      _sale(id: 'old-mid', date: DateTime(2026, 12, 1), total: 800),
      _sale(id: 'new-small', date: DateTime(2026, 12, 3), total: 500),
      _sale(id: 'mid-big', date: DateTime(2026, 12, 2), total: 1500),
    ];
    await pumpTransactions(
      tester,
      salesRepository: _FixedSalesRepository(sales),
    );

    await tester.tap(find.text('Sales History'));
    await tester.pumpAndSettle();

    double yOf(String id) => tester.getTopLeft(find.text('SAL-$id')).dy;

    expect(yOf('new-small'), lessThan(yOf('mid-big')));
    expect(yOf('mid-big'), lessThan(yOf('old-mid')));

    await tester.tap(find.byKey(const ValueKey('sales-history-date-filter')));
    await tester.pumpAndSettle();
    expect(find.text('Range'), findsOneWidget);
    expect(find.text('Payment'), findsNothing);
    expect(
      find.byKey(const ValueKey('sales-history-date-Range')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('sales-history-range-start')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('sales-history-range-end')),
      findsOneWidget,
    );
    expect(find.text('Sort by'), findsOneWidget);
    expect(find.text('Newest'), findsOneWidget);
    expect(find.text('Oldest'), findsOneWidget);
    expect(find.text('Smallest'), findsOneWidget);
    expect(find.text('Biggest'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('sales-history-sort-Oldest')));
    await tester.pumpAndSettle();
    expect(yOf('old-mid'), lessThan(yOf('mid-big')));
    expect(yOf('mid-big'), lessThan(yOf('new-small')));

    await tester.tap(find.byKey(const ValueKey('sales-history-date-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sales-history-sort-Smallest')));
    await tester.pumpAndSettle();
    expect(yOf('new-small'), lessThan(yOf('old-mid')));
    expect(yOf('old-mid'), lessThan(yOf('mid-big')));

    await tester.tap(find.byKey(const ValueKey('sales-history-date-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sales-history-sort-Biggest')));
    await tester.pumpAndSettle();
    expect(yOf('mid-big'), lessThan(yOf('old-mid')));
    expect(yOf('old-mid'), lessThan(yOf('new-small')));

    await tester.tap(find.byKey(const ValueKey('sales-history-date-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sales-history-range-start')));
    await tester.pumpAndSettle();
    expect(find.text('Range start date'), findsOneWidget);
    expect(find.byType(CalendarDatePicker), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Filter sales'), findsOneWidget);
  });

  testWidgets('sales history picks a range inside the filter sheet', (
    tester,
  ) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day, 12);
    final old = today.subtract(const Duration(days: 10));
    await pumpTransactions(
      tester,
      salesRepository: _FixedSalesRepository([
        _sale(id: 'today', date: today, total: 500),
        _sale(id: 'older', date: old, total: 800),
      ]),
    );

    await tester.tap(find.text('Sales History'));
    await tester.pumpAndSettle();
    expect(find.text('SAL-today'), findsOneWidget);
    expect(find.text('SAL-older'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('sales-history-date-filter')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sales-history-range-start')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('sales-history-range-confirm')));
    await tester.pumpAndSettle();
    expect(find.textContaining('From '), findsOneWidget);
    expect(find.textContaining('To '), findsOneWidget);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('SAL-today'), findsOneWidget);
    expect(find.text('SAL-older'), findsNothing);
  });
}
