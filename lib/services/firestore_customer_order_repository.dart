import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/customer_order.dart';
import '../models/product.dart';
import '../models/sale.dart';
import 'customer_order_repository.dart';

/// Firestore-backed customer ordering for signed-in accounts.
///
/// Inventory is deducted as soon as an admin confirms an order. Completing the
/// order only records the matching sale, so stock is never deducted twice.
class FirestoreCustomerOrderRepository implements CustomerOrderRepository {
  FirestoreCustomerOrderRepository({this.firestore});

  static const String ordersCollection = 'customer_orders';
  static const String productsCollection = 'products';
  static const String salesCollection = 'sales';
  static const double _epsilon = 0.000001;

  final FirebaseFirestore? firestore;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _orders =>
      _db.collection(ordersCollection);

  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection(productsCollection);

  CollectionReference<Map<String, dynamic>> get _sales =>
      _db.collection(salesCollection);

  @override
  Stream<List<CustomerOrder>> watchOrders() {
    return _orders.snapshots().map(_mapOrders);
  }

  @override
  Stream<List<CustomerOrder>> watchCustomerOrders(String customerId) {
    return _orders
        .where('createdBy', isEqualTo: customerId)
        .snapshots()
        .map(_mapOrders);
  }

  List<CustomerOrder> _mapOrders(QuerySnapshot<Map<String, dynamic>> snapshot) {
    final orders = snapshot.docs
        .map((doc) => CustomerOrder.fromMap(doc.id, doc.data()))
        .toList();
    orders.sort((a, b) {
      final byDate = b.createdAt.compareTo(a.createdAt);
      if (byDate != 0) return byDate;
      return b.id.compareTo(a.id);
    });
    return orders;
  }

