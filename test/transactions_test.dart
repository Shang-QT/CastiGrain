import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/theme/app_theme.dart';

void main() {
  Future<void> pumpTransactions(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1000) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: const MainShell(initialIndex: 2)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders the sales and purchase screen', (tester) async {
    await pumpTransactions(tester);

    expect(find.text('SALES & PURCHASES'), findsOneWidget);
    expect(find.text('Transactions'), findsNWidgets(2));
    expect(find.text('Sales'), findsOneWidget);
    expect(find.text('Purchases'), findsOneWidget);

    expect(find.text('TOTAL SALES'), findsOneWidget);
    expect(find.text('TOTAL PURCHASES'), findsOneWidget);
    expect(find.text('TRANSACTIONS'), findsOneWidget);
    expect(find.text('₱4,000'), findsOneWidget);
    expect(find.text('₱8,400'), findsOneWidget);

    expect(find.text('Record a Sale'), findsOneWidget);
    expect(find.text('Rice Product'), findsOneWidget);
    expect(find.text('Quantity (kg)'), findsOneWidget);
    expect(find.text('Price / kg'), findsOneWidget);
    expect(find.text('Total Amount'), findsOneWidget);
    expect(find.text('₱0.00'), findsOneWidget);
    expect(find.text('Record Transaction'), findsOneWidget);

    expect(find.text('Recent Transactions'), findsOneWidget);
    expect(find.text('4 records'), findsOneWidget);
    expect(find.text('₱2,500'), findsOneWidget);
    expect(find.text('₱4,800'), findsOneWidget);
    expect(find.text('₱1,500'), findsOneWidget);
    expect(find.text('₱3,600'), findsOneWidget);
    expect(find.text('50 kg · Today, 9:40 AM'), findsOneWidget);
    expect(find.text('100 kg · Today, 8:15 AM'), findsOneWidget);
    expect(find.text('25 kg · Yesterday, 3:20 PM'), findsOneWidget);
    expect(find.text('80 kg · Nov 23, 11:05 AM'), findsOneWidget);
  });

  testWidgets('selector switches the transaction type', (tester) async {
    await pumpTransactions(tester);

    expect(find.text('Record a Sale'), findsOneWidget);

    await tester.tap(find.text('Purchases'));
    await tester.pumpAndSettle();

    expect(find.text('Record a Purchase'), findsOneWidget);
    expect(find.text('Record a Sale'), findsNothing);

    await tester.tap(find.text('Sales'));
    await tester.pumpAndSettle();

    expect(find.text('Record a Sale'), findsOneWidget);
  });

  testWidgets('calculates the total from quantity and price', (tester) async {
    await pumpTransactions(tester);

    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(2));

    await tester.enterText(fields.at(0), '50');
    await tester.enterText(fields.at(1), '50');
    await tester.pump();

    expect(find.text('₱2,500.00'), findsOneWidget);

    await tester.ensureVisible(find.text('Record Transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record Transaction'));
    await tester.pumpAndSettle();

    expect(
      find.text('Recording transactions is not part of this preview.'),
      findsOneWidget,
    );
  });

  testWidgets('asks for quantity and price before recording', (tester) async {
    await pumpTransactions(tester);

    await tester.ensureVisible(find.text('Record Transaction'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record Transaction'));
    await tester.pumpAndSettle();

    expect(
      find.text('Enter a quantity and price to preview a transaction.'),
      findsOneWidget,
    );
  });
}
