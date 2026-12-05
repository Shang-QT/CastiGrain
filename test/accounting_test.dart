import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/theme/app_theme.dart';

import 'support/fake_inventory_repository.dart';

void main() {
  Future<void> pumpAccounting(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1000) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: MainShell(
          initialIndex: 3,
          inventoryRepository: FakeInventoryRepository.seeded(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders the financial summary and ledger', (tester) async {
    await pumpAccounting(tester);

    expect(find.text('FINANCIALS'), findsOneWidget);
    expect(find.text('Accounting'), findsNWidgets(2));
    expect(find.text('₱186,400'), findsOneWidget);
    expect(find.text('₱122,150'), findsOneWidget);
    expect(find.text('₱64,250'), findsOneWidget);

    expect(find.text('Receivables'), findsOneWidget);
    expect(find.text('Payables'), findsOneWidget);
    expect(find.text('Sari-Sari Store · Marilao'), findsOneWidget);
    expect(find.text('Invoice #1042 · Due Nov 26'), findsOneWidget);
    expect(find.text('₱12,500'), findsOneWidget);
    expect(find.text('Rice Mill · Bulacan'), findsOneWidget);
    expect(find.text('PO #221 · Due Nov 28'), findsOneWidget);
    expect(find.text('₱45,000'), findsOneWidget);
    expect(find.text('Record Entry'), findsOneWidget);
  });

  testWidgets('record entry is a visual placeholder', (tester) async {
    await pumpAccounting(tester);

    await tester.ensureVisible(find.text('Record Entry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record Entry'));
    await tester.pumpAndSettle();

    expect(
      find.text('Recording entries is not part of this preview.'),
      findsOneWidget,
    );
  });
}
