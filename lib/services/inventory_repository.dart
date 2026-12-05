import '../models/product.dart';
import '../models/stock_movement.dart';

/// Thrown when an inventory operation violates a business rule.
class InventoryException implements Exception {
  const InventoryException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Firestore operations live behind this interface so screens stay free of
/// database code and widget tests can use an in-memory implementation.
abstract class InventoryRepository {
  /// Watches products. Archived products are included when requested.
  Stream<List<Product>> watchProducts({bool includeArchived = false});

  /// Watches a single product, emitting `null` when it no longer exists.
  Stream<Product?> watchProduct(String productId);

  /// Watches the immutable movement history for a product.
  Stream<List<StockMovement>> watchMovements(String productId);

  /// Creates a product and its opening movement(s) atomically.
  Future<String> addProduct(ProductDraft draft);

  /// Updates descriptive fields only. Stock and movement history are never
  /// touched by this operation.
  Future<void> updateProductDetails({
    required String productId,
    required String name,
    required List<SackSize> sackSizes,
    required double? sellingPrice25Kg,
    required double? sellingPrice50Kg,
  });

  /// Archives or restores a product.
  Future<void> setArchived({required String productId, required bool archived});

  /// Permanently deletes a product only when it is archived.
  Future<void> deleteArchivedProduct(String productId);

  /// Records a stock movement and updates the product balance atomically.
  ///
  /// [quantityKg] is signed: positive increases stock, negative decreases it.
  /// [quantitySacks] is also signed when the entry was made in sacks.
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
  });
}
