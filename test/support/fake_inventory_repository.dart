import 'dart:async';
import 'dart:math' as math;

import 'package:castigrain/models/product.dart';
import 'package:castigrain/models/stock_movement.dart';
import 'package:castigrain/services/inventory_calculations.dart';
import 'package:castigrain/services/inventory_repository.dart';

/// In-memory repository used by widget tests so no Firebase setup is needed.
class FakeInventoryRepository implements InventoryRepository {
  FakeInventoryRepository({
    List<Product>? products,
    List<StockMovement>? movements,
  }) : _products = [...?products],
       _movements = [...?movements];

  factory FakeInventoryRepository.seeded() {
    final now = DateTime(2026, 12, 5, 9, 30);
    final products = [
      Product(
        id: 'p1',
        name: 'Dinorado Rice',
        sackSizes: const [SackSize.kg25, SackSize.kg50],
        stockKg: 300,
        weightedAverageCostPerKg: 52,
        sellingPrice25Kg: 800,
        sellingPrice50Kg: 1500,
        stock25KgSacks: 4,
        stock50KgSacks: 4,
        isArchived: false,
        createdAt: now.subtract(const Duration(days: 40)),
        updatedAt: now,
      ),
      Product(
        id: 'p2',
        name: 'Sinandomeng Rice',
        sackSizes: const [SackSize.kg25, SackSize.kg50],
        stockKg: 320,
        weightedAverageCostPerKg: 48,
        sellingPrice25Kg: 850,
        sellingPrice50Kg: 1600,
        stock25KgSacks: 4.8,
        stock50KgSacks: 4,
        isArchived: false,
        createdAt: now.subtract(const Duration(days: 35)),
        updatedAt: now,
      ),
      Product(
        id: 'p3',
        name: 'Jasmine Rice',
        sackSizes: const [SackSize.kg25, SackSize.kg50],
        stockKg: 45,
        weightedAverageCostPerKg: 60,
        sellingPrice25Kg: 900,
        sellingPrice50Kg: 1700,
        stock25KgSacks: 0.2,
        stock50KgSacks: 0.8,
        isArchived: false,
        createdAt: now.subtract(const Duration(days: 30)),
        updatedAt: now,
      ),
      Product(
        id: 'p4',
        name: 'Well-Milled Rice',
        sackSizes: const [SackSize.kg25, SackSize.kg50],
        stockKg: 250,
        weightedAverageCostPerKg: 45,
        sellingPrice25Kg: 700,
        sellingPrice50Kg: 1300,
        stock25KgSacks: 2,
        stock50KgSacks: 4,
        isArchived: false,
        createdAt: now.subtract(const Duration(days: 25)),
        updatedAt: now,
      ),
      Product(
        id: 'p5',
        name: 'Premium Rice',
        sackSizes: const [SackSize.kg50],
        stockKg: 0,
        sellingPrice50Kg: 1800,
        isArchived: false,
        createdAt: now.subtract(const Duration(days: 20)),
        updatedAt: now,
      ),
      Product(
        id: 'p6',
        name: 'Old Crop Rice',
        sackSizes: const [SackSize.kg50],
        stockKg: 100,
        weightedAverageCostPerKg: 40,
        sellingPrice50Kg: 1200,
        isArchived: true,
        createdAt: now.subtract(const Duration(days: 90)),
        updatedAt: now.subtract(const Duration(days: 10)),
      ),
    ];

    final movements = [
      StockMovement(
        id: 'm1',
        productId: 'p1',
        productName: 'Dinorado Rice',
        createdAt: now.subtract(const Duration(days: 40)),
        type: StockMovementType.opening,
        quantityKg: 300,
        quantitySacks: 6,
        sackSize: SackSize.kg50,
        previousStockKg: 0,
        newStockKg: 300,
        reason: 'Opening stock · 50 kg sacks',
        unitCostPerKg: 52,
        weightedAverageCostPerKg: 52,
      ),
      StockMovement(
        id: 'm2',
        productId: 'p3',
        productName: 'Jasmine Rice',
        createdAt: now.subtract(const Duration(days: 30)),
        type: StockMovementType.opening,
        quantityKg: 45,
        previousStockKg: 0,
        newStockKg: 45,
        reason: 'Opening stock',
        unitCostPerKg: 60,
        weightedAverageCostPerKg: 60,
      ),
    ];

    return FakeInventoryRepository(products: products, movements: movements);
  }

  final List<Product> _products;
  final List<StockMovement> _movements;
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _productCounter = 100;
  int _movementCounter = 100;

