import 'dart:async';

import 'package:castigrain/models/customer_order.dart';
import 'package:castigrain/models/sale.dart';
import 'package:castigrain/services/customer_order_repository.dart';

/// In-memory customer order repository for widget tests.
class FakeCustomerOrderRepository implements CustomerOrderRepository {
  FakeCustomerOrderRepository({List<CustomerOrder>? orders})
    : _orders = [...?orders];

  final List<CustomerOrder> _orders;
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _saleCounter = 0;

  /// Optional failure injected by a test.
  CustomerOrderException? submitFailure;

  List<CustomerOrder> get orders => List.unmodifiable(_orders);

  @override
  Stream<List<CustomerOrder>> watchOrders() async* {
    yield _sorted(_orders);
    await for (final _ in _changes.stream) {
      yield _sorted(_orders);
    }
  }

  @override
  Stream<List<CustomerOrder>> watchCustomerOrders(String customerId) async* {
    yield _sorted(_orders.where((order) => order.createdBy == customerId));
    await for (final _ in _changes.stream) {
      yield _sorted(_orders.where((order) => order.createdBy == customerId));
    }
  }

  @override
  Future<CustomerOrder> submitOrder({
    required String submissionKey,
    required String customerId,
    required List<SaleCartItem> items,
  }) async {
    final failure = submitFailure;
    if (failure != null) throw failure;
    final existing = _orders.where((order) => order.id == submissionKey);
    if (existing.isNotEmpty) return existing.first;
    if (items.isEmpty) {
      throw const CustomerOrderException('Add an item to your order.');
    }
    final now = DateTime.now();
    final orderItems = [
      for (final item in items)
        SaleItem(
          productId: item.productId,
          productName: item.productName,
          sackSize: item.sackSize,
          quantitySacks: item.quantitySacks,
          pricePerSack: item.pricePerSack,
          subtotal: item.subtotal,
        ),
    ];
    final order = CustomerOrder(
      id: submissionKey,
      reference: CustomerOrderReference.forSubmissionKey(submissionKey),
      createdAt: now,
      createdBy: customerId,
      items: orderItems,
      totalAmount: orderItems.fold(0, (total, item) => total + item.subtotal),
      status: CustomerOrderStatus.pending,
    );
    _orders.add(order);
    _notify();
    return order;
  }

  @override
  Future<CustomerOrder> confirmOrder(String orderId) async {
    final index = _indexOf(orderId);
    final order = _orders[index];
    if (!order.isPending) {
      throw const CustomerOrderException('This order is not pending.');
    }
    final updated = order.copyWith(
      status: CustomerOrderStatus.confirmed,
      confirmedAt: DateTime.now(),
    );
    _orders[index] = updated;
    _notify();
    return updated;
  }

  @override
  Future<CustomerOrder> rejectOrder({
    required String orderId,
    String? reason,
  }) async {
    final index = _indexOf(orderId);
    final order = _orders[index];
    if (!order.isPending) {
      throw const CustomerOrderException('This order is not pending.');
    }
    final updated = order.copyWith(
      status: CustomerOrderStatus.rejected,
      rejectedAt: DateTime.now(),
      rejectionReason: reason?.trim(),
    );
    _orders[index] = updated;
    _notify();
    return updated;
  }

  @override
  Future<CustomerOrder> completeOrder({
    required String orderId,
    required SalePaymentMethod paymentMethod,
  }) async {
    final index = _indexOf(orderId);
    final order = _orders[index];
    if (!order.isReadyForSale) {
      throw const CustomerOrderException('This order is not confirmed.');
    }
    final updated = order.copyWith(
      status: CustomerOrderStatus.completed,
      completedAt: DateTime.now(),
      saleId: 'sale-${++_saleCounter}',
    );
    _orders[index] = updated;
    _notify();
    return updated;
  }

  int _indexOf(String orderId) {
    final index = _orders.indexWhere((order) => order.id == orderId);
    if (index == -1) {
      throw const CustomerOrderException('This order no longer exists.');
    }
    return index;
  }

  List<CustomerOrder> _sorted(Iterable<CustomerOrder> source) {
    final sorted = [...source]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(sorted);
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }
}
