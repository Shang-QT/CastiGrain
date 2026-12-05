import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/theme/app_theme.dart';

import 'support/fake_inventory_repository.dart';

void main() {
  Future<void> pumpDashboard(
    WidgetTester tester, {
    Size size = const Size(390, 1040),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: MainShell(inventoryRepository: FakeInventoryRepository.seeded()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders the dashboard summary and sections', (tester) async {
    await pumpDashboard(tester);

    expect(find.text('Good Day, Admin!'), findsOneWidget);
    expect(find.text('Total products'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    expect(find.text('Total stock'), findsOneWidget);
    expect(find.text('1,284'), findsOneWidget);
    expect(find.text("Today's sales"), findsOneWidget);
    expect(find.text('₱48,250'), findsOneWidget);
    expect(find.text('Low stock items'), findsOneWidget);
    expect(find.text('Recent Transactions'), findsOneWidget);
    expect(find.text('Jasmine Rice · 25 kg'), findsNWidgets(2));
    expect(find.text('Low Stock Alert'), findsOneWidget);
    expect(find.text('Dashboard'), findsOneWidget);
    expect(find.text('Inventory'), findsOneWidget);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Accounting'), findsOneWidget);
  });

  testWidgets('renders on a compact screen without overflow', (tester) async {
    await pumpDashboard(tester, size: const Size(320, 568));

    expect(tester.takeException(), isNull);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -420),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Low Stock Alert'), findsOneWidget);
  });
}