  @override
  Stream<List<Product>> watchProducts({bool includeArchived = false}) async* {
    yield _productSnapshot(includeArchived);
    await for (final _ in _changes.stream) {
      yield _productSnapshot(includeArchived);
    }
  }

  @override
  Stream<Product?> watchProduct(String productId) async* {
    yield _findProduct(productId);
    await for (final _ in _changes.stream) {
      yield _findProduct(productId);
    }
  }

  @override
  Stream<List<StockMovement>> watchMovements(String productId) async* {
    yield _movementSnapshot(productId);
    await for (final _ in _changes.stream) {
      yield _movementSnapshot(productId);
    }
  }

  @override
  Future<String> addProduct(ProductDraft draft) async {
    if (draft.name.trim().isEmpty) {
      throw const InventoryException('Product name is required.');
    }
    if (draft.sackSizes.isEmpty) {
      throw const InventoryException('Select at least one sack size.');
    }
    if (draft.opening25KgSacks < 0 || draft.opening50KgSacks < 0) {
      throw const InventoryException(
        'Opening sack quantities cannot be negative.',
      );
    }
    final supports25 = draft.sackSizes.contains(SackSize.kg25);
    final supports50 = draft.sackSizes.contains(SackSize.kg50);
    final price25 = supports25
        ? _requireSellingPrice(draft.sellingPrice25Kg, SackSize.kg25)
        : null;
    final price50 = supports50
        ? _requireSellingPrice(draft.sellingPrice50Kg, SackSize.kg50)
        : null;

    final now = DateTime.now();
    final id = 'p${_productCounter++}';
    final sortedSackSizes = List<SackSize>.of(draft.sackSizes)
      ..sort((a, b) => a.kilograms.compareTo(b.kilograms));
    final openingKg = draft.openingStockKg;
    final product = Product(
      id: id,
      name: draft.name.trim(),
      sackSizes: sortedSackSizes,
      stockKg: openingKg,
      sellingPrice25Kg: price25,
      sellingPrice50Kg: price50,
      stock25KgSacks: supports25 ? draft.opening25KgSacks : null,
      stock50KgSacks: supports50 ? draft.opening50KgSacks : null,
      isArchived: false,
      createdAt: now,
      updatedAt: now,
    );
    _products.add(product);

    var previous = 0.0;
    if (draft.sackSizes.contains(SackSize.kg25) && draft.opening25KgSacks > 0) {
      final kg = draft.opening25KgSacks * SackSize.kg25.kilograms;
      _movements.add(
        StockMovement(
          id: 'm${_movementCounter++}',
          productId: id,
          productName: product.name,
          createdAt: now,
          type: StockMovementType.opening,
          quantityKg: kg,
          quantitySacks: draft.opening25KgSacks,
          sackSize: SackSize.kg25,
          previousStockKg: previous,
          newStockKg: previous + kg,
          reason: 'Opening stock · 25 kg sacks',
        ),
      );
      previous += kg;
    }
    if (draft.sackSizes.contains(SackSize.kg50) && draft.opening50KgSacks > 0) {
      final kg = draft.opening50KgSacks * SackSize.kg50.kilograms;
      _movements.add(
        StockMovement(
          id: 'm${_movementCounter++}',
          productId: id,
          productName: product.name,
          createdAt: now,
          type: StockMovementType.opening,
          quantityKg: kg,
          quantitySacks: draft.opening50KgSacks,
          sackSize: SackSize.kg50,
          previousStockKg: previous,
          newStockKg: previous + kg,
          reason: 'Opening stock · 50 kg sacks',
        ),
      );
    }

    _notify();
    return id;
  }

  /// Test-only helper: creates a zero-stock product introduced by a purchase.
  Product createPurchaseProduct({
    required String name,
    required Set<SackSize> sackSizes,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const InventoryException('Product name is required.');
    }
    if (sackSizes.isEmpty) {
      throw const InventoryException('Select at least one sack size.');
    }
    final now = DateTime.now();
    final sorted = sackSizes.toList()
      ..sort((a, b) => a.kilograms.compareTo(b.kilograms));
    final product = Product(
      id: 'p${_productCounter++}',
      name: trimmed,
      sackSizes: sorted,
      stockKg: 0,
      sellingPrice25Kg: null,
      sellingPrice50Kg: null,
      stock25KgSacks: sorted.contains(SackSize.kg25) ? 0 : null,
      stock50KgSacks: sorted.contains(SackSize.kg50) ? 0 : null,
      isArchived: false,
      createdAt: now,
      updatedAt: now,
    );
    _products.add(product);
    _notify();
    return product;
  }

