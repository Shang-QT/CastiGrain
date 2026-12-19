import 'package:flutter_test/flutter_test.dart';

import 'package:castigrain/models/product.dart';
import 'package:castigrain/services/inventory_calculations.dart';

void main() {
  group('sack conversions', () {
    test('converts 25 kg sacks to kilograms', () {
      expect(InventoryCalculator.sacksToKilograms(10, SackSize.kg25), 250);
    });

    test('converts 50 kg sacks to kilograms', () {
      expect(InventoryCalculator.sacksToKilograms(10, SackSize.kg50), 500);
    });

    test('combines both sack sizes', () {
      expect(
        InventoryCalculator.openingStockKilograms(sacks25Kg: 5, sacks50Kg: 5),
        375,
      );
    });

    test('calculates the documented opening stock example', () {
      expect(
        InventoryCalculator.openingStockKilograms(sacks25Kg: 10, sacks50Kg: 5),
        500,
      );
    });

    test('calculates equivalent sacks from kilograms', () {
      expect(InventoryCalculator.equivalentSacks(500, SackSize.kg25), 20);
      expect(InventoryCalculator.equivalentSacks(500, SackSize.kg50), 10);
      expect(InventoryCalculator.equivalentSacks(375, SackSize.kg25), 15);
      expect(InventoryCalculator.equivalentSacks(375, SackSize.kg50), 7.5);
    });

    test('rejects negative sack quantities', () {
      expect(
        () => InventoryCalculator.sacksToKilograms(-1, SackSize.kg25),
        throwsArgumentError,
      );
      expect(
        () => InventoryCalculator.openingStockKilograms(sacks25Kg: -1),
        throwsArgumentError,
      );
      expect(
        () => InventoryCalculator.equivalentSacks(-1, SackSize.kg25),
        throwsArgumentError,
      );
    });
  });

  group('inventory value and weighted average cost', () {
    test('calculates total inventory value', () {
      expect(InventoryCalculator.inventoryValue(375, 52), 19500);
    });

    test('recalculates weighted average cost for incoming stock', () {
      expect(
        InventoryCalculator.weightedAverageCost(
          currentStockKg: 100,
          currentAverageCostPerKg: 40,
          incomingStockKg: 100,
          incomingCostPerKg: 60,
        ),
        50,
      );
    });

    test('uses incoming cost when there is no current stock', () {
      expect(
        InventoryCalculator.weightedAverageCost(
          currentStockKg: 0,
          currentAverageCostPerKg: 0,
          incomingStockKg: 250,
          incomingCostPerKg: 52,
        ),
        52,
      );
    });

    test('rejects negative costing inputs', () {
      expect(
        () => InventoryCalculator.inventoryValue(-1, 10),
        throwsArgumentError,
      );
      expect(
        () => InventoryCalculator.weightedAverageCost(
          currentStockKg: 0,
          currentAverageCostPerKg: -1,
          incomingStockKg: 10,
          incomingCostPerKg: 10,
        ),
        throwsArgumentError,
      );
    });
  });

  group('stock status', () {
    test('marks zero stock as out of stock', () {
      expect(
        InventoryCalculator.stockStatus(stockKg: 0),
        ProductStockStatus.outOfStock,
      );
    });

    test('marks stock at or below the fixed 250 kg threshold as low', () {
      expect(
        InventoryCalculator.stockStatus(stockKg: 250),
        ProductStockStatus.lowStock,
      );
      expect(
        InventoryCalculator.stockStatus(stockKg: 40),
        ProductStockStatus.lowStock,
      );
      expect(
        InventoryCalculator.stockStatus(stockKg: 0.01),
        ProductStockStatus.lowStock,
      );
    });

    test('marks stock above the fixed threshold as in stock', () {
      expect(
        InventoryCalculator.stockStatus(stockKg: 250.01),
        ProductStockStatus.inStock,
      );
      expect(
        InventoryCalculator.stockStatus(stockKg: 500),
        ProductStockStatus.inStock,
      );
    });
  });

  group('stock decrease validation', () {
    test('rejects quantities above available stock', () {
      expect(
        InventoryCalculator.validateDecrease(
          currentStockKg: 100,
          decreaseKg: 101,
        ),
        'Quantity exceeds the available stock.',
      );
    });

    test('accepts quantities equal to available stock', () {
      expect(
        InventoryCalculator.validateDecrease(
          currentStockKg: 100,
          decreaseKg: 100,
        ),
        isNull,
      );
    });

    test('rejects zero or negative decreases', () {
      expect(
        InventoryCalculator.validateDecrease(
          currentStockKg: 100,
          decreaseKg: 0,
        ),
        isNotNull,
      );
      expect(
        InventoryCalculator.validateDecrease(
          currentStockKg: 100,
          decreaseKg: -1,
        ),
        isNotNull,
      );
    });
  });

  group('sack size validation', () {
    test('rejects unsupported sack sizes', () {
      expect(
        InventoryCalculator.validateSupportedSackSize(
          sackSize: SackSize.kg25,
          supported: const [SackSize.kg50],
        ),
        '25 kg sacks are not supported for this product.',
      );
    });

    test('requires a sack size for sack entries', () {
      expect(
        InventoryCalculator.validateSupportedSackSize(
          sackSize: null,
          supported: const [SackSize.kg25, SackSize.kg50],
        ),
        'Select a sack size.',
      );
    });

    test('accepts a supported sack size', () {
      expect(
        InventoryCalculator.validateSupportedSackSize(
          sackSize: SackSize.kg50,
          supported: const [SackSize.kg25, SackSize.kg50],
        ),
        isNull,
      );
    });
  });

  group('form validation', () {
    test('rejects negative quantities and costs', () {
      expect(
        InventoryValidation.nonNegativeWholeNumber('-5', label: 'Sacks'),
        'Sacks cannot be negative.',
      );
      expect(
        InventoryValidation.nonNegativeNumber('-0.01', label: 'Cost'),
        'Cost cannot be negative.',
      );
    });

    test('rejects fractional sacks', () {
      expect(
        InventoryValidation.nonNegativeWholeNumber('1.5', label: 'Sacks'),
        'Sacks must be a whole number of sacks.',
      );
    });

    test('requires a selling price for each supported sack size', () {
      expect(
        InventoryValidation.nonNegativeNumber(
          '',
          label: 'the 25 kg sack selling price',
        ),
        'Enter the 25 kg sack selling price.',
      );
      expect(
        InventoryValidation.nonNegativeNumber(
          '-1',
          label: 'the 25 kg sack selling price',
        ),
        'the 25 kg sack selling price cannot be negative.',
      );
      expect(
        InventoryValidation.nonNegativeNumber(
          '0',
          label: 'the 25 kg sack selling price',
        ),
        isNull,
      );
    });
  });

  group('product draft', () {
    test('derives opening kilograms from supported sack sizes', () {
      const both = ProductDraft(
        name: 'Rice',
        sackSizes: [SackSize.kg25, SackSize.kg50],
        opening25KgSacks: 10,
        opening50KgSacks: 5,
        sellingPrice25Kg: 800,
        sellingPrice50Kg: 1500,
      );
      expect(both.openingStockKg, 500);

      const onlyFifty = ProductDraft(
        name: 'Rice',
        sackSizes: [SackSize.kg50],
        opening25KgSacks: 10,
        opening50KgSacks: 5,
        sellingPrice50Kg: 1500,
      );
      expect(onlyFifty.openingStockKg, 250);
    });
  });

  group('selling inventory value', () {
    test('multiplies the primary sack price by the sack count', () {
      final product = Product(
        id: 'p',
        name: 'Rice',
        sackSizes: const [SackSize.kg25, SackSize.kg50],
        stockKg: 300,
        sellingPrice25Kg: 800,
        sellingPrice50Kg: 1500,
        isArchived: false,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

      expect(product.stockSacks, 12);
      expect(product.sellingInventoryValue, 9600);
    });

    test('returns no value when the primary sack has no selling price', () {
      final product = Product(
        id: 'p',
        name: 'Rice',
        sackSizes: const [SackSize.kg50],
        stockKg: 100,
        weightedAverageCostPerKg: 52,
        isArchived: false,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

      expect(product.sellingInventoryValue, isNull);
    });
  });

  group('low-stock status', () {
    test('marks a product low when any sack size has 10 sacks or fewer', () {
      Product product(
        double stockKg, {
        double? stock25KgSacks,
        double? stock50KgSacks,
      }) => Product(
        id: 'p',
        name: 'Rice',
        sackSizes: const [SackSize.kg25, SackSize.kg50],
        stockKg: stockKg,
        stock25KgSacks: stock25KgSacks,
        stock50KgSacks: stock50KgSacks,
        isArchived: false,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

      expect(product(250).stockStatus, ProductStockStatus.lowStock);
      expect(
        product(500, stock25KgSacks: 12, stock50KgSacks: 10).stockStatus,
        ProductStockStatus.lowStock,
      );
      expect(
        product(550, stock25KgSacks: 12, stock50KgSacks: 5).stockStatus,
        ProductStockStatus.lowStock,
      );
      expect(
        product(850, stock25KgSacks: 12, stock50KgSacks: 11).stockStatus,
        ProductStockStatus.inStock,
      );
      expect(product(0).stockStatus, ProductStockStatus.outOfStock);
    });

    test('does not invent an inventory value without an average cost', () {
      final product = Product(
        id: 'p',
        name: 'Rice',
        sackSizes: const [SackSize.kg25],
        stockKg: 250,
        sellingPrice25Kg: 800,
        isArchived: false,
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

      expect(product.weightedAverageCostPerKg, isNull);
      expect(product.totalInventoryValue, isNull);
    });
  });
}
