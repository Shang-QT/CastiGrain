import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/product.dart';
import '../models/stock_movement.dart';
import 'inventory_calculations.dart';
import 'inventory_repository.dart';

/// Firestore-backed inventory storage.
///
/// Stock changes and their movement records are written in the same
/// transaction. Movement documents are append-only by design and by Security
/// Rules; corrections must be made with a new adjustment or reversal record.
class FirestoreInventoryRepository implements InventoryRepository {
  FirestoreInventoryRepository({this.firestore});

  static const String productsCollection = 'products';
  static const String movementsCollection = 'stock_movements';
  static const double _epsilon = 0.000001;

  /// Optional injected instance for tooling and tests.
  final FirebaseFirestore? firestore;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection(productsCollection);

  CollectionReference<Map<String, dynamic>> get _movements =>
      _db.collection(movementsCollection);

  @override
  Stream<List<Product>> watchProducts({bool includeArchived = false}) {
    final query = includeArchived
        ? _products
        : _products.where('isArchived', isEqualTo: false);

    return query.snapshots().map((snapshot) {
      final products = snapshot.docs
          .map((doc) => Product.fromMap(doc.id, doc.data()))
          .toList();
      products.sort((a, b) {
        final byName = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        if (byName != 0) return byName;
        return a.id.compareTo(b.id);
      });
      return products;
    });
  }

  @override
  Stream<Product?> watchProduct(String productId) {
    return _products.doc(productId).snapshots().map((snapshot) {
      final data = snapshot.data();
      if (!snapshot.exists || data == null) return null;
      return Product.fromMap(snapshot.id, data);
    });
  }

  @override
  Stream<List<StockMovement>> watchMovements(String productId) {
    // Query by productId only and sort in memory so the current implementation
    // does not require a composite Firestore index.
    return _movements.where('productId', isEqualTo: productId).snapshots().map((
      snapshot,
    ) {
      final movements = snapshot.docs
          .map((doc) => StockMovement.fromMap(doc.id, doc.data()))
          .toList();
      movements.sort((a, b) {
        final byDate = b.createdAt.compareTo(a.createdAt);
        if (byDate != 0) return byDate;
        return b.id.compareTo(a.id);
      });
      return movements;
    });
  }

