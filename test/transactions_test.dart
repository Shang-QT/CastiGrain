import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/screens/transactions_screen.dart';
import 'package:castigrain/models/sale.dart';
import 'package:castigrain/theme/app_theme.dart';

import 'support/fake_inventory_repository.dart';
import 'support/fake_sales_repository.dart';

void main() {
  Future<FakeSalesRepository> pumpTransactions(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1000) * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final salesRepository = FakeSalesRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: MainShell(
          initialIndex: 2,
          inventoryRepository: FakeInventoryRepository.seeded(),
          salesRepository: salesRepository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return salesRepository;
  }

  testWidgets('shows sales and leaves purchases unavailable', (tester) async {
    await pumpTransactions(tester);

    expect(find.text('Sales'), findsWidgets);
    expect(find.text('Purchases'), findsOneWidget);
    expect(find.text('New Sale'), findsOneWidget);
    expect(find.text('Sales history'), findsOneWidget);
    expect(find.text('No sales recorded yet.'), findsOneWidget);

    await tester.tap(find.text('Purchases'));
    await tester.pumpAndSettle();

    expect(find.text('Purchases are not available yet.'), findsOneWidget);
    expect(find.text('New Sale'), findsNothing);
  });

  testWidgets('new sale uses active inventory and sack quantities', (
    tester,
  ) async {
    await pumpTransactions(tester);
    await tester.tap(find.text('New Sale'));
    await tester.pumpAndSettle();

    expect(find.byType(NewSaleScreen), findsOneWidget);
    expect(find.text('Search products'), findsOneWidget);
    expect(find.text('All sizes'), findsOneWidget);
    expect(find.text('25 kg'), findsWidgets);
    expect(find.text('50 kg'), findsWidgets);
    expect(find.text('Add product'), findsWidgets);
    expect(find.text('Old Crop Rice'), findsNothing);
    expect(find.text('Price / kg'), findsNothing);
    expect(find.text('Quantity (kg)'), findsNothing);
  });

  testWidgets('catalog filters by sack size and cart shows locked prices', (
    tester,
  ) async {
    await pumpTransactions(tester);
    await tester.tap(find.text('New Sale'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Dinorado');
    await tester.pumpAndSettle();
    expect(find.text('Sinandomeng Rice'), findsNothing);
    await tester.tap(find.text('50 kg').first);
    await tester.pumpAndSettle();
    expect(find.text('25 kg'), findsOneWidget);
    expect(find.text('50 kg'), findsWidgets);
    expect(find.text('Search products'), findsOneWidget);

    await tester.tap(find.text('Add product').first);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(
      tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,
      AppColors.surface,
    );
    await tester.enterText(
      find.byKey(const ValueKey('add-to-cart-quantity')),
      '2',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Go to Cart'));
    await tester.pumpAndSettle();

    expect(find.text('Shopping Cart'), findsOneWidget);
    expect(find.textContaining('₱1,500.00 / sack'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.byType(TextFormField), findsOneWidget);
  });

  testWidgets('checkout records a complete credit sale', (tester) async {
    final repository = await pumpTransactions(tester);
    await tester.tap(find.text('New Sale'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add product').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('add-to-cart-quantity')),
      '3',
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Add to cart'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Go to Cart'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, '5');
    await tester.pumpAndSettle();
    expect(find.text('Check stock'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '3');
    await tester.pumpAndSettle();
    expect(find.text('Check stock'), findsNothing);
    expect(find.text('₱2,400.00'), findsWidgets);

    await tester.tap(find.textContaining('Checkout'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -800));
    await tester.pumpAndSettle();

    expect(find.text('Customer (optional)'), findsNothing);
    await tester.tap(find.text('Credit'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Complete Sale'));
    await tester.pumpAndSettle();

    final recordedSales = await repository.watchSales().first;
    expect(recordedSales, hasLength(1));
    expect(recordedSales.single.paymentStatus, SalePaymentStatus.unpaid);
    expect(recordedSales.single.customerName, isNull);
    expect(find.text('SAL-sale-1'), findsOneWidget);
    expect(find.text('Unpaid'), findsOneWidget);
    expect(find.text('₱2,400.00'), findsOneWidget);
    expect(find.text('Walk-in'), findsNothing);

    await tester.tap(find.text('SAL-sale-1'));
    await tester.pumpAndSettle();
    expect(find.text('Customer'), findsNothing);
    expect(find.text('Phone'), findsNothing);
    await tester.tap(find.text('Void sale'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Void sale'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Void this sale?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Customer cancelled');
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Void sale'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Voided'), findsOneWidget);
    final voidedSale = await repository.watchSales().first;
    expect(voidedSale.single.status, SaleStatus.voided);
    expect(voidedSale.single.voidReason, 'Customer cancelled');
  });
}