  @override
  Future<CustomerOrder> submitOrder({
    required String submissionKey,
    required String customerId,
    required List<SaleCartItem> items,
  }) async {
    if (customerId.trim().isEmpty) {
      throw const CustomerOrderException(
        'Please sign in before submitting an order.',
      );
    }
    if (!RegExp(r'^[A-Za-z0-9-]{8,64}$').hasMatch(submissionKey)) {
      throw const CustomerOrderException(
        'The order could not be prepared. Please try again.',
      );
    }
    if (items.isEmpty) {
      throw const CustomerOrderException('Add an item to your order.');
    }
    if (items.length > 100) {
      throw const CustomerOrderException(
        'An order cannot contain more than 100 cart lines.',
      );
    }

    final cart = _aggregateCart(items);
    final orderRef = _orders.doc(submissionKey);
    final productRefs = {
      for (final entry in cart.entries)
        entry.key.$1: _products.doc(entry.key.$1),
    };

    return _db.runTransaction<CustomerOrder>((transaction) async {
      // Reading first makes retries idempotent: the same submission key never
      // creates a second order.
      final existing = await transaction.get(orderRef);
      final existingData = existing.data();
      if (existing.exists && existingData != null) {
        return CustomerOrder.fromMap(existing.id, existingData);
      }

      final productSnapshots =
          <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final entry in productRefs.entries) {
        productSnapshots[entry.key] = await transaction.get(entry.value);
      }

      final orderItems = <Map<String, dynamic>>[];
      var totalAmount = 0.0;
      for (final entry in cart.entries) {
        final productId = entry.key.$1;
        final sackSize = entry.key.$2;
        final quantity = entry.value;
        final snapshot = productSnapshots[productId]!;
        final data = snapshot.data();
        if (!snapshot.exists || data == null) {
          throw const CustomerOrderException(
            'A selected product is no longer available.',
          );
        }
        final product = Product.fromMap(snapshot.id, data);
        if (product.isArchived) {
          throw CustomerOrderException(
            '${product.name} is no longer available.',
          );
        }
        if (!product.supportsSackSize(sackSize)) {
          throw CustomerOrderException(
            '${sackSize.label} sacks are no longer available for ${product.name}.',
          );
        }
        if (!SalesCalculator.hasUsableSackStock(product)) {
          throw CustomerOrderException(
            '${product.name} is not ready for ordering. Please ask store staff.',
          );
        }
        final price = product.sellingPrice(sackSize);
        if (price == null || !price.isFinite || price < 0) {
          throw CustomerOrderException(
            'No selling price is set for ${sackSize.label} ${product.name}.',
          );
        }
        final available = product.stockSacksFor(sackSize);
        if (quantity > available + _epsilon) {
          throw CustomerOrderException(
            'Only ${available.floor()} ${sackSize.label} sacks of '
            '${product.name} are available right now.',
          );
        }

        final subtotal = quantity * price;
        totalAmount += subtotal;
        orderItems.add({
          'productId': product.id,
          'productName': product.name,
          'sackSizeKg': sackSize.kilograms,
          'quantitySacks': quantity,
          'pricePerSack': price,
          'subtotal': subtotal,
        });
      }

      if (orderItems.isEmpty || totalAmount <= 0) {
        throw const CustomerOrderException('Add an item to your order.');
      }

      transaction.set(orderRef, {
        'reference': CustomerOrderReference.forSubmissionKey(submissionKey),
        'createdAt': FieldValue.serverTimestamp(),
        'createdBy': customerId,
        'items': orderItems,
        'totalAmount': totalAmount,
        'status': CustomerOrderStatus.pending.storageValue,
        'confirmedAt': null,
        'rejectedAt': null,
        'rejectionReason': null,
        'completedAt': null,
        'saleId': null,
        'stockDeducted': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      final now = DateTime.now();
      return CustomerOrder(
        id: orderRef.id,
        reference: CustomerOrderReference.forSubmissionKey(submissionKey),
        createdAt: now,
        createdBy: customerId,
        items: orderItems.map(SaleItem.fromMap).toList(),
        totalAmount: totalAmount,
        status: CustomerOrderStatus.pending,
      );
    });
  }

  @override
  Future<CustomerOrder> confirmOrder(String orderId) async {
    final orderRef = _orders.doc(orderId);

    return _db.runTransaction<CustomerOrder>((transaction) async {
      final orderSnapshot = await transaction.get(orderRef);
      final orderData = orderSnapshot.data();
      if (!orderSnapshot.exists || orderData == null) {
        throw const CustomerOrderException('This order no longer exists.');
      }
      final order = CustomerOrder.fromMap(orderSnapshot.id, orderData);
      if (!order.isPending) {
        throw CustomerOrderException(
          'This order is already ${order.status.label.toLowerCase()}.',
        );
      }

      await _deductStock(transaction, order.items);

      final now = DateTime.now();
      transaction.update(orderRef, {
        'status': CustomerOrderStatus.confirmed.storageValue,
        'confirmedAt': FieldValue.serverTimestamp(),
        'stockDeducted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return order.copyWith(
        status: CustomerOrderStatus.confirmed,
        confirmedAt: now,
        stockDeducted: true,
      );
    });
  }

  @override
  Future<CustomerOrder> rejectOrder({
    required String orderId,
    String? reason,
  }) async {
    final orderRef = _orders.doc(orderId);
    final trimmedReason = reason?.trim();

    return _db.runTransaction<CustomerOrder>((transaction) async {
      final orderSnapshot = await transaction.get(orderRef);
      final orderData = orderSnapshot.data();
      if (!orderSnapshot.exists || orderData == null) {
        throw const CustomerOrderException('This order no longer exists.');
      }
      final order = CustomerOrder.fromMap(orderSnapshot.id, orderData);
      if (!order.isPending) {
        throw CustomerOrderException(
          'This order is already ${order.status.label.toLowerCase()}.',
        );
      }

      final now = DateTime.now();
      transaction.update(orderRef, {
        'status': CustomerOrderStatus.rejected.storageValue,
        'rejectedAt': FieldValue.serverTimestamp(),
        'rejectionReason': (trimmedReason == null || trimmedReason.isEmpty)
            ? null
            : trimmedReason,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return order.copyWith(
        status: CustomerOrderStatus.rejected,
        rejectedAt: now,
        rejectionReason: (trimmedReason == null || trimmedReason.isEmpty)
            ? null
            : trimmedReason,
      );
    });
  }

  @override
  Future<CustomerOrder> completeOrder({
    required String orderId,
    required SalePaymentMethod paymentMethod,
  }) async {
    final orderRef = _orders.doc(orderId);
    final saleRef = _sales.doc();

    return _db.runTransaction<CustomerOrder>((transaction) async {
      final orderSnapshot = await transaction.get(orderRef);
      final orderData = orderSnapshot.data();
      if (!orderSnapshot.exists || orderData == null) {
        throw const CustomerOrderException('This order no longer exists.');
      }
      final order = CustomerOrder.fromMap(orderSnapshot.id, orderData);
      if (!order.isReadyForSale) {
        throw CustomerOrderException(
          order.isCompleted
              ? 'This order has already been completed.'
              : 'Confirm this order before completing the sale.',
        );
      }

      // Orders confirmed by older builds only reserved stock. Deduct it now so
      // completing them cannot leave inventory untouched.
      if (!order.stockDeducted) {
        await _deductStock(transaction, order.items);
      }

      final saleItems = [
        for (final item in order.items)
          {
            'productId': item.productId,
            'productName': item.productName,
            'sackSizeKg': item.sackSize.kilograms,
            'quantitySacks': item.quantitySacks,
            'pricePerSack': item.pricePerSack,
            'subtotal': item.subtotal,
          },
      ];
      final now = DateTime.now();
      final transactionNumber =
          'SAL-${now.year}${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}-'
          '${saleRef.id.substring(0, 6).toUpperCase()}';
      final isCredit = paymentMethod == SalePaymentMethod.credit;
      transaction.set(saleRef, {
        'transactionNumber': transactionNumber,
        'transactionDate': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'customerId': order.createdBy,
        'customerName': null,
        'customerPhone': null,
        'items': saleItems,
        'grandTotal': order.totalAmount,
        'paymentMethod': isCredit ? 'Credit' : 'Cash',
        'paymentStatus': isCredit ? 'Unpaid' : 'Paid',
        'receivableAmount': isCredit ? order.totalAmount : 0,
        'financialEffectsReversed': false,
        'status': 'Completed',
      });
      transaction.update(orderRef, {
        'status': CustomerOrderStatus.completed.storageValue,
        'completedAt': FieldValue.serverTimestamp(),
        'saleId': saleRef.id,
        'stockDeducted': true,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return order.copyWith(
        status: CustomerOrderStatus.completed,
        completedAt: now,
        saleId: saleRef.id,
        stockDeducted: true,
      );
    });
  }

  /// Deducts stock for every product line exactly as snapshotted on the order.
  Future<void> _deductStock(
    Transaction transaction,
    List<SaleItem> items,
  ) async {
    final quantities = _aggregateOrderItems(items);
    final quantitiesByProduct = <String, Map<SackSize, int>>{};
    for (final entry in quantities.entries) {
      quantitiesByProduct
          .putIfAbsent(entry.key.$1, () => {})
          .update(
            entry.key.$2,
            (quantity) => quantity + entry.value,
            ifAbsent: () => entry.value,
          );
    }
    final productRefs = {
      for (final entry in quantitiesByProduct.entries)
        entry.key: _products.doc(entry.key),
    };

    final productSnapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
    for (final entry in productRefs.entries) {
      productSnapshots[entry.key] = await transaction.get(entry.value);
    }

    for (final entry in quantitiesByProduct.entries) {
      final productId = entry.key;
      final product = _requireProduct(
        productSnapshots[productId],
        'A product in this order no longer exists.',
      );
      if (!SalesCalculator.hasUsableSackStock(product)) {
        throw CustomerOrderException(
          'Per-size stock is no longer fully recorded for ${product.name}.',
        );
      }
      final requested25 = entry.value[SackSize.kg25] ?? 0;
      final requested50 = entry.value[SackSize.kg50] ?? 0;
      if (requested25 > 0 && !product.supportsSackSize(SackSize.kg25)) {
        throw CustomerOrderException(
          '${product.name} no longer supports 25 kg sacks.',
        );
      }
      if (requested50 > 0 && !product.supportsSackSize(SackSize.kg50)) {
        throw CustomerOrderException(
          '${product.name} no longer supports 50 kg sacks.',
        );
      }
      final available25 = product.stockSacksFor(SackSize.kg25);
      final available50 = product.stockSacksFor(SackSize.kg50);
      if (requested25 > available25 + _epsilon) {
        throw CustomerOrderException(
          'Only ${available25.floor()} 25 kg sacks of '
          '${product.name} are available right now.',
        );
      }
      if (requested50 > available50 + _epsilon) {
        throw CustomerOrderException(
          'Only ${available50.floor()} 50 kg sacks of '
          '${product.name} are available right now.',
        );
      }
      final nextStockKg =
          product.stockKg -
          requested25 * SackSize.kg25.kilograms -
          requested50 * SackSize.kg50.kilograms;
      if (!nextStockKg.isFinite || nextStockKg < -_epsilon) {
        throw CustomerOrderException(
          'Total stock for ${product.name} is inconsistent with its '
          'per-size sack balances.',
        );
      }

      final stockUpdate = <String, dynamic>{
        'stockKg': nextStockKg < 0 ? 0.0 : nextStockKg,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (product.supportsSackSize(SackSize.kg25)) {
        stockUpdate['stock25KgSacks'] = available25 - requested25;
      }
      if (product.supportsSackSize(SackSize.kg50)) {
        stockUpdate['stock50KgSacks'] = available50 - requested50;
      }
      transaction.update(productRefs[productId]!, stockUpdate);
    }
  }

  Map<(String, SackSize), int> _aggregateCart(List<SaleCartItem> items) {
    final aggregated = <(String, SackSize), int>{};
    for (final item in items) {
      if (item.quantitySacks <= 0) {
        throw const CustomerOrderException(
          'Every item must have a positive quantity.',
        );
      }
      aggregated.update(
        (item.productId, item.sackSize),
        (quantity) => quantity + item.quantitySacks,
        ifAbsent: () => item.quantitySacks,
      );
    }
    return aggregated;
  }

  Map<(String, SackSize), int> _aggregateOrderItems(List<SaleItem> items) {
    final aggregated = <(String, SackSize), int>{};
    for (final item in items) {
      aggregated.update(
        (item.productId, item.sackSize),
        (quantity) => quantity + item.quantitySacks,
        ifAbsent: () => item.quantitySacks,
      );
    }
    return aggregated;
  }

  Product _requireProduct(
    DocumentSnapshot<Map<String, dynamic>>? snapshot,
    String missingMessage,
  ) {
    final data = snapshot?.data();
    if (snapshot == null || !snapshot.exists || data == null) {
      throw CustomerOrderException(missingMessage);
    }
    final product = Product.fromMap(snapshot.id, data);
    if (product.isArchived) {
      throw CustomerOrderException('${product.name} is archived.');
    }
    return product;
  }
}
