import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/dashboard_screen.dart';
import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/theme/app_theme.dart';
import 'package:castigrain/widgets/app_bottom_nav.dart';

void main() {
  Future<void> pumpShell(
    WidgetTester tester, {
    Size size = const Size(390, 1000),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: const MainShell()),
    );
    await tester.pumpAndSettle();
  }

  int selectedIndex(WidgetTester tester) =>
      tester.widget<AppBottomNav>(find.byType(AppBottomNav)).selectedIndex;

  testWidgets('switches between all four screens', (tester) async {
    await pumpShell(tester);

    expect(find.byType(DashboardScreen), findsOneWidget);
    expect(find.text('Good Day, Admin!'), findsOneWidget);
    expect(selectedIndex(tester), 0);

    await tester.tap(find.text('Inventory'));
    await tester.pumpAndSettle();

    expect(find.text('STOCK MANAGEMENT'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(selectedIndex(tester), 1);

    await tester.tap(find.text('Transactions'));
    await tester.pumpAndSettle();

    expect(find.text('SALES & PURCHASES'), findsOneWidget);
    expect(find.text('Recent Transactions'), findsOneWidget);
    expect(selectedIndex(tester), 2);

    await tester.tap(find.text('Accounting'));
    await tester.pumpAndSettle();

    expect(find.text('FINANCIALS'), findsOneWidget);
    expect(find.text('Receivables'), findsOneWidget);
    expect(selectedIndex(tester), 3);

    await tester.tap(find.text('Dashboard'));
    await tester.pumpAndSettle();

    expect(find.text('Good Day, Admin!'), findsOneWidget);
    expect(selectedIndex(tester), 0);
  });

  testWidgets('navigation works in both directions', (tester) async {
    await pumpShell(tester);

    await tester.tap(find.text('Accounting'));
    await tester.pumpAndSettle();
    expect(find.text('FINANCIALS'), findsOneWidget);

    await tester.tap(find.text('Inventory'));
    await tester.pumpAndSettle();
    expect(find.text('STOCK MANAGEMENT'), findsOneWidget);

    await tester.tap(find.text('Transactions'));
    await tester.pumpAndSettle();
    expect(find.text('SALES & PURCHASES'), findsOneWidget);

    await tester.tap(find.text('Dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Good Day, Admin!'), findsOneWidget);

    await tester.tap(find.text('Inventory'));
    await tester.pumpAndSettle();
    expect(find.text('Dinorado Rice'), findsOneWidget);
  });

  testWidgets('dashboard low-stock action opens the inventory tab', (
    tester,
  ) async {
    await pumpShell(tester);

    await tester.tap(find.text('View all').last);
    await tester.pumpAndSettle();

    expect(find.text('STOCK MANAGEMENT'), findsOneWidget);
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
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: '$tab overflowed');
    }
  });
}
