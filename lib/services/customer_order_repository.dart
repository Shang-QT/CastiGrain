import '../models/customer_order.dart';
import '../models/sale.dart';

/// Thrown when a customer order operation violates a business rule.
class CustomerOrderException implements Exception {
  const CustomerOrderException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Customer order storage used by both the store-device ordering flow and the
/// admin Sales page.
abstract class CustomerOrderRepository {
  /// Watches every submitted order. Admin screens filter by status in memory so
  /// no composite Firestore index is required.
  Stream<List<CustomerOrder>> watchOrders();

  /// Watches only the signed-in customer's own orders.
  Stream<List<CustomerOrder>> watchCustomerOrders(String customerId);

  /// Submits an order without deducting stock.
  ///
  /// [submissionKey] makes the write idempotent. The repository re-reads every
  /// product and ignores client-supplied prices when building the stored order.
  Future<CustomerOrder> submitOrder({
    required String submissionKey,
    required String customerId,
    required List<SaleCartItem> items,
  });

  /// Confirms a pending order and deducts its stock immediately.
  Future<CustomerOrder> confirmOrder(String orderId);

  /// Rejects a pending order. Stock is never changed.
  Future<CustomerOrder> rejectOrder({required String orderId, String? reason});

  /// Fulfils a confirmed order by creating a completed sale. Physical stock was
  /// already deducted when the order was confirmed, so this only records the
  /// sale and moves the order into Sales History.
  Future<CustomerOrder> completeOrder({
    required String orderId,
    required SalePaymentMethod paymentMethod,
  });
}
