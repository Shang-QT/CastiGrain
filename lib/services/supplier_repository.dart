import '../models/supplier.dart';

/// Thrown when a supplier operation violates a business rule.
class SupplierException implements Exception {
  const SupplierException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class SupplierRepository {
  /// Watches suppliers. Admin Settings includes archived suppliers; the
  /// purchase workflow asks only for active ones.
  Stream<List<Supplier>> watchSuppliers({bool includeArchived = false});

  Future<String> addSupplier(SupplierDraft draft);

  Future<void> updateSupplier({
    required String supplierId,
    required SupplierDraft draft,
  });

  Future<void> setArchived({
    required String supplierId,
    required bool archived,
  });
}
