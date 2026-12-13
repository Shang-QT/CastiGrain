import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/product.dart';
import 'package:castigrain/models/purchase.dart';
import 'package:castigrain/models/sale.dart';
import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/screens/purchase_details_screen.dart';
import 'package:castigrain/screens/product_details_screen.dart';
import 'package:castigrain/screens/sale_details_screen.dart';
import 'package:castigrain/theme/app_theme.dart';
import 'package:castigrain/widgets/app_bottom_nav.dart';
import 'package:castigrain/widgets/app_list_controls.dart';

import 'support/fake_customer_order_repository.dart';
import 'support/fake_dashboard_repository.dart';
import 'support/fake_inventory_repository.dart';
import 'support/fake_purchase_repository.dart';
import 'support/fake_sales_repository.dart';
import 'support/fake_supplier_repository.dart';

void main() {
  final now = DateTime.now();

  SaleTransaction sale({
    required String id,
    required DateTime date,
    required double total,
    SaleStatus status = SaleStatus.completed,
  }) => SaleTransaction(
    id: id,
    transactionNumber: 'SAL-$id',
    transactionDate: date,
    createdAt: date,
    items: const [],
    grandTotal: total,
    paymentMethod: SalePaymentMethod.cash,
    paymentStatus: SalePaymentStatus.paid,
    status: status,
    receivableAmount: 0,
  );

  PurchaseRecord purchase({
    required String id,
    required DateTime date,
    required double total,
    PurchasePaymentStatus paymentStatus = PurchasePaymentStatus.paid,
    PurchaseReceivingStatus receivingStatus =
        PurchaseReceivingStatus.pendingReceipt,
  }) => PurchaseRecord(
    id: id,
    purchaseNumber: 'PUR-$id',
    purchaseDate: date,
    createdAt: date,
    supplierId: 'supplier-$id',
    supplierName: 'Supplier $id',
    items: const [],
    totalPurchaseCost: total,
    receivingStatus: receivingStatus,
    paymentStatus: paymentStatus,
    inventoryApplied: false,
  );

  Future<void> pumpDashboard(
    WidgetTester tester, {
    Size size = const Size(390, 1040),
    FakeInventoryRepository? inventory,
    List<SaleTransaction>? sales,
    List<PurchaseRecord>? purchases,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final salesRecords =
        sales ??
        [
          sale(id: 'today', date: now, total: 48250),
          sale(
            id: 'voided',
            date: now,
            total: 15000,
            status: SaleStatus.voided,
          ),
          sale(
            id: 'week',
            date: now.subtract(const Duration(days: 2)),
            total: 9000,
          ),
        ];
    final purchaseRecords =
        purchases ??
        [
          purchase(id: 'paid', date: now, total: 6000),
          purchase(
            id: 'unpaid',
            date: now,
            total: 2200,
            paymentStatus: PurchasePaymentStatus.unpaid,
          ),
          purchase(
            id: 'cancelled',
            date: now,
            total: 500,
            paymentStatus: PurchasePaymentStatus.unpaid,
            receivingStatus: PurchaseReceivingStatus.cancelled,
          ),
        ];
    final inventoryRepository = inventory ?? FakeInventoryRepository.seeded();
    final suppliers = FakeSupplierRepository.seeded();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainShell(
          inventoryRepository: inventoryRepository,
          salesRepository: FakeSalesRepository(),
          customerOrderRepository: FakeCustomerOrderRepository(),
          purchaseRepository: FakePurchaseRepository(
            inventory: inventoryRepository,
            suppliers: suppliers,
          ),
          supplierRepository: suppliers,
          dashboardRepository: FakeDashboardRepository(
            sales: salesRecords,
            purchases: purchaseRecords,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows live business summaries and dashboard sections', (
    tester,
  ) async {
    await pumpDashboard(tester);

    expect(find.text('Good Day, Admin!'), findsOneWidget);
    expect(find.text("Today's Sales"), findsOneWidget);
    expect(find.text('₱48,250.00'), findsWidgets);
    expect(find.text('₱57,250.00'), findsOneWidget);
    expect(find.text("Today's Purchases"), findsOneWidget);
    expect(find.text('₱8,200.00'), findsOneWidget);
    expect(find.text('Total Stock'), findsOneWidget);
    expect(find.text('23.8 sacks'), findsOneWidget);
    expect(find.text('Unpaid Purchases'), findsOneWidget);
    expect(find.text('₱2,200.00'), findsWidgets);
    expect(find.text('Sales Performance'), findsOneWidget);
    expect(find.text('Weekly'), findsOneWidget);
    expect(find.text('This week'), findsNothing);
    expect(find.text('Inventory Alerts'), findsOneWidget);
    expect(find.text('10 sacks or fewer'), findsNothing);
    expect(find.text('Recent Transactions'), findsOneWidget);
    expect(find.text('SAL-today'), findsOneWidget);
    expect(find.text('PUR-paid'), findsOneWidget);
    expect(find.text('Sale | Walk-in customer'), findsWidgets);
  });

  testWidgets('switches chart period and shows real empty chart states', (
    tester,
  ) async {
    await pumpDashboard(tester, sales: [], purchases: []);

    await tester.tap(find.text('Monthly'));
    await tester.pumpAndSettle();

    expect(find.text('This month'), findsNothing);
    expect(find.text('No sales recorded in this period.'), findsOneWidget);
    expect(find.text('No sales or purchases recorded yet.'), findsOneWidget);
  });

  testWidgets('weekly performance includes sales from the previous day', (
    tester,
  ) async {
    await pumpDashboard(
      tester,
      sales: [
        sale(
          id: 'yesterday',
          date: now.subtract(const Duration(days: 1)),
          total: 12000,
        ),
      ],
      purchases: [],
    );

    expect(find.text('No sales recorded in this period.'), findsNothing);
    expect(find.text('Sales revenue'), findsOneWidget);
  });

  testWidgets('sales chart uses ten-thousand-peso axis steps', (tester) async {
    await pumpDashboard(
      tester,
      sales: [sale(id: 'axis-step', date: now, total: 69750)],
      purchases: [],
    );

    expect(find.text('₱70,000.00'), findsOneWidget);
    expect(find.text('₱60,000.00'), findsOneWidget);
    expect(find.text('₱50,000.00'), findsOneWidget);
  });

  testWidgets('renders on compact screens without overflow', (tester) async {
    await pumpDashboard(
      tester,
      size: const Size(320, 568),
      sales: [sale(id: 'large-total', date: now, total: 123456789012345)],
    );

    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.byType(SingleChildScrollView).first).bottom,
      lessThanOrEqualTo(tester.getRect(find.byType(AppBottomNav)).top),
    );
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -420),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Inventory Alerts'), findsOneWidget);
  });

  testWidgets('unpaid card opens Purchases with the unpaid filter selected', (
    tester,
  ) async {
    await pumpDashboard(tester);

    await tester.ensureVisible(find.text('Unpaid Purchases'));
    await tester.tap(find.text('Unpaid Purchases'));
    await tester.pumpAndSettle();

    expect(
      tester.widget<AppBottomNav>(find.byType(AppBottomNav)).selectedIndex,
      3,
    );
    expect(
      tester
          .widget<AppFilterButton>(
            find.byKey(const ValueKey('purchases-filter-button')),
          )
          .isActive,
      isTrue,
    );
  });

  testWidgets('summary cards open Sales and Purchases histories', (
    tester,
  ) async {
    await pumpDashboard(tester);

    await tester.tap(find.text("Today's Sales"));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AppBottomNav>(find.byType(AppBottomNav)).selectedIndex,
      2,
    );

    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text('Dashboard'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text("Today's Purchases"));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AppBottomNav>(find.byType(AppBottomNav)).selectedIndex,
      3,
    );
  });

  testWidgets('recent transactions open the corresponding detail screens', (
    tester,
  ) async {
    await pumpDashboard(tester);

    await tester.ensureVisible(find.text('SAL-today'));
    await tester.tap(find.text('SAL-today'));
    await tester.pumpAndSettle();
    expect(find.byType(SaleDetailsScreen), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('PUR-paid'));
    await tester.tap(find.text('PUR-paid'));
    await tester.pumpAndSettle();
    expect(find.byType(PurchaseDetailsScreen), findsOneWidget);
  });

  testWidgets('paginates recent transactions in groups of five', (
    tester,
  ) async {
    final sales = List.generate(
      7,
      (index) => sale(
        id: 'page-$index',
        date: now.subtract(Duration(minutes: index)),
        total: 1000.0 + index,
      ),
    );
    await pumpDashboard(tester, sales: sales, purchases: []);

    expect(find.text('SAL-page-0'), findsOneWidget);
    expect(find.text('SAL-page-4'), findsOneWidget);
    expect(find.text('SAL-page-5'), findsNothing);

    final nextPage = find.byKey(
      const ValueKey('recent-transactions-next-page'),
    );
    await tester.ensureVisible(nextPage);
    await tester.tap(nextPage);
    await tester.pumpAndSettle();

    expect(find.text('SAL-page-5'), findsOneWidget);
    expect(find.text('SAL-page-6'), findsOneWidget);
    expect(find.text('SAL-page-4'), findsNothing);
  });

  testWidgets('paginates inventory alerts in groups of five', (tester) async {
    final products = List.generate(
      7,
      (index) => Product(
        id: 'alert-$index',
        name: 'Alert Rice $index',
        sackSizes: const [SackSize.kg25],
        stockKg: 100,
        stock25KgSacks: 4,
        isArchived: false,
        createdAt: now,
        updatedAt: now,
      ),
    );
    await pumpDashboard(
      tester,
      inventory: FakeInventoryRepository(products: products),
    );

    expect(find.text('Alert Rice 0'), findsOneWidget);
    expect(find.text('Alert Rice 4'), findsOneWidget);
    expect(find.text('Alert Rice 5'), findsNothing);

    final nextPage = find.byKey(const ValueKey('inventory-alerts-next-page'));
    await tester.ensureVisible(nextPage);
    await tester.tap(nextPage);
    await tester.pumpAndSettle();

    expect(find.text('Alert Rice 5'), findsOneWidget);
    expect(find.text('Alert Rice 6'), findsOneWidget);
    expect(find.text('Alert Rice 4'), findsNothing);
  });

  testWidgets('low-stock checks each sack size and opens that product', (
    tester,
  ) async {
    final product = Product(
      id: 'split-stock',
      name: 'Split Stock Rice',
      sackSizes: const [SackSize.kg25, SackSize.kg50],
      stockKg: 775,
      stock25KgSacks: 11,
      stock50KgSacks: 10,
      isArchived: false,
      createdAt: now,
      updatedAt: now,
    );
    await pumpDashboard(
      tester,
      inventory: FakeInventoryRepository(products: [product]),
      sales: [],
      purchases: [],
    );

    expect(find.text('50 kg sacks | 10 sacks remaining'), findsOneWidget);
    expect(find.textContaining('25 kg sacks'), findsNothing);
    await tester.ensureVisible(find.text('Split Stock Rice'));
    await tester.tap(find.text('Split Stock Rice'));
    await tester.pumpAndSettle();

    expect(find.byType(ProductDetailsScreen), findsOneWidget);
  });
}
