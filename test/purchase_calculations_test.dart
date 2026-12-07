import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/product.dart';
import 'package:castigrain/models/purchase.dart';

void main() {
  final product = Product(
    id: 'p1',
    name: 'Dinorado Rice',
    sackSizes: const [SackSize.kg25, SackSize.kg50],
    stockKg: 300,
    sellingPrice25Kg: 800,
    sellingPrice50Kg: 1500,
    stock25KgSacks: 4,
    stock50KgSacks: 4,
    isArchived: false,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  test('keeps different sack sizes as separate cart lines', () {
    var cart = PurchaseCalculator.addItem(
      cart: const [],
      product: product,
      sackSize: SackSize.kg25,
      quantitySacks: 10,
      purchaseCostPerSack: 700,
    );
    cart = PurchaseCalculator.addItem(
      cart: cart,
      product: product,
      sackSize: SackSize.kg50,
      quantitySacks: 5,
      purchaseCostPerSack: 1300,
    );

    expect(cart, hasLength(2));
    expect(cart[0].sackSize, SackSize.kg25);
    expect(cart[1].sackSize, SackSize.kg50);
    expect(PurchaseCalculator.total(cart), 13500);
    expect(PurchaseCalculator.totalSacks(cart), 15);
  });

  test('merges the same product and size while keeping the latest cost', () {
    var cart = PurchaseCalculator.addItem(
      cart: const [],
      product: product,
      sackSize: SackSize.kg25,
      quantitySacks: 10,
      purchaseCostPerSack: 700,
    );
    cart = PurchaseCalculator.addItem(
      cart: cart,
      product: product,
      sackSize: SackSize.kg25,
      quantitySacks: 5,
      purchaseCostPerSack: 705,
    );

    expect(cart, hasLength(1));
    expect(cart.single.quantitySacks, 15);
    expect(cart.single.purchaseCostPerSack, 705);
    expect(cart.single.subtotal, 10575);
  });

  test('quantity and cost can be edited before saving', () {
    var cart = PurchaseCalculator.addItem(
      cart: const [],
      product: product,
      sackSize: SackSize.kg25,
      quantitySacks: 10,
      purchaseCostPerSack: 700,
    );
    cart = PurchaseCalculator.updateQuantity(
      cart: cart,
      index: 0,
      quantitySacks: 12,
    );
    cart = PurchaseCalculator.updateCost(
      cart: cart,
      index: 0,
      purchaseCostPerSack: 710.50,
    );

    expect(cart.single.quantitySacks, 12);
    expect(cart.single.purchaseCostPerSack, 710.50);
    expect(cart.single.subtotal, 8526);
    expect(PurchaseCalculator.total(cart), 8526);
  });

  test('new products merge by name and size and track a new flag', () {
    var cart = PurchaseCalculator.addNewItem(
      cart: const [],
      productName: 'Sinandomeng',
      sackSize: SackSize.kg50,
      quantitySacks: 4,
      purchaseCostPerSack: 1200,
    );
    cart = PurchaseCalculator.addNewItem(
      cart: cart,
      productName: '  sinandomeng ',
      sackSize: SackSize.kg50,
      quantitySacks: 2,
      purchaseCostPerSack: 1250,
    );
    cart = PurchaseCalculator.addNewItem(
      cart: cart,
      productName: 'Sinandomeng',
      sackSize: SackSize.kg25,
      quantitySacks: 3,
      purchaseCostPerSack: 650,
    );

    expect(cart, hasLength(2));
    expect(cart[0].isNewProduct, isTrue);
    expect(cart[0].quantitySacks, 6);
    expect(cart[0].purchaseCostPerSack, 1250);
    expect(cart[0].sackSize, SackSize.kg50);
    expect(cart[1].sackSize, SackSize.kg25);
    expect(
      PurchaseCalculator.itemKey(cart[0]),
      isNot(PurchaseCalculator.itemKey(cart[1])),
    );
    expect(
      () => PurchaseCalculator.addNewItem(
        cart: cart,
        productName: '   ',
        sackSize: SackSize.kg25,
        quantitySacks: 1,
        purchaseCostPerSack: 500,
      ),
      throwsArgumentError,
    );
  });

  test('existing products can be bought in a size they do not stock yet', () {
    final singleSize = product.copyWith(
      sackSizes: const [SackSize.kg25],
      clearStock50KgSacks: true,
    );
    final cart = PurchaseCalculator.addItem(
      cart: const [],
      product: singleSize,
      sackSize: SackSize.kg50,
      quantitySacks: 2,
      purchaseCostPerSack: 1300,
    );

    expect(cart.single.sackSize, SackSize.kg50);
  });

  test('rejects archived products and invalid costs', () {
    expect(
      () => PurchaseCalculator.addItem(
        cart: const [],
        product: product.copyWith(isArchived: true),
        sackSize: SackSize.kg25,
        quantitySacks: 1,
        purchaseCostPerSack: 700,
      ),
      throwsArgumentError,
    );
    expect(
      () => PurchaseCalculator.addItem(
        cart: const [],
        product: product,
        sackSize: SackSize.kg25,
        quantitySacks: 1,
        purchaseCostPerSack: 0,
      ),
      throwsArgumentError,
    );
  });
}