  @override
  Future<String> addProduct(ProductDraft draft) async {
    final name = draft.name.trim();
    if (name.isEmpty) {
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

    final openingEntries = <_OpeningEntry>[];
    final supports25 = draft.sackSizes.contains(SackSize.kg25);
    final supports50 = draft.sackSizes.contains(SackSize.kg50);
    if (!supports25 && !supports50) {
      throw const InventoryException('Select at least one sack size.');
    }
    if (draft.opening25KgSacks > 0 && !supports25) {
      throw const InventoryException(
        'Add 25 kg sacks to the supported sack sizes before entering them.',
      );
    }
    if (draft.opening50KgSacks > 0 && !supports50) {
      throw const InventoryException(
        'Add 50 kg sacks to the supported sack sizes before entering them.',
      );
    }

    final sellingPrice25Kg = supports25
        ? _requireSellingPrice(draft.sellingPrice25Kg, SackSize.kg25)
        : null;
    final sellingPrice50Kg = supports50
        ? _requireSellingPrice(draft.sellingPrice50Kg, SackSize.kg50)
        : null;

    if (draft.opening25KgSacks > 0 && supports25) {
      openingEntries.add(
        _OpeningEntry(sacks: draft.opening25KgSacks, sackSize: SackSize.kg25),
      );
    }
    if (draft.opening50KgSacks > 0 && supports50) {
      openingEntries.add(
        _OpeningEntry(sacks: draft.opening50KgSacks, sackSize: SackSize.kg50),
      );
    }

    final openingStockKg = openingEntries.fold<double>(
      0,
      (total, entry) => total + entry.stockKg,
    );

    final productRef = _products.doc();

    await _db.runTransaction((transaction) async {
      transaction.set(productRef, {
        'name': name,
        'sackSizes': _sortedSackSizeValues(draft.sackSizes),
        'stockKg': openingStockKg,
        // Costing is intentionally not captured when a product is created.
        // Future purchase records will establish the weighted average cost.
        'weightedAverageCostPerKg': null,
        'sellingPrice25Kg': sellingPrice25Kg,
        'sellingPrice50Kg': sellingPrice50Kg,
        'stock25KgSacks': supports25 ? draft.opening25KgSacks : null,
        'stock50KgSacks': supports50 ? draft.opening50KgSacks : null,
        'isArchived': false,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      var previousStock = 0.0;
      for (final entry in openingEntries) {
        final newStock = previousStock + entry.stockKg;
        final movementRef = _movements.doc();
        transaction.set(
          movementRef,
          _movementData(
            productId: productRef.id,
            productName: name,
            type: StockMovementType.opening,
            quantityKg: entry.stockKg,
            quantitySacks: entry.sacks,
            sackSize: entry.sackSize,
            previousStockKg: previousStock,
            newStockKg: newStock,
            reason: 'Opening stock · ${entry.sackSize.label} sacks',
            unitCostPerKg: null,
            weightedAverageCostPerKg: null,
          ),
        );
        previousStock = newStock;
      }
    });

    return productRef.id;
  }

  @override
  Future<void> updateProductDetails({
    required String productId,
    required String name,
    required List<SackSize> sackSizes,
    required double? sellingPrice25Kg,
    required double? sellingPrice50Kg,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const InventoryException('Product name is required.');
    }
    if (sackSizes.isEmpty) {
      throw const InventoryException('Select at least one sack size.');
    }

    final supports25 = sackSizes.contains(SackSize.kg25);
    final supports50 = sackSizes.contains(SackSize.kg50);
    final price25 = supports25
        ? _requireSellingPrice(sellingPrice25Kg, SackSize.kg25)
        : null;
    final price50 = supports50
        ? _requireSellingPrice(sellingPrice50Kg, SackSize.kg50)
        : null;

    // This update intentionally never touches stockKg or movement history.
    await _products.doc(productId).update({
      'name': trimmedName,
      'sackSizes': _sortedSackSizeValues(sackSizes),
      'sellingPrice25Kg': price25,
      'sellingPrice50Kg': price50,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> setArchived({
    required String productId,
    required bool archived,
  }) async {
    await _products.doc(productId).update({
      'isArchived': archived,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> deleteArchivedProduct(String productId) async {
    final productRef = _products.doc(productId);
    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(productRef);
      if (!snapshot.exists) {
        throw const InventoryException('This product no longer exists.');
      }
      if (snapshot.data()?['isArchived'] != true) {
        throw const InventoryException(
          'Only archived products can be permanently deleted.',
        );
      }
      transaction.delete(productRef);
    });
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
    if (!quantityKg.isFinite || quantityKg.abs() <= _epsilon) {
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
    if (unitCostPerKg != null &&
        (!unitCostPerKg.isFinite || unitCostPerKg < 0)) {
      throw const InventoryException('Cost per kg cannot be negative.');
    }
    if (quantitySacks != null && sackSize == null) {
      throw const InventoryException('Select the sack size used.');
    }
    if (quantitySacks != null) {
      if (!quantitySacks.isFinite || quantitySacks.abs() <= _epsilon) {
        throw const InventoryException(
          'Sack quantity must be greater than zero.',
        );
      }
      final expectedKg = quantitySacks.abs() * sackSize!.kilograms;
      if ((expectedKg - quantityKg.abs()).abs() > 0.001) {
        throw const InventoryException(
          'Sack quantity does not match the kilogram quantity.',
        );
      }
    }

    final productRef = _products.doc(productId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(productRef);
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw const InventoryException('This product no longer exists.');
      }

      final product = Product.fromMap(snapshot.id, data);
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
      if (!newStock.isFinite) {
        throw const InventoryException('Invalid stock quantity.');
      }
      if (newStock < -_epsilon) {
        throw const InventoryException('Quantity exceeds the available stock.');
      }
      final normalizedNewStock = newStock < 0 ? 0.0 : newStock;

      var newAverageCost = product.weightedAverageCostPerKg;
      if (quantityKg > 0 && unitCostPerKg != null) {
        final currentCost = product.weightedAverageCostPerKg;
        if (currentCost == null) {
          // Do not invent a blended cost when the existing stock has no cost
          // basis. The incoming cost can only become the average when the
          // product was previously empty.
          newAverageCost = product.stockKg <= _epsilon ? unitCostPerKg : null;
        } else {
          newAverageCost = InventoryCalculator.weightedAverageCost(
            currentStockKg: math.max(product.stockKg, 0),
            currentAverageCostPerKg: currentCost,
            incomingStockKg: quantityKg,
            incomingCostPerKg: unitCostPerKg,
          );
        }
      }

      transaction.update(productRef, {
        'stockKg': normalizedNewStock,
        ..._nextSackStock(
          product: product,
          sackSize: sackSize,
          quantityKg: quantityKg,
          quantitySacks: quantitySacks,
        ),
        'weightedAverageCostPerKg': newAverageCost,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final movementRef = _movements.doc();
      transaction.set(
        movementRef,
        _movementData(
          productId: productId,
          productName: product.name,
          type: type,
          quantityKg: quantityKg,
          quantitySacks: quantitySacks,
          sackSize: sackSize,
          previousStockKg: product.stockKg,
          newStockKg: normalizedNewStock,
          reason: (reason?.trim().isEmpty ?? true) ? null : reason!.trim(),
          referenceType: referenceType,
          referenceId: referenceId,
          unitCostPerKg: unitCostPerKg,
          weightedAverageCostPerKg: newAverageCost,
        ),
      );
    });
  }

  /// Keeps the per-sack-size stock fields aligned with a movement.
  ///
  /// When the movement does not identify a sack size and the product supports
  /// more than one size, the split is unknown and both fields are cleared so
  /// readers fall back to the kilogram balance.
  Map<String, double?> _nextSackStock({
    required Product product,
    required SackSize? sackSize,
    required double quantityKg,
    required double? quantitySacks,
  }) {
    SackSize? affectedSize = sackSize;
    if (affectedSize == null && product.sackSizes.length == 1) {
      affectedSize = product.sackSizes.first;
    }

    if (affectedSize == null) {
      return const {'stock25KgSacks': null, 'stock50KgSacks': null};
    }

    final deltaSacks = quantitySacks ?? (quantityKg / affectedSize.kilograms);
    final next25 = product.supportsSackSize(SackSize.kg25)
        ? product.stockSacksFor(SackSize.kg25) +
              (affectedSize == SackSize.kg25 ? deltaSacks : 0)
        : null;
    final next50 = product.supportsSackSize(SackSize.kg50)
        ? product.stockSacksFor(SackSize.kg50) +
              (affectedSize == SackSize.kg50 ? deltaSacks : 0)
        : null;

    return {
      'stock25KgSacks': next25 == null ? null : (next25 < 0 ? 0.0 : next25),
      'stock50KgSacks': next50 == null ? null : (next50 < 0 ? 0.0 : next50),
    };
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

  Map<String, dynamic> _movementData({
    required String productId,
    required String productName,
    required StockMovementType type,
    required double quantityKg,
    required double previousStockKg,
    required double newStockKg,
    required double? weightedAverageCostPerKg,
    double? quantitySacks,
    SackSize? sackSize,
    String? reason,
    String? referenceType,
    String? referenceId,
    double? unitCostPerKg,
  }) {
    return {
      'productId': productId,
      'productName': productName,
      'createdAt': FieldValue.serverTimestamp(),
      'type': type.storageValue,
      'quantityKg': quantityKg,
      'quantitySacks': quantitySacks,
      'sackSizeKg': sackSize?.kilograms,
      'previousStockKg': previousStockKg,
      'newStockKg': newStockKg,
      'reason': reason,
      'referenceType': referenceType,
      'referenceId': referenceId,
      'unitCostPerKg': unitCostPerKg,
      'weightedAverageCostPerKg': weightedAverageCostPerKg,
    };
  }

  List<int> _sortedSackSizeValues(Iterable<SackSize> sizes) {
    final values = sizes.map((size) => size.kilograms).toSet().toList()..sort();
    return values;
  }
}

class _OpeningEntry {
  const _OpeningEntry({required this.sacks, required this.sackSize});

  final double sacks;
  final SackSize sackSize;

  double get stockKg => sacks * sackSize.kilograms;
}
