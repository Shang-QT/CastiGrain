import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/dashboard_screen.dart';
import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/theme/app_theme.dart';
import 'package:castigrain/widgets/app_bottom_nav.dart';

import 'support/fake_inventory_repository.dart';
import 'support/fake_sales_repository.dart';

void main() {
  Future<void> pumpShell(
    WidgetTester tester, {
    Size size = const Size(390, 1000),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: MainShell(
          inventoryRepository: FakeInventoryRepository.seeded(),
          salesRepository: FakeSalesRepository(),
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
    expect(selectedIndex(tester), 1);

    await tapTab(tester, 'Transactions');

    expect(find.text('TRANSACTIONS'), findsOneWidget);
    expect(find.text('Sales history'), findsOneWidget);
    expect(selectedIndex(tester), 2);

    await tapTab(tester, 'Accounting');

    expect(find.text('FINANCIALS'), findsOneWidget);
    expect(find.text('Receivables'), findsOneWidget);
    expect(selectedIndex(tester), 3);

    await tapTab(tester, 'Dashboard');

    expect(find.text('Good Day, Admin!'), findsOneWidget);
    expect(selectedIndex(tester), 0);
  });

  testWidgets('navigation works in both directions', (tester) async {
    await pumpShell(tester);

    await tapTab(tester, 'Accounting');
    expect(find.text('FINANCIALS'), findsOneWidget);

    await tapTab(tester, 'Inventory');
    expect(find.text('Rice Products'), findsOneWidget);

    await tapTab(tester, 'Transactions');
    expect(find.text('TRANSACTIONS'), findsOneWidget);

    await tapTab(tester, 'Dashboard');
    expect(find.text('Good Day, Admin!'), findsOneWidget);

    await tapTab(tester, 'Inventory');
    expect(find.text('Dinorado Rice'), findsOneWidget);
  });

  testWidgets('dashboard low-stock action opens the inventory tab', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(find.text('View all').last);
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

    for (final tab in [
      'Inventory',
      'Transactions',
      'Accounting',
      'Dashboard',
    ]) {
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