  /// Test-only helper mirroring receiving a purchase in an unsupported size.
  void ensureSackSizes(String productId, Iterable<SackSize> sizes) {
    final index = _products.indexWhere((product) => product.id == productId);
    if (index == -1) {
      throw const InventoryException('This product no longer exists.');
    }
    final product = _products[index];
    final merged = <SackSize>{...product.sackSizes, ...sizes}.toList()
      ..sort((a, b) => a.kilograms.compareTo(b.kilograms));
    final supports25 = merged.contains(SackSize.kg25);
    final supports50 = merged.contains(SackSize.kg50);
    final original25 = product.supportsSackSize(SackSize.kg25);
    final original50 = product.supportsSackSize(SackSize.kg50);
    _products[index] = product.copyWith(
      sackSizes: merged,
      stock25KgSacks: supports25 && !original25 ? 0 : null,
      stock50KgSacks: supports50 && !original50 ? 0 : null,
      clearStock25KgSacks: !supports25,
      clearStock50KgSacks: !supports50,
      updatedAt: DateTime.now(),
    );
  }

  @override
  Future<void> updateProductDetails({
    required String productId,
    required String name,
    required List<SackSize> sackSizes,
    required double? sellingPrice25Kg,
    required double? sellingPrice50Kg,
  }) async {
    if (name.trim().isEmpty) {
      throw const InventoryException('Product name is required.');
    }
    if (sackSizes.isEmpty) {
      throw const InventoryException('Select at least one sack size.');
    }
    final index = _products.indexWhere((product) => product.id == productId);
    if (index == -1) {
      throw const InventoryException('This product no longer exists.');
    }
    final existing = _products[index];
    final supports25 = sackSizes.contains(SackSize.kg25);
    final supports50 = sackSizes.contains(SackSize.kg50);
    final price25 = supports25
        ? _requireSellingPrice(sellingPrice25Kg, SackSize.kg25)
        : null;
    final price50 = supports50
        ? _requireSellingPrice(sellingPrice50Kg, SackSize.kg50)
        : null;

    _products[index] = Product(
      id: existing.id,
      name: name.trim(),
      sackSizes: List<SackSize>.of(sackSizes)
        ..sort((a, b) => a.kilograms.compareTo(b.kilograms)),
      stockKg: existing.stockKg,
      weightedAverageCostPerKg: existing.weightedAverageCostPerKg,
      sellingPrice25Kg: price25,
      sellingPrice50Kg: price50,
      stock25KgSacks: existing.stock25KgSacks,
      stock50KgSacks: existing.stock50KgSacks,
      isArchived: existing.isArchived,
      createdAt: existing.createdAt,
      updatedAt: DateTime.now(),
    );
    _notify();
  }

  @override
  Future<void> setArchived({
    required String productId,
    required bool archived,
  }) async {
    final index = _products.indexWhere((product) => product.id == productId);
    if (index == -1) {
      throw const InventoryException('This product no longer exists.');
    }
    _products[index] = _products[index].copyWith(
      isArchived: archived,
      updatedAt: DateTime.now(),
    );
    _notify();
  }

  @override
  Future<void> deleteArchivedProduct(String productId) async {
    final index = _products.indexWhere((product) => product.id == productId);
    if (index == -1) {
      throw const InventoryException('This product no longer exists.');
    }
    if (!_products[index].isArchived) {
      throw const InventoryException(
        'Only archived products can be permanently deleted.',
      );
    }
    _products.removeAt(index);
    _notify();
  }

