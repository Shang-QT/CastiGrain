import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/product.dart';
import 'package:castigrain/models/stock_movement.dart';
import 'package:castigrain/screens/main_shell.dart';
import 'package:castigrain/theme/app_theme.dart';

import 'support/fake_customer_order_repository.dart';
import 'support/fake_dashboard_repository.dart';
import 'support/fake_inventory_repository.dart';
import 'support/fake_purchase_repository.dart';
import 'support/fake_sales_repository.dart';
import 'support/fake_supplier_repository.dart';

void main() {
  Future<FakeInventoryRepository> pumpInventory(
    WidgetTester tester, {
    FakeInventoryRepository? repository,
    Size size = const Size(390, 1100),
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final repo = repository ?? FakeInventoryRepository.seeded();
    final suppliers = FakeSupplierRepository.seeded();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MainShell(
          initialIndex: 1,
          inventoryRepository: repo,
          dashboardRepository: FakeDashboardRepository(),
          customerOrderRepository: FakeCustomerOrderRepository(),
          salesRepository: FakeSalesRepository(),
          purchaseRepository: FakePurchaseRepository(
            inventory: repo,
            suppliers: suppliers,
          ),
          supplierRepository: suppliers,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return repo;
  }

  Future<void> selectInventoryFilter(WidgetTester tester, String label) async {
    await tester.ensureVisible(
      find.byKey(const ValueKey('inventory-filter-button')),
    );
    await tester.tap(find.byKey(const ValueKey('inventory-filter-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('renders inventory summary, fixed threshold, and products', (
    tester,
  ) async {
    await pumpInventory(tester);

    expect(find.text('RICE TRADING'), findsOneWidget);
    expect(find.text('Inventory'), findsNWidgets(2));
    expect(find.text('ACTIVE PRODUCTS'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('TOTAL STOCK'), findsOneWidget);
    expect(find.text('36.6'), findsOneWidget);
    expect(find.text('LOW STOCK'), findsOneWidget);
    expect(find.text('4'), findsWidgets);
    expect(find.text('OUT OF STOCK'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('10 sacks or fewer'), findsNothing);
    expect(find.text('Search rice products...'), findsOneWidget);
    expect(find.text('Rice Products'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('inventory-filter-button')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey('inventory-filter-button')));
    await tester.pumpAndSettle();
    expect(find.text('Active (5)'), findsWidgets);
    expect(find.text('Archived (1)'), findsOneWidget);
    expect(find.text('Low Stock (4)'), findsOneWidget);
    expect(find.text('Out of Stock (1)'), findsOneWidget);
    await tester.tap(find.text('Active (5)').last);
    await tester.pumpAndSettle();

    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(find.text('Premium aromatic'), findsNothing);
    expect(find.text('Sinandomeng Rice'), findsOneWidget);
    expect(find.text('Jasmine Rice'), findsOneWidget);
    expect(find.text('Well-Milled Rice'), findsOneWidget);
    expect(find.text('Premium Rice'), findsOneWidget);
    expect(find.text('Old Crop Rice'), findsNothing);

    expect(find.text('₱800.00 / 1 sack (25 kg)'), findsOneWidget);
    expect(find.text('₱1,800.00 / 1 sack (50 kg)'), findsOneWidget);

    expect(find.text('In Stock'), findsNothing);
    expect(find.text('Low Stock'), findsNWidgets(4));
    expect(find.text('Out of Stock'), findsOneWidget);
    expect(find.text('Add Product'), findsOneWidget);
  });

  testWidgets('places Add Product beside the Inventory heading', (
    tester,
  ) async {
    await pumpInventory(tester);

    final inventoryTitle = tester.getRect(find.text('Inventory').first);
    final addProductButton = tester.getRect(
      find.widgetWithText(FilledButton, 'Add Product'),
    );
    expect(
      (inventoryTitle.center.dy - addProductButton.center.dy).abs(),
      lessThan(18),
    );
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('filters the product list by product name only', (tester) async {
    await pumpInventory(tester);

    await tester.enterText(find.byType(TextField).first, 'jasmine');
    await tester.pump();

    expect(find.text('Jasmine Rice'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsNothing);
    expect(find.text('Premium Rice'), findsNothing);
    expect(find.text('1 item'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, '');
    await tester.pump();

    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(find.text('5 items'), findsOneWidget);
  });

  testWidgets('shows an empty state when nothing matches', (tester) async {
    await pumpInventory(tester);

    await tester.enterText(find.byType(TextField).first, 'sushi rice');
    await tester.pump();

    expect(find.text('No rice products match your search.'), findsOneWidget);
    expect(find.text('Try a different product name.'), findsOneWidget);
    expect(find.text('0 items'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsNothing);
  });

  testWidgets('shows the empty inventory state when there are no products', (
    tester,
  ) async {
    await pumpInventory(tester, repository: FakeInventoryRepository());

    expect(find.text('No active rice products yet.'), findsOneWidget);
    expect(find.text('Add Product'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('inventory-filter-button')));
    await tester.pumpAndSettle();
    expect(find.text('Active (0)'), findsOneWidget);
  });

  testWidgets('switches between active and archived products', (tester) async {
    await pumpInventory(tester);

    await selectInventoryFilter(tester, 'Archived (1)');

    expect(find.text('Archived Products'), findsOneWidget);
    expect(find.text('Old Crop Rice'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsNothing);
    expect(find.text('Archived'), findsOneWidget);

    await selectInventoryFilter(tester, 'Active (5)');

    expect(find.text('Rice Products'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(find.text('Old Crop Rice'), findsNothing);
  });

  testWidgets('search and filter controls share a row', (tester) async {
    await pumpInventory(tester);

    final searchRect = tester.getRect(
      find.byKey(const ValueKey('inventory-search-field')),
    );
    final filterRect = tester.getRect(
      find.byKey(const ValueKey('inventory-filter-button')),
    );

    expect(searchRect.top, filterRect.top);
    expect(searchRect.right, lessThan(filterRect.left));
    expect(find.text('Search rice products...'), findsOneWidget);
  });

  testWidgets('filters low stock and out of stock products', (tester) async {
    await pumpInventory(tester);

    await selectInventoryFilter(tester, 'Low Stock (4)');

    expect(find.text('Low Stock Products'), findsOneWidget);
    expect(find.text('Jasmine Rice'), findsOneWidget);
    expect(find.text('Well-Milled Rice'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(find.text('Sinandomeng Rice'), findsOneWidget);
    expect(find.text('Premium Rice'), findsNothing);

    await selectInventoryFilter(tester, 'Out of Stock (1)');

    expect(find.text('Out of Stock Products'), findsOneWidget);
    expect(find.text('Premium Rice'), findsOneWidget);
    expect(find.text('Jasmine Rice'), findsNothing);
    expect(find.text('Dinorado Rice'), findsNothing);

    await selectInventoryFilter(tester, 'Active (5)');

    expect(find.text('Rice Products'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsOneWidget);
  });

  testWidgets('paginates inventory with no more than ten products per page', (
    tester,
  ) async {
    final now = DateTime(2026, 12, 5);
    final products = List.generate(12, (index) {
      final number = (index + 1).toString().padLeft(2, '0');
      return Product(
        id: 'page-$number',
        name: 'Paged Rice $number',
        sackSizes: const [SackSize.kg25],
        stockKg: 25,
        sellingPrice25Kg: 800,
        isArchived: false,
        createdAt: now,
        updatedAt: now,
      );
    });
    await pumpInventory(
      tester,
      repository: FakeInventoryRepository(products: products),
    );

    expect(find.text('Page 1 of 2'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('inventory-product-page-01')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('inventory-product-page-10')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('inventory-product-page-11')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('inventory-product-page-12')),
      findsNothing,
    );
    expect(
      tester
          .widget<IconButton>(find.byKey(const ValueKey('inventory-next-page')))
          .onPressed,
      isNotNull,
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('inventory-next-page')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('inventory-next-page')));
    await tester.pumpAndSettle();

    expect(find.text('Page 2 of 2'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('inventory-product-page-01')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey('inventory-product-page-11')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('inventory-product-page-12')),
      findsOneWidget,
    );

    await selectInventoryFilter(tester, 'Low Stock (12)');
    expect(find.text('Page 1 of 2'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('inventory-product-page-01')),
      findsOneWidget,
    );
  });

  testWidgets('shows Add Product with consistent card sections', (
    tester,
  ) async {
    await pumpInventory(tester);

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();

    expect(find.text('Add Product'), findsOneWidget);
    expect(find.text('Product information'), findsOneWidget);
    expect(find.text('Rice variety'), findsNothing);
    expect(find.text('Opening average cost per kg'), findsNothing);
    expect(find.text('Reorder level'), findsNothing);
    expect(find.text('Save Product'), findsOneWidget);
  });

  testWidgets('adds a product with the default 25 kg sack size', (
    tester,
  ) async {
    final repository = await pumpInventory(tester);

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    final nameLabel = tester.getRect(find.text('Product name'));
    final nameField = tester.getRect(
      find.byKey(const ValueKey('add-product-name')),
    );
    expect(nameLabel.bottom, lessThan(nameField.top));
    expect(find.byKey(const ValueKey('add-price-25')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-price-50')), findsNothing);
    expect(find.byKey(const ValueKey('add-sacks-25')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-sacks-50')), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('add-product-name')),
      'New Harvest Rice',
    );
    await tester.enterText(find.byKey(const ValueKey('add-price-25')), '800');
    await tester.enterText(find.byKey(const ValueKey('add-sacks-25')), '10');
    await tester.pump();

    expect(find.byKey(const ValueKey('add-price-50')), findsNothing);
    expect(find.byKey(const ValueKey('add-sacks-50')), findsNothing);
    expect(find.text('250 kg'), findsOneWidget);
    expect(find.text('10 × 25 kg'), findsOneWidget);

    await tester.ensureVisible(find.text('Save Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    expect(find.text('New Harvest Rice'), findsOneWidget);
    expect(find.text('Rice Products'), findsOneWidget);
    expect(find.text('₱800.00 / 1 sack (25 kg)'), findsNWidgets(2));

    final product = (await repository.watchProducts().first).singleWhere(
      (product) => product.name == 'New Harvest Rice',
    );
    expect(product.sackSizes, [SackSize.kg25]);
    expect(product.stockKg, 250);
    expect(product.sellingPrice25Kg, 800);
    expect(product.sellingPrice50Kg, isNull);
  });

  testWidgets('switches between sack sizes and requires the selected price', (
    tester,
  ) async {
    await pumpInventory(tester);

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-sack-size-50')));
    await tester.pump();

    expect(find.byKey(const ValueKey('add-price-25')), findsNothing);
    expect(find.byKey(const ValueKey('add-sacks-25')), findsNothing);
    expect(find.byKey(const ValueKey('add-price-50')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-sacks-50')), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('add-product-name')),
      'Single Size Rice',
    );
    await tester.enterText(find.byKey(const ValueKey('add-price-50')), '1400');
    await tester.enterText(find.byKey(const ValueKey('add-sacks-50')), '4');
    await tester.pump();

    expect(find.text('200 kg'), findsOneWidget);

    await tester.ensureVisible(find.text('Save Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    expect(find.text('Single Size Rice'), findsOneWidget);
    expect(find.text('Rice Products'), findsOneWidget);
    await tester.ensureVisible(find.text('Single Size Rice'));
    await tester.tap(find.text('Single Size Rice'));
    await tester.pumpAndSettle();
    expect(find.text('50 kg selling price'), findsOneWidget);
    expect(find.text('₱1,400.00'), findsOneWidget);
    expect(find.text('25 kg selling price'), findsNothing);
  });

  testWidgets('rejects invalid add form values', (tester) async {
    await pumpInventory(tester);

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Save Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    expect(find.text('Enter the product name.'), findsOneWidget);
    expect(find.text('Enter the 25 kg sack selling price.'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('add-sack-size-25')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('add-product-name')),
      'Validation Rice',
    );
    await tester.enterText(find.byKey(const ValueKey('add-price-25')), '800');
    await tester.enterText(find.byKey(const ValueKey('add-sacks-25')), '-5');
    await tester.ensureVisible(find.text('Save Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    expect(find.text('25 kg sacks cannot be negative.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('add-sacks-25')), '1.5');
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    expect(
      find.text('25 kg sacks must be a whole number of sacks.'),
      findsOneWidget,
    );

    await tester.enterText(find.byKey(const ValueKey('add-sacks-25')), '10');
    await tester.enterText(find.byKey(const ValueKey('add-price-25')), '');
    await tester.ensureVisible(find.text('Save Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Product'));
    await tester.pumpAndSettle();

    expect(find.text('Enter the 25 kg sack selling price.'), findsOneWidget);
  });

  testWidgets('defaults to 25 kg and shows only the selected size fields', (
    tester,
  ) async {
    await pumpInventory(tester);

    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('add-sack-size-25')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-price-25')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-sacks-25')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-price-50')), findsNothing);
    expect(find.byKey(const ValueKey('add-sacks-50')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('add-sack-size-50')));
    await tester.pump();

    expect(find.byKey(const ValueKey('add-price-25')), findsNothing);
    expect(find.byKey(const ValueKey('add-sacks-25')), findsNothing);
    expect(find.byKey(const ValueKey('add-price-50')), findsOneWidget);
    expect(find.byKey(const ValueKey('add-sacks-50')), findsOneWidget);
  });

  testWidgets('shows product details and immutable movement history', (
    tester,
  ) async {
    await pumpInventory(tester);

    await tester.tap(find.text('Dinorado Rice'));
    await tester.pumpAndSettle();

    expect(find.text('Product Details'), findsOneWidget);
    expect(find.text('Premium aromatic'), findsNothing);
    expect(find.text('12 sacks'), findsOneWidget);
    expect(find.text('300 kg'), findsNothing);
    expect(find.text('Avg ₱52.00/kg'), findsOneWidget);
    expect(find.text('₱9,600.00'), findsOneWidget);
    expect(find.text('25 kg selling price'), findsOneWidget);
    expect(find.text('₱800.00'), findsOneWidget);
    expect(find.text('50 kg selling price'), findsOneWidget);
    expect(find.text('₱1,500.00'), findsOneWidget);
    expect(find.text('Stock Movement History'), findsOneWidget);
    expect(find.text('Opening Stock'), findsOneWidget);
    expect(find.text('Previous 0 sacks  →  New 12 sacks'), findsOneWidget);
    expect(find.text('Edit details'), findsOneWidget);
    expect(find.text('Adjust stock'), findsOneWidget);
    expect(find.text('Archive Product'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
  });

  testWidgets('edits details and prices without changing stock', (
    tester,
  ) async {
    final repository = await pumpInventory(tester);

    await tester.tap(find.text('Dinorado Rice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit details'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Product'), findsOneWidget);
    final nameLabel = tester.getRect(find.text('Product name'));
    final nameField = tester.getRect(
      find.byKey(const ValueKey('edit-product-name')),
    );
    expect(nameLabel.bottom, lessThan(nameField.top));
    expect(find.text('Rice variety'), findsNothing);
    expect(find.text('Reorder level'), findsNothing);
    expect(find.byKey(const ValueKey('edit-sack-size-25')), findsNothing);
    expect(find.byKey(const ValueKey('edit-sack-size-50')), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('edit-product-name')),
      'Dinorado Premium',
    );
    await tester.enterText(find.byKey(const ValueKey('edit-price-25')), '850');
    await tester.enterText(find.byKey(const ValueKey('edit-price-50')), '1550');
    await tester.ensureVisible(find.text('Save Changes'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Changes'));
    await tester.pumpAndSettle();

    expect(find.text('Product Details'), findsOneWidget);
    expect(find.text('Dinorado Premium'), findsOneWidget);
    expect(find.text('₱850.00'), findsOneWidget);
    expect(find.text('₱1,550.00'), findsOneWidget);

    final product = (await repository.watchProducts().first).singleWhere(
      (product) => product.name == 'Dinorado Premium',
    );
    expect(product.sackSizes, [SackSize.kg25, SackSize.kg50]);
    expect(product.stockKg, 300);
  });

  testWidgets('records stock adjustments using sacks only', (tester) async {
    final repository = await pumpInventory(tester);

    await tester.ensureVisible(find.text('Premium Rice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Premium Rice'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Adjust stock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adjust stock'));
    await tester.pumpAndSettle();

    expect(find.text('Adjust Stock'), findsOneWidget);
    expect(find.text('0 sacks on hand'), findsOneWidget);
    final movementLabel = tester.getRect(find.text('Movement type'));
    final movementField = tester.getRect(
      find.byKey(const ValueKey('movement-type-dropdown')),
    );
    final quantityLabel = tester.getRect(find.textContaining('Quantity ('));
    final quantityField = tester.getRect(
      find.byKey(const ValueKey('adjustment-quantity')),
    );
    final reasonLabel = tester.getRect(find.text('Reason or reference'));
    final reasonField = tester.getRect(
      find.byKey(const ValueKey('adjustment-reason')),
    );
    expect(movementLabel.bottom, lessThan(movementField.top));
    expect(quantityLabel.bottom, lessThan(quantityField.top));
    expect(reasonLabel.bottom, lessThan(reasonField.top));
    expect(find.byKey(const ValueKey('adjustment-sack-size-50')), findsNothing);
    expect(find.byKey(const ValueKey('unit-kilograms')), findsNothing);
    expect(find.text('Kilograms (kg)'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey('adjustment-quantity')),
      '2',
    );
    await tester.enterText(
      find.byKey(const ValueKey('adjustment-reason')),
      'Supplier delivery',
    );
    await tester.pump();

    expect(find.text('2 sacks'), findsOneWidget);
    expect(find.text('0 sacks → 2 sacks'), findsOneWidget);

    await tester.ensureVisible(find.text('Record Movement'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record Movement'));
    await tester.pumpAndSettle();

    expect(find.text('Product Details'), findsOneWidget);

    final product = (await repository.watchProducts().first).singleWhere(
      (product) => product.name == 'Premium Rice',
    );
    expect(product.stockKg, 100);
    final movement = (await repository.watchMovements(product.id).first)
        .singleWhere((movement) => movement.reason == 'Supplier delivery');
    expect(movement.type, StockMovementType.received);
    expect(movement.quantityKg, 100);
    expect(movement.quantitySacks, 2);
    expect(movement.sackSize, SackSize.kg50);
  });

  testWidgets('prevents a deduction that exceeds available stock', (
    tester,
  ) async {
    await pumpInventory(tester);

    await tester.tap(find.text('Dinorado Rice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Adjust stock'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('movement-type-dropdown')));
    await tester.pumpAndSettle();
    expect(find.text('Stock Adjustment'), findsNothing);
    expect(find.text('Damaged / Spoiled'), findsOneWidget);
    await tester.tap(find.text('Stock Deducted'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('adjustment-increase')), findsNothing);
    expect(find.byKey(const ValueKey('adjustment-decrease')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('adjustment-sack-size-50')));
    await tester.pump();
    await tester.enterText(
      find.byKey(const ValueKey('adjustment-quantity')),
      '7',
    );
    await tester.enterText(
      find.byKey(const ValueKey('adjustment-reason')),
      'Stock count correction',
    );
    await tester.pump();

    expect(find.text('This would exceed the available stock.'), findsOneWidget);

    await tester.ensureVisible(find.text('Record Movement'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record Movement'));
    await tester.pumpAndSettle();

    expect(find.text('Quantity exceeds the available stock.'), findsOneWidget);
    expect(find.text('Product Details'), findsNothing);
  });

  testWidgets('archives a product instead of deleting it', (tester) async {
    await pumpInventory(tester);

    await tester.tap(find.text('Dinorado Rice'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Product'), findsNothing);
    await tester.tap(find.text('Archive Product'));
    await tester.pumpAndSettle();

    expect(find.text('Archive product?'), findsOneWidget);
    await tester.tap(find.text('Archive'));
    await tester.pumpAndSettle();

    expect(find.text('Archived'), findsOneWidget);
    expect(find.text('Restore Product'), findsOneWidget);
    expect(find.text('Adjust stock'), findsOneWidget);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    expect(find.text('Rice Products'), findsOneWidget);
    await selectInventoryFilter(tester, 'Archived (2)');
    expect(find.text('Archived Products'), findsOneWidget);
    expect(find.text('Dinorado Rice'), findsOneWidget);
    expect(find.text('Old Crop Rice'), findsOneWidget);
    expect(find.text('Sinandomeng Rice'), findsNothing);
  });

  testWidgets('restores an archived product to active inventory', (
    tester,
  ) async {
    final repository = await pumpInventory(tester);
    await selectInventoryFilter(tester, 'Archived (1)');

    await tester.tap(find.text('Old Crop Rice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restore Product'));
    await tester.pumpAndSettle();

    expect(find.text('Rice Products'), findsOneWidget);
    expect(find.text('Old Crop Rice'), findsOneWidget);
    expect(find.text('Product restored to active inventory.'), findsOneWidget);
    final product =
        (await repository.watchProducts(includeArchived: true).first)
            .singleWhere((product) => product.id == 'p6');
    expect(product.isArchived, isFalse);
  });

  testWidgets('deletes only an archived product after confirmation', (
    tester,
  ) async {
    final repository = await pumpInventory(tester);
    await selectInventoryFilter(tester, 'Archived (1)');

    await tester.tap(find.text('Old Crop Rice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete Product'));
    await tester.pumpAndSettle();

    expect(find.text('Delete archived product?'), findsOneWidget);
    await tester.tap(find.text('Delete permanently'));
    await tester.pumpAndSettle();

    expect(find.text('Archived Products'), findsOneWidget);
    expect(find.text('No archived products.'), findsOneWidget);
    final products = await repository
        .watchProducts(includeArchived: true)
        .first;
    expect(products.any((product) => product.id == 'p6'), isFalse);
  });

  testWidgets('renders the Add Product form on a narrow screen', (
    tester,
  ) async {
    await pumpInventory(tester, size: const Size(320, 568));

    await tester.ensureVisible(find.text('Add Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Product'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('add-sack-size-25')));
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.enterText(
      find.byKey(const ValueKey('add-product-name')),
      'Narrow Rice',
    );
    await tester.enterText(find.byKey(const ValueKey('add-price-25')), '800');
    await tester.enterText(find.byKey(const ValueKey('add-sacks-25')), '10');
    await tester.pump();

    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -420),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Save Product'), findsOneWidget);
  });

  testWidgets('renders inventory on a compact screen without overflow', (
    tester,
  ) async {
    await pumpInventory(tester, size: const Size(320, 568));

    expect(tester.takeException(), isNull);

    await tester.drag(
      find.byType(SingleChildScrollView).first,
      const Offset(0, -520),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Premium Rice'), findsOneWidget);
  });
}
