import '../models/purchase.dart';

/// Thrown when a purchase operation violates a business rule.
class PurchaseException implements Exception {
  const PurchaseException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class PurchaseRepository {
  Stream<List<PurchaseRecord>> watchPurchases();

  /// Creates a Pending Receipt purchase. Inventory is deliberately untouched
  /// until [receivePurchase] is called.
  Future<String> createPurchase({
    required String supplierId,
    required List<PurchaseCartItem> items,
    required PurchasePaymentStatus paymentStatus,
  });

  /// Atomically marks a pending purchase Received and increases the matching
  /// per-size sack stock exactly once.
  Future<void> receivePurchase(String purchaseId);

  /// Cancels a purchase that has not yet affected stock.
  Future<void> cancelPurchase({required String purchaseId, String? reason});

  /// Changes only the payment status; receiving stock is never affected.
  Future<void> updatePaymentStatus({
    required String purchaseId,
    required PurchasePaymentStatus paymentStatus,
  });
}