  @override
  Future<void> recordStockMovement({
    required String productId,
    required StockMovementType type,
    required double quantityKg,
    double? quantitySacks,
    SackSize? sackSize,
    double? unitCostPerKg,
    String? reason,
    String? referenceType,
    String? referenceId,
  }) async {
    if (!quantityKg.isFinite || quantityKg.abs() <= 0.000001) {
      throw const InventoryException('Quantity must be greater than zero.');
    }
    if (type == StockMovementType.opening) {
      throw const InventoryException(
        'Opening stock is recorded only when a product is created.',
      );
    }
    if (type.alwaysIncreases && quantityKg <= 0) {
      throw const InventoryException('This movement must increase stock.');
    }
    if (type.alwaysDecreases && quantityKg >= 0) {
      throw const InventoryException('This movement must decrease stock.');
    }
    if (quantitySacks != null && sackSize == null) {
      throw const InventoryException('Select the sack size used.');
    }
    final index = _products.indexWhere((product) => product.id == productId);
    if (index == -1) {
      throw const InventoryException('This product no longer exists.');
    }
    final product = _products[index];
    if (product.isArchived) {
      throw const InventoryException(
        'This product is archived. Restore it before adjusting stock.',
      );
    }
    if (sackSize != null && !product.supportsSackSize(sackSize)) {
      throw InventoryException(
        '${sackSize.label} sacks are not supported for this product.',
      );
    }

    final newStock = product.stockKg + quantityKg;
    if (newStock < -0.000001) {
      throw const InventoryException('Quantity exceeds the available stock.');
    }
    final normalizedStock = newStock < 0 ? 0.0 : newStock;
    var averageCost = product.weightedAverageCostPerKg;
    if (quantityKg > 0 && unitCostPerKg != null) {
      final currentCost = product.weightedAverageCostPerKg;
      if (currentCost == null) {
        averageCost = product.stockKg <= 0.000001 ? unitCostPerKg : null;
      } else {
        averageCost = InventoryCalculator.weightedAverageCost(
          currentStockKg: math.max(product.stockKg, 0),
          currentAverageCostPerKg: currentCost,
          incomingStockKg: quantityKg,
          incomingCostPerKg: unitCostPerKg,
        );
      }
    }
    final sackStock = _nextSackStock(
      product: product,
      sackSize: sackSize,
      quantityKg: quantityKg,
      quantitySacks: quantitySacks,
    );
    _products[index] = product.copyWith(
      stockKg: normalizedStock,
      weightedAverageCostPerKg: averageCost,
      stock25KgSacks: sackStock.$1,
      stock50KgSacks: sackStock.$2,
      clearStock25KgSacks: sackStock.$1 == null,
      clearStock50KgSacks: sackStock.$2 == null,
      updatedAt: DateTime.now(),
    );
    _movements.add(
      StockMovement(
        id: 'm${_movementCounter++}',
        productId: productId,
        productName: product.name,
        createdAt: DateTime.now(),
        type: type,
        quantityKg: quantityKg,
        quantitySacks: quantitySacks,
        sackSize: sackSize,
        previousStockKg: product.stockKg,
        newStockKg: normalizedStock,
        reason: reason,
        referenceType: referenceType,
        referenceId: referenceId,
        unitCostPerKg: unitCostPerKg,
        weightedAverageCostPerKg: averageCost,
      ),
    );
    _notify();
  }

  /// Exposes a snapshot for test-only sales repositories.
  List<Product> get products => List<Product>.unmodifiable(_products);

  Product? findProduct(String productId) => _findProduct(productId);

  (double?, double?) _nextSackStock({
    required Product product,
    required SackSize? sackSize,
    required double quantityKg,
    required double? quantitySacks,
  }) {
    SackSize? affectedSize = sackSize;
    if (affectedSize == null && product.sackSizes.length == 1) {
      affectedSize = product.sackSizes.first;
    }
    if (affectedSize == null) return (null, null);

    final deltaSacks = quantitySacks ?? (quantityKg / affectedSize.kilograms);
    final next25 = product.supportsSackSize(SackSize.kg25)
        ? product.stockSacksFor(SackSize.kg25) +
              (affectedSize == SackSize.kg25 ? deltaSacks : 0)
        : null;
    final next50 = product.supportsSackSize(SackSize.kg50)
        ? product.stockSacksFor(SackSize.kg50) +
              (affectedSize == SackSize.kg50 ? deltaSacks : 0)
        : null;
    return (
      next25 == null ? null : (next25 < 0 ? 0.0 : next25),
      next50 == null ? null : (next50 < 0 ? 0.0 : next50),
    );
  }

  double _requireSellingPrice(double? price, SackSize size) {
    if (price == null) {
      throw InventoryException(
        'Enter the selling price for ${size.label} sacks.',
      );
    }
    if (!price.isFinite || price < 0) {
      throw InventoryException(
        '${size.label} sack selling price cannot be negative.',
      );
    }
    return price;
  }

  List<Product> _productSnapshot(bool includeArchived) {
    final products = _products
        .where((product) => includeArchived || !product.isArchived)
        .toList();
    products.sort((a, b) {
      final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (byName != 0) return byName;
      return a.id.compareTo(b.id);
    });
    return products;
  }

  List<StockMovement> _movementSnapshot(String productId) {
    final movements = _movements
        .where((movement) => movement.productId == productId)
        .toList();
    movements.sort((a, b) {
      final byDate = b.createdAt.compareTo(a.createdAt);
      if (byDate != 0) return byDate;
      return b.id.compareTo(a.id);
    });
    return movements;
  }

  Product? _findProduct(String productId) {
    for (final product in _products) {
      if (product.id == productId) return product;
    }
    return null;
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }
}
