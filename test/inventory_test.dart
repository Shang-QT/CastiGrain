import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/theme/app_theme.dart';

void main() {
  Future<void> pumpInventory(
    WidgetTester tester, {
    Size size = const Size(390, 1000),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.dark, home: const MainShell(initialIndex: 1)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders the inventory summary and products', (tester) async {
    await pumpInventory(tester);

    expect(find.text('STOCK MANAGEMENT'), findsOneWidget);
    expect(find.text('Inventory'), findsNWidgets(2));
    expect(find.text('5'), findsOneWidget);
    expect(find.text('825'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('5 items'), findsOneWidget);
    expect(find.text('Search rice products...'), findsOneWidget);
    expect(find.text('Rice Products'), findsOneWidget);

    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(find.text('Premium aromatic'), findsOneWidget);
    expect(find.text('250'), findsOneWidget);
    expect(find.text('Sinandomeng Rice'), findsOneWidget);
    expect(find.text('180'), findsOneWidget);
    expect(find.text('Jasmine Rice'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
    expect(find.text('Well-Milled Rice'), findsOneWidget);
    expect(find.text('320'), findsOneWidget);
    expect(find.text('Premium Rice'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);

    expect(find.text('In Stock'), findsNWidgets(3));
    expect(find.text('Low Stock'), findsNWidgets(2));
    expect(find.text('Add Product'), findsOneWidget);
  });

  testWidgets('filters the product list from the search field', (tester) async {
    await pumpInventory(tester);

    await tester.enterText(find.byType(TextField), 'jasmine');
    await tester.pump();

    expect(find.text('Jasmine Rice'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsNothing);
    expect(find.text('Premium Rice'), findsNothing);
    expect(find.text('1 item'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '');
    await tester.pump();

    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(find.text('5 items'), findsOneWidget);
  });

  testWidgets('shows an empty state when nothing matches', (tester) async {
    await pumpInventory(tester);

    await tester.enterText(find.byType(TextField), 'sushi rice');
    await tester.pump();

    expect(find.text('No rice products match your search.'), findsOneWidget);
    expect(find.text('0 items'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsNothing);
  });

  testWidgets('add product and product cards are visual placeholders', (
    tester,
  ) async {
    await pumpInventory(tester);

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    expect(
      find.text('Adding products is not part of this preview.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Dinorado Rice'));
    await tester.pumpAndSettle();
    expect(
      find.text('Dinorado Rice details are not part of this preview.'),
      findsOneWidget,
    );
  });

  testWidgets('renders on a compact screen without overflow', (tester) async {
    await pumpInventory(tester, size: const Size(320, 568));

    expect(tester.takeException(), isNull);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -420),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Premium Rice'), findsOneWidget);
  });
}
