import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/product.dart';
import 'package:castigrain/models/sale.dart';

void main() {
  final now = DateTime(2026, 12, 5);
  final product = Product(
    id: 'rice-1',
    name: 'Dinorado Rice',
    sackSizes: const [SackSize.kg25, SackSize.kg50],
    stockKg: 950,
    stock25KgSacks: 8,
    stock50KgSacks: 15,
    sellingPrice25Kg: 1300,
    sellingPrice50Kg: 2500,
    isArchived: false,
    createdAt: now,
    updatedAt: now,
  );

  test('cart keeps sack sizes separate and uses their fixed prices', () {
    var cart = SalesCalculator.addItem(
      cart: const [],
      product: product,
      sackSize: SackSize.kg25,
      quantitySacks: 3,
    );
    cart = SalesCalculator.addItem(
      cart: cart,
      product: product,
      sackSize: SackSize.kg50,
      quantitySacks: 2,
    );

    expect(cart, hasLength(2));
    expect(cart[0].pricePerSack, 1300);
    expect(cart[0].subtotal, 3900);
    expect(cart[1].pricePerSack, 2500);
    expect(cart[1].subtotal, 5000);
    expect(SalesCalculator.grandTotal(cart), 8900);
    expect(SalesCalculator.totalSacks(cart), 5);
  });

  test('same product and sack size merge without mixing size stock', () {
    final cart = SalesCalculator.addItem(
      cart: const [],
      product: product,
      sackSize: SackSize.kg25,
      quantitySacks: 3,
    );
    final updated = SalesCalculator.addItem(
      cart: cart,
      product: product,
      sackSize: SackSize.kg25,
      quantitySacks: 2,
    );

    expect(updated, hasLength(1));
    expect(updated.single.quantitySacks, 5);
    expect(
      () => SalesCalculator.addItem(
        cart: const [],
        product: product,
        sackSize: SackSize.kg25,
        quantitySacks: 9,
      ),
      throwsArgumentError,
    );
    expect(
      SalesCalculator.addItem(
        cart: const [],
        product: product,
        sackSize: SackSize.kg50,
        quantitySacks: 9,
      ).single.quantitySacks,
      9,
    );
  });

  test(
    'editing cart quantity recalculates subtotal and enforces that size',
    () {
      final cart = SalesCalculator.addItem(
        cart: const [],
        product: product,
        sackSize: SackSize.kg25,
        quantitySacks: 3,
      );

      final updated = SalesCalculator.updateQuantity(
        cart: cart,
        index: 0,
        quantitySacks: 5,
        product: product,
      );
      expect(updated.single.subtotal, 6500);
      expect(
        () => SalesCalculator.updateQuantity(
          cart: cart,
          index: 0,
          quantitySacks: 9,
          product: product,
        ),
        throwsArgumentError,
      );
    },
  );

  test(
    'unsupported sizes, missing prices, and non-positive quantities fail',
    () {
      final fiftyOnly = product.copyWith(sackSizes: const [SackSize.kg50]);
      final legacyStock = Product(
        id: 'legacy',
        name: 'Legacy Rice',
        sackSizes: const [SackSize.kg25, SackSize.kg50],
        stockKg: 500,
        sellingPrice25Kg: 1000,
        sellingPrice50Kg: 1800,
        isArchived: false,
        createdAt: now,
        updatedAt: now,
      );

      expect(
        () => SalesCalculator.addItem(
          cart: const [],
          product: fiftyOnly,
          sackSize: SackSize.kg25,
          quantitySacks: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => SalesCalculator.addItem(
          cart: const [],
          product: legacyStock,
          sackSize: SackSize.kg25,
          quantitySacks: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => SalesCalculator.addItem(
          cart: const [],
          product: product.copyWith(clearSellingPrice25Kg: true),
          sackSize: SackSize.kg25,
          quantitySacks: 1,
        ),
        throwsArgumentError,
      );
      expect(
        () => SalesCalculator.addItem(
          cart: const [],
          product: product,
          sackSize: SackSize.kg25,
          quantitySacks: 0,
        ),
        throwsArgumentError,
      );
    },
  );

  test('legacy single-size stock remains usable without an explicit split', () {
    final legacySingleSize = Product(
      id: 'legacy-single',
      name: 'Legacy Single-Size Rice',
      sackSizes: const [SackSize.kg25],
      stockKg: 125,
      sellingPrice25Kg: 1000,
      isArchived: false,
      createdAt: now,
      updatedAt: now,
    );

    expect(SalesCalculator.hasUsableSackStock(legacySingleSize), isTrue);
    final cart = SalesCalculator.addItem(
      cart: const [],
      product: legacySingleSize,
      sackSize: SackSize.kg25,
      quantitySacks: 5,
    );
    expect(cart.single.quantitySacks, 5);
  });

  test('cash is paid while credit creates the full receivable', () {
    expect(
      SalesCalculator.statusFor(SalePaymentMethod.cash),
      SalePaymentStatus.paid,
    );
    expect(
      SalesCalculator.statusFor(SalePaymentMethod.credit),
      SalePaymentStatus.unpaid,
    );
  });

  test('sale history parses immutable item and customer snapshots', () {
    final sale = SaleTransaction.fromMap('sale-1', {
      'transactionNumber': 'SAL-20261205-ABC123',
      'transactionDate': now,
      'createdAt': now,
      'customerId': 'customer-1',
      'customerName': 'Customer Snapshot',
      'items': [
        {
          'productId': 'rice-1',
          'productName': 'Dinorado Rice',
          'sackSizeKg': 25,
          'quantitySacks': 3,
          'pricePerSack': 1300,
          'subtotal': 3900,
        },
      ],
      'grandTotal': 3900,
      'paymentMethod': 'Credit',
      'paymentStatus': 'Unpaid',
      'status': 'Completed',
      'receivableAmount': 3900,
    });

    expect(sale.customerName, 'Customer Snapshot');
    expect(sale.items.single.productName, 'Dinorado Rice');
    expect(sale.items.single.pricePerSack, 1300);
    expect(sale.items.single.sackSize, SackSize.kg25);
    expect(sale.paymentStatus, SalePaymentStatus.unpaid);
    expect(sale.receivableAmount, 3900);
  });
}
