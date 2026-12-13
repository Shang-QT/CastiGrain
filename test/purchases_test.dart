import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/product.dart';
import 'package:castigrain/models/purchase.dart';
import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/services/purchase_repository.dart';
import 'package:castigrain/theme/app_theme.dart';

import 'support/fake_customer_order_repository.dart';
import 'support/fake_dashboard_repository.dart';
import 'support/fake_inventory_repository.dart';
import 'support/fake_purchase_repository.dart';
import 'support/fake_sales_repository.dart';
import 'support/fake_supplier_repository.dart';

void main() {
  Future<
    ({
      FakeInventoryRepository inventory,
      FakePurchaseRepository purchases,
      FakeSupplierRepository suppliers,
    })
  >
  pumpPurchases(
    WidgetTester tester, {
    FakeInventoryRepository? inventory,
    FakeSupplierRepository? suppliers,
    FakePurchaseRepository? purchases,
    Size size = const Size(390, 1000),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final inventoryRepository = inventory ?? FakeInventoryRepository.seeded();
    final supplierRepository = suppliers ?? FakeSupplierRepository.seeded();
    final purchaseRepository =
        purchases ??
        FakePurchaseRepository(
          inventory: inventoryRepository,
          suppliers: supplierRepository,
        );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainShell(
          initialIndex: 3,
          inventoryRepository: inventoryRepository,
          dashboardRepository: FakeDashboardRepository(),
          salesRepository: FakeSalesRepository(),
          customerOrderRepository: FakeCustomerOrderRepository(),
          purchaseRepository: purchaseRepository,
          supplierRepository: supplierRepository,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return (
      inventory: inventoryRepository,
      purchases: purchaseRepository,
      suppliers: supplierRepository,
    );
  }

  PurchaseCartItem cartItem({
    String productId = 'p1',
    String productName = 'Dinorado Rice',
    SackSize sackSize = SackSize.kg25,
    int quantity = 10,
    double cost = 700,
  }) => PurchaseCartItem(
    productId: productId,
    productName: productName,
    sackSize: sackSize,
    quantitySacks: quantity,
    purchaseCostPerSack: cost,
  );

  testWidgets('purchases page shows the list and payment navigation', (
    tester,
  ) async {
    await pumpPurchases(tester);

    expect(find.text('Purchases'), findsWidgets);
    expect(find.text('New Purchase'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('purchases-filter-button')));
    await tester.pumpAndSettle();
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Paid'), findsOneWidget);
    expect(find.text('Unpaid'), findsOneWidget);
    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    expect(find.text('No purchases recorded yet.'), findsOneWidget);
  });

  testWidgets('new purchase saves as pending without increasing stock', (
    tester,
  ) async {
    final fakes = await pumpPurchases(tester);
    final before = fakes.inventory.findProduct('p1')!;

    await tester.tap(find.text('New Purchase'));
    await tester.pumpAndSettle();

    expect(find.text('New Purchase'), findsOneWidget);
    expect(find.text('Supplier'), findsOneWidget);
    final supplierLabel = tester.getRect(find.text('Select supplier'));
    final supplierField = tester.getRect(
      find.byType(DropdownButtonFormField<String>),
    );
    expect(supplierLabel.bottom, lessThan(supplierField.top));

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bulacan Rice Mill').last);
    await tester.pumpAndSettle();
    expect(find.text('Contact: Maria Santos'), findsOneWidget);

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    expect(find.text('Add Product'), findsWidgets);
    expect(
      find.byKey(const ValueKey('purchase-add-product-dialog')),
      findsOneWidget,
    );
    final quantityLabel = tester.getRect(find.text('Number of sacks'));
    final quantityField = tester.getRect(
      find.byKey(const ValueKey('purchase-quantity')),
    );
    expect(quantityLabel.bottom, lessThan(quantityField.top));

    await tester.tap(find.byKey(const ValueKey('purchase-product-dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dinorado Rice').last);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('purchase-sack-size-25')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('purchase-quantity')),
      '10',
    );
    await tester.enterText(
      find.byKey(const ValueKey('purchase-cost-per-sack')),
      '700',
    );
    await tester.pumpAndSettle();
    expect(find.text('₱7,000.00'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Add to Cart'));
    await tester.pumpAndSettle();

    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(find.textContaining('25 kg'), findsWidgets);
    expect(find.textContaining('Save Purchase · ₱7,000.00'), findsOneWidget);
    final sacksLabel = tester.getRect(find.text('Sacks'));
    final sacksField = tester.getRect(
      find.byKey(const ValueKey('purchase-cart-quantity')),
    );
    final costLabel = tester.getRect(find.text('Cost / sack'));
    final costField = tester.getRect(
      find.byKey(const ValueKey('purchase-cart-cost')),
    );
    expect(sacksLabel.bottom, lessThan(sacksField.top));
    expect(costLabel.bottom, lessThan(costField.top));

    await tester.tap(find.textContaining('Save Purchase'));
    await tester.pumpAndSettle();

    final recorded = fakes.purchases.purchases;
    expect(recorded, hasLength(1));
    expect(
      recorded.single.receivingStatus,
      PurchaseReceivingStatus.pendingReceipt,
    );
    expect(recorded.single.paymentStatus, PurchasePaymentStatus.unpaid);
    expect(recorded.single.totalPurchaseCost, 7000);
    expect(recorded.single.inventoryApplied, isFalse);

    final after = fakes.inventory.findProduct('p1')!;
    expect(after.stock25KgSacks, before.stock25KgSacks);
    expect(after.stock50KgSacks, before.stock50KgSacks);
    expect(after.stockKg, before.stockKg);
    expect(after.sellingPrice25Kg, 800);
    expect(after.sellingPrice50Kg, 1500);
  });

  testWidgets('new purchase can create a brand-new product and sack size', (
    tester,
  ) async {
    final fakes = await pumpPurchases(tester);

    await tester.tap(find.text('New Purchase'));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bulacan Rice Mill').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('purchase-product-fields')),
      findsOneWidget,
    );
    expect(find.text('Rice product'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('purchase-product-mode-new')));
    await tester.pumpAndSettle();
    expect(find.text('Rice product'), findsNothing);
    expect(find.text('New rice product name'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('purchase-new-product-name')),
      'Sinandomeng',
    );
    await tester.tap(find.byKey(const ValueKey('purchase-sack-size-50')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('purchase-quantity')),
      '4',
    );
    await tester.enterText(
      find.byKey(const ValueKey('purchase-cost-per-sack')),
      '1200',
    );
    await tester.pumpAndSettle();
    expect(find.text('₱4,800.00'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Add to Cart'));
    await tester.pumpAndSettle();
    expect(find.text('Sinandomeng'), findsOneWidget);

    await tester.tap(find.textContaining('Save Purchase'));
    await tester.pumpAndSettle();

    final recorded = fakes.purchases.purchases.single;
    expect(recorded.items.single.productName, 'Sinandomeng');
    expect(recorded.items.single.sackSize, SackSize.kg50);
    expect(recorded.totalPurchaseCost, 4800);

    final created = fakes.inventory.products
        .where((product) => product.name == 'Sinandomeng')
        .single;
    expect(created.stockKg, 0);
    expect(created.stock50KgSacks, 0);
    expect(created.sackSizes, [SackSize.kg50]);

    await fakes.purchases.receivePurchase(recorded.id);
    final received = fakes.inventory.findProduct(created.id)!;
    expect(received.stock50KgSacks, 4);
    expect(received.stockKg, 200);
    expect(received.sellingPrice50Kg, isNull);
  });

  testWidgets('receiving updates only the matching sack size once', (
    tester,
  ) async {
    final fakes = await pumpPurchases(tester);
    await fakes.purchases.createPurchase(
      supplierId: 'sup1',
      items: [cartItem()],
      paymentStatus: PurchasePaymentStatus.paid,
    );
    await tester.pumpAndSettle();
    final before = fakes.inventory.findProduct('p1')!;

    await tester.tap(find.text('PUR-purchase-1'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as Received'), findsOneWidget);

    await tester.tap(find.text('Mark as Received'));
    await tester.pumpAndSettle();
    expect(find.text('Mark as Received?'), findsOneWidget);
    await tester.tap(find.text('Confirm Received'));
    await tester.pumpAndSettle();

    final after = fakes.inventory.findProduct('p1')!;
    expect(after.stock25KgSacks, before.stock25KgSacks! + 10);
    expect(after.stock50KgSacks, before.stock50KgSacks);
    expect(after.stockKg, before.stockKg + 250);
    expect(after.sellingPrice25Kg, before.sellingPrice25Kg);
    expect(after.sellingPrice50Kg, before.sellingPrice50Kg);

    final received = fakes.purchases.purchases.single;
    expect(received.receivingStatus, PurchaseReceivingStatus.received);
    expect(received.inventoryApplied, isTrue);
    expect(received.paymentStatus, PurchasePaymentStatus.paid);

    await expectLater(
      fakes.purchases.receivePurchase(received.id),
      throwsA(isA<PurchaseException>()),
    );
    final afterRetry = fakes.inventory.findProduct('p1')!;
    expect(afterRetry.stock25KgSacks, after.stock25KgSacks);
  });

  testWidgets('unpaid navigation lists only unpaid purchases', (tester) async {
    final fakes = await pumpPurchases(tester);
    await fakes.purchases.createPurchase(
      supplierId: 'sup1',
      items: [cartItem()],
      paymentStatus: PurchasePaymentStatus.unpaid,
    );
    await fakes.purchases.createPurchase(
      supplierId: 'sup2',
      items: [cartItem(quantity: 2, cost: 800)],
      paymentStatus: PurchasePaymentStatus.paid,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('purchases-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('purchases-payment-Unpaid')));
    await tester.pumpAndSettle();

    expect(find.text('Bulacan Rice Mill'), findsOneWidget);
    expect(find.text('Central Luzon Grains'), findsNothing);
    expect(find.text('₱7,000.00'), findsWidgets);
  });

  test(
    'cancellation never changes stock and receiving remains blocked',
    () async {
      final inventory = FakeInventoryRepository.seeded();
      final suppliers = FakeSupplierRepository.seeded();
      final repository = FakePurchaseRepository(
        inventory: inventory,
        suppliers: suppliers,
      );
      final before = inventory.findProduct('p1')!;
      await repository.createPurchase(
        supplierId: 'sup1',
        items: [cartItem()],
        paymentStatus: PurchasePaymentStatus.unpaid,
      );

      await repository.cancelPurchase(
        purchaseId: 'purchase-1',
        reason: 'Supplier cancelled delivery',
      );
      final cancelled = repository.purchases.single;
      expect(cancelled.receivingStatus, PurchaseReceivingStatus.cancelled);
      expect(cancelled.inventoryApplied, isFalse);
      expect(cancelled.cancellationReason, 'Supplier cancelled delivery');

      final after = inventory.findProduct('p1')!;
      expect(after.stock25KgSacks, before.stock25KgSacks);
      expect(after.stock50KgSacks, before.stock50KgSacks);
      expect(after.stockKg, before.stockKg);
      await expectLater(
        repository.receivePurchase(cancelled.id),
        throwsA(isA<PurchaseException>()),
      );
    },
  );

  test('payment and receiving statuses stay independent', () async {
    final inventory = FakeInventoryRepository.seeded();
    final suppliers = FakeSupplierRepository.seeded();
    final repository = FakePurchaseRepository(
      inventory: inventory,
      suppliers: suppliers,
    );
    await repository.createPurchase(
      supplierId: 'sup1',
      items: [
        cartItem(quantity: 2, cost: 600),
        cartItem(sackSize: SackSize.kg50, quantity: 3, cost: 1300),
      ],
      paymentStatus: PurchasePaymentStatus.unpaid,
    );

    var purchase = repository.purchases.single;
    expect(purchase.items, hasLength(2));
    expect(purchase.paymentStatus, PurchasePaymentStatus.unpaid);
    expect(purchase.receivingStatus, PurchaseReceivingStatus.pendingReceipt);

    await repository.receivePurchase(purchase.id);
    purchase = repository.purchases.single;
    expect(purchase.receivingStatus, PurchaseReceivingStatus.received);
    expect(purchase.paymentStatus, PurchasePaymentStatus.unpaid);

    await repository.updatePaymentStatus(
      purchaseId: purchase.id,
      paymentStatus: PurchasePaymentStatus.paid,
    );
    purchase = repository.purchases.single;
    expect(purchase.receivingStatus, PurchaseReceivingStatus.received);
    expect(purchase.paymentStatus, PurchasePaymentStatus.paid);

    final product = inventory.findProduct('p1')!;
    expect(product.stock25KgSacks, 6);
    expect(product.stock50KgSacks, 7);
    expect(product.stockKg, 500);
    expect(product.sellingPrice25Kg, 800);
    expect(product.sellingPrice50Kg, 1500);
  });

  testWidgets('new purchase fits a compact phone', (tester) async {
    await pumpPurchases(tester, size: const Size(320, 568));
    await tester.tap(find.text('New Purchase'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
