import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/dashboard_screen.dart';
import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/theme/app_theme.dart';
import 'package:castigrain/widgets/app_bottom_nav.dart';

import 'support/fake_customer_order_repository.dart';
import 'support/fake_dashboard_repository.dart';
import 'support/fake_inventory_repository.dart';
import 'support/fake_purchase_repository.dart';
import 'support/fake_sales_repository.dart';
import 'support/fake_supplier_repository.dart';

void main() {
  Future<void> pumpShell(
    WidgetTester tester, {
    Size size = const Size(390, 1000),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final inventory = FakeInventoryRepository.seeded();
    final suppliers = FakeSupplierRepository.seeded();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainShell(
          inventoryRepository: inventory,
          dashboardRepository: FakeDashboardRepository(),
          salesRepository: FakeSalesRepository(),
          customerOrderRepository: FakeCustomerOrderRepository(),
          purchaseRepository: FakePurchaseRepository(
            inventory: inventory,
            suppliers: suppliers,
          ),
          supplierRepository: suppliers,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  int selectedIndex(WidgetTester tester) =>
      tester.widget<AppBottomNav>(find.byType(AppBottomNav)).selectedIndex;

  Future<void> tapTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('switches between all four screens', (tester) async {
    await pumpShell(tester);

    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Good Day, Admin!'), findsOneWidget);
    expect(selectedIndex(tester), 0);

    await tapTab(tester, 'Inventory');

    expect(selectedIndex(tester), 1);
    expect(find.text('Rice Products'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsOneWidget);

    await tapTab(tester, 'Sales');

    expect(find.text('Sales'), findsWidgets);
    expect(find.text('New Customer Orders'), findsOneWidget);
    expect(find.text('New Sale'), findsNothing);
    expect(find.text('Sales History'), findsOneWidget);
    expect(find.byKey(const ValueKey('orders-filter-button')), findsOneWidget);
    expect(selectedIndex(tester), 2);

    await tapTab(tester, 'Purchases');

    expect(find.text('Purchases'), findsWidgets);
    expect(find.text('New Purchase'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('purchases-filter-button')),
      findsOneWidget,
    );
    expect(selectedIndex(tester), 3);

    await tapTab(tester, 'Dashboard');

    expect(find.text('Good Day, Admin!'), findsOneWidget);
    expect(selectedIndex(tester), 0);
  });

  testWidgets('navigation works in both directions', (tester) async {
    await pumpShell(tester);

    await tapTab(tester, 'Purchases');
    expect(find.text('Purchases'), findsWidgets);

    await tapTab(tester, 'Inventory');
    expect(find.text('Rice Products'), findsOneWidget);

    await tapTab(tester, 'Sales');
    expect(find.text('Sales'), findsWidgets);

    await tapTab(tester, 'Dashboard');
    expect(find.text('Good Day, Admin!'), findsOneWidget);

    await tapTab(tester, 'Inventory');
    expect(find.text('Dinorado Rice'), findsOneWidget);
  });

  testWidgets('dashboard stock card opens the inventory tab', (tester) async {
    await pumpShell(tester);

    await tester.tap(find.text('Total Stock'));
    await tester.pumpAndSettle();

    expect(find.text('Rice Products'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(selectedIndex(tester), 1);
  });

  testWidgets('all screens render on a compact phone without overflow', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(320, 568));
    expect(tester.takeException(), isNull);

    for (final tab in ['Inventory', 'Sales', 'Purchases', 'Dashboard']) {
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
