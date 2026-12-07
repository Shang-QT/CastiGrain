import 'package:cloud_firestore/cloud_firestore.dart';

import 'product.dart';

/// Warehousing state of a purchase. Payment is tracked independently.
enum PurchaseReceivingStatus {
  pendingReceipt('Pending Receipt'),
  received('Received'),
  cancelled('Cancelled');

  const PurchaseReceivingStatus(this.label);

  final String label;

  static PurchaseReceivingStatus? fromStorage(Object? value) {
    for (final status in values) {
      if (status.label == value) return status;
    }
    return null;
  }
}

/// A purchase is either fully paid or fully unpaid. Partial payments are
/// intentionally not represented.
enum PurchasePaymentStatus {
  paid('Paid'),
  unpaid('Unpaid');

  const PurchasePaymentStatus(this.label);

  final String label;

  static PurchasePaymentStatus? fromStorage(Object? value) {
    for (final status in values) {
      if (status.label == value) return status;
    }
    return null;
  }
}

/// One editable line in the purchase cart.
class PurchaseCartItem {
  const PurchaseCartItem({
    required this.productId,
    required this.productName,
    required this.sackSize,
    required this.quantitySacks,
    required this.purchaseCostPerSack,
    this.isNewProduct = false,
  });

  final String productId;
  final String productName;
  final SackSize sackSize;
  final int quantitySacks;
  final double purchaseCostPerSack;

  /// True when this line introduces a product that is not in Inventory yet.
  ///
  /// The repository creates the Inventory product with zero stock when the
  /// purchase is saved, then receiving adds the purchased sacks.
  final bool isNewProduct;

  double get subtotal => quantitySacks * purchaseCostPerSack;

  PurchaseCartItem copyWith({
    int? quantitySacks,
    double? purchaseCostPerSack,
    bool? isNewProduct,
  }) => PurchaseCartItem(
    productId: productId,
    productName: productName,
    sackSize: sackSize,
    quantitySacks: quantitySacks ?? this.quantitySacks,
    purchaseCostPerSack: purchaseCostPerSack ?? this.purchaseCostPerSack,
    isNewProduct: isNewProduct ?? this.isNewProduct,
  );
}

/// A persisted purchase line. Purchase cost is a snapshot and is never read
/// from the product's selling price.
class PurchaseItem {
  const PurchaseItem({
    required this.productId,
    required this.productName,
    required this.sackSize,
    required this.quantitySacks,
    required this.purchaseCostPerSack,
    required this.subtotal,
  });

  final String productId;
  final String productName;
  final SackSize sackSize;
  final int quantitySacks;
  final double purchaseCostPerSack;
  final double subtotal;

  factory PurchaseItem.fromMap(Map<String, dynamic> map) {
    final productId = map['productId'];
    final productName = map['productName'];
    final sackSize = SackSize.fromKilograms(map['sackSizeKg']);
    final quantity = map['quantitySacks'];
    final cost = map['purchaseCostPerSack'];
    final subtotal = map['subtotal'];
    if (productId is! String || productId.isEmpty) {
      throw const FormatException('Purchase item has no valid product ID.');
    }
    if (productName is! String || productName.isEmpty) {
      throw const FormatException('Purchase item has no valid product name.');
    }
    if (sackSize == null) {
      throw const FormatException(
        'Purchase item has an unsupported sack size.',
      );
    }
    if (quantity is! int || quantity <= 0) {
      throw const FormatException(
        'Purchase item has an invalid sack quantity.',
      );
    }
    if (cost is! num || !cost.isFinite || cost <= 0) {
      throw const FormatException('Purchase item has an invalid cost.');
    }
    if (subtotal is! num || !subtotal.isFinite || subtotal < 0) {
      throw const FormatException('Purchase item has an invalid subtotal.');
    }
    if ((subtotal - quantity * cost).abs() > 0.000001) {
      throw const FormatException('Purchase item subtotal does not match.');
    }
    return PurchaseItem(
      productId: productId,
      productName: productName,
      sackSize: sackSize,
      quantitySacks: quantity,
      purchaseCostPerSack: cost.toDouble(),
      subtotal: subtotal.toDouble(),
    );
  }
}

/// A complete purchase record.
class PurchaseRecord {
  const PurchaseRecord({
    required this.id,
    required this.purchaseNumber,
    required this.purchaseDate,
    required this.createdAt,
    required this.supplierId,
    required this.supplierName,
    required this.items,
    required this.totalPurchaseCost,
    required this.receivingStatus,
    required this.paymentStatus,
    required this.inventoryApplied,
    this.supplierContactPerson,
    this.supplierPhone,
    this.supplierAddress,
    this.receivedAt,
    this.cancelledAt,
    this.cancellationReason,
  });

  final String id;
  final String purchaseNumber;
  final DateTime purchaseDate;
  final DateTime createdAt;
  final String supplierId;
  final String supplierName;
  final String? supplierContactPerson;
  final String? supplierPhone;
  final String? supplierAddress;
  final List<PurchaseItem> items;
  final double totalPurchaseCost;
  final PurchaseReceivingStatus receivingStatus;
  final PurchasePaymentStatus paymentStatus;

  /// True once receiving has increased inventory. The flag makes receiving
  /// idempotent even if a client retries.
  final bool inventoryApplied;
  final DateTime? receivedAt;
  final DateTime? cancelledAt;
  final String? cancellationReason;

  String get referenceNumber => purchaseNumber;

  int get totalSacks =>
      items.fold(0, (total, item) => total + item.quantitySacks);

  bool get isUnpaid => paymentStatus == PurchasePaymentStatus.unpaid;

  /// Cancelled purchases are excluded from outstanding payment totals.
  double get outstandingAmount =>
      isUnpaid && receivingStatus != PurchaseReceivingStatus.cancelled
      ? totalPurchaseCost
      : 0;

  bool get canReceive =>
      receivingStatus == PurchaseReceivingStatus.pendingReceipt &&
      !inventoryApplied;

  bool get canCancel =>
      receivingStatus == PurchaseReceivingStatus.pendingReceipt &&
      !inventoryApplied;

  PurchaseRecord copyWith({
    PurchasePaymentStatus? paymentStatus,
    PurchaseReceivingStatus? receivingStatus,
    bool? inventoryApplied,
    DateTime? receivedAt,
    DateTime? cancelledAt,
    String? cancellationReason,
  }) => PurchaseRecord(
    id: id,
    purchaseNumber: purchaseNumber,
    purchaseDate: purchaseDate,
    createdAt: createdAt,
    supplierId: supplierId,
    supplierName: supplierName,
    supplierContactPerson: supplierContactPerson,
    supplierPhone: supplierPhone,
    supplierAddress: supplierAddress,
    items: items,
    totalPurchaseCost: totalPurchaseCost,
    receivingStatus: receivingStatus ?? this.receivingStatus,
    paymentStatus: paymentStatus ?? this.paymentStatus,
    inventoryApplied: inventoryApplied ?? this.inventoryApplied,
    receivedAt: receivedAt ?? this.receivedAt,
    cancelledAt: cancelledAt ?? this.cancelledAt,
    cancellationReason: cancellationReason ?? this.cancellationReason,
  );

  factory PurchaseRecord.fromMap(String id, Map<String, dynamic> map) {
    DateTime? optionalDate(Object? value, String field) {
      if (value == null) return null;
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      throw FormatException('Purchase has an invalid $field timestamp.');
    }

    DateTime requiredDate(Object? value, String field) {
      final date = optionalDate(value, field);
      if (date == null) {
        throw FormatException('Purchase has no valid $field timestamp.');
      }
      return date;
    }

    String? optionalString(Object? value) {
      if (value is! String) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    final purchaseNumber = map['purchaseNumber'];
    final supplierId = map['supplierId'];
    final supplierName = map['supplierName'];
    final rawItems = map['items'];
    final total = map['totalPurchaseCost'];
    if (purchaseNumber is! String || purchaseNumber.isEmpty) {
      throw const FormatException('Purchase has no purchase number.');
    }
    if (supplierId is! String || supplierId.isEmpty) {
      throw const FormatException('Purchase has no supplier.');
    }
    if (supplierName is! String || supplierName.isEmpty) {
      throw const FormatException('Purchase has no supplier name.');
    }
    if (rawItems is! Iterable || rawItems.isEmpty) {
      throw const FormatException('Purchase has no items.');
    }
    if (total is! num || !total.isFinite || total < 0) {
      throw const FormatException('Purchase has an invalid total.');
    }

    final items = rawItems.map((rawItem) {
      if (rawItem is! Map<String, dynamic>) {
        throw const FormatException('Purchase contains an invalid item.');
      }
      return PurchaseItem.fromMap(rawItem);
    }).toList();
    final calculatedTotal = items.fold<double>(
      0,
      (accumulated, item) => accumulated + item.subtotal,
    );
    if ((calculatedTotal - total).abs() > 0.000001) {
      throw const FormatException('Purchase total does not match its items.');
    }

    final receivingStatus = PurchaseReceivingStatus.fromStorage(
      map['receivingStatus'],
    );
    if (receivingStatus == null) {
      throw const FormatException('Purchase has an invalid receiving status.');
    }
    final paymentStatus = PurchasePaymentStatus.fromStorage(
      map['paymentStatus'],
    );
    if (paymentStatus == null) {
      throw const FormatException('Purchase has an invalid payment status.');
    }

    final inventoryApplied =
        map['inventoryApplied'] == true ||
        receivingStatus == PurchaseReceivingStatus.received;

    return PurchaseRecord(
      id: id,
      purchaseNumber: purchaseNumber,
      purchaseDate: requiredDate(map['purchaseDate'], 'purchase date'),
      createdAt: requiredDate(map['createdAt'], 'creation'),
      supplierId: supplierId,
      supplierName: supplierName,
      supplierContactPerson: optionalString(map['supplierContactPerson']),
      supplierPhone: optionalString(map['supplierPhone']),
      supplierAddress: optionalString(map['supplierAddress']),
      items: items,
      totalPurchaseCost: total.toDouble(),
      receivingStatus: receivingStatus,
      paymentStatus: paymentStatus,
      inventoryApplied: inventoryApplied,
      receivedAt: optionalDate(map['receivedAt'], 'received'),
      cancelledAt: optionalDate(map['cancelledAt'], 'cancelled'),
      cancellationReason: optionalString(map['cancellationReason']),
    );
  }
}

abstract final class PurchaseCalculator {
  static const double _epsilon = 0.000001;

  static List<PurchaseCartItem> addItem({
    required List<PurchaseCartItem> cart,
    required Product product,
    required SackSize sackSize,
    required int quantitySacks,
    required double purchaseCostPerSack,
  }) {
    if (product.isArchived) {
      throw ArgumentError('This product is no longer active.');
    }
    if (quantitySacks <= 0) {
      throw ArgumentError('Enter a positive number of sacks.');
    }
    if (!purchaseCostPerSack.isFinite || purchaseCostPerSack <= 0) {
      throw ArgumentError('Enter a purchase cost greater than zero.');
    }

    final updated = List<PurchaseCartItem>.of(cart);
    final index = updated.indexWhere(
      (item) =>
          !item.isNewProduct &&
          item.productId == product.id &&
          item.sackSize == sackSize,
    );
    final combined =
        quantitySacks + (index == -1 ? 0 : updated[index].quantitySacks);
    final item = PurchaseCartItem(
      productId: product.id,
      productName: product.name,
      sackSize: sackSize,
      quantitySacks: combined,
      purchaseCostPerSack: purchaseCostPerSack,
    );
    if (index == -1) {
      updated.add(item);
    } else {
      updated[index] = item;
    }
    return List.unmodifiable(updated);
  }

  /// Adds a product that does not exist in Inventory yet.
  ///
  /// A new product is identified by its normalized name plus sack size so the
  /// same name can be purchased in both 25 kg and 50 kg sacks.
  static List<PurchaseCartItem> addNewItem({
    required List<PurchaseCartItem> cart,
    required String productName,
    required SackSize sackSize,
    required int quantitySacks,
    required double purchaseCostPerSack,
  }) {
    final name = productName.trim();
    if (name.isEmpty) {
      throw ArgumentError('Enter the new product name.');
    }
    if (quantitySacks <= 0) {
      throw ArgumentError('Enter a positive number of sacks.');
    }
    if (!purchaseCostPerSack.isFinite || purchaseCostPerSack <= 0) {
      throw ArgumentError('Enter a purchase cost greater than zero.');
    }

    final updated = List<PurchaseCartItem>.of(cart);
    final normalizedName = name.toLowerCase();
    final index = updated.indexWhere(
      (item) =>
          item.isNewProduct &&
          item.productName.trim().toLowerCase() == normalizedName &&
          item.sackSize == sackSize,
    );
    final combined =
        quantitySacks + (index == -1 ? 0 : updated[index].quantitySacks);
    final item = PurchaseCartItem(
      productId: '',
      productName: name,
      sackSize: sackSize,
      quantitySacks: combined,
      purchaseCostPerSack: purchaseCostPerSack,
      isNewProduct: true,
    );
    if (index == -1) {
      updated.add(item);
    } else {
      updated[index] = item;
    }
    return List.unmodifiable(updated);
  }

  static List<PurchaseCartItem> updateQuantity({
    required List<PurchaseCartItem> cart,
    required int index,
    required int quantitySacks,
  }) {
    if (quantitySacks <= 0) {
      throw ArgumentError('Quantity must be at least one sack.');
    }
    final updated = List<PurchaseCartItem>.of(cart);
    updated[index] = updated[index].copyWith(quantitySacks: quantitySacks);
    return List.unmodifiable(updated);
  }

  static List<PurchaseCartItem> updateCost({
    required List<PurchaseCartItem> cart,
    required int index,
    required double purchaseCostPerSack,
  }) {
    if (!purchaseCostPerSack.isFinite || purchaseCostPerSack <= 0) {
      throw ArgumentError('Purchase cost must be greater than zero.');
    }
    final updated = List<PurchaseCartItem>.of(cart);
    updated[index] = updated[index].copyWith(
      purchaseCostPerSack: purchaseCostPerSack,
    );
    return List.unmodifiable(updated);
  }

  static List<PurchaseCartItem> removeAt(
    List<PurchaseCartItem> cart,
    int index,
  ) {
    final updated = List<PurchaseCartItem>.of(cart)..removeAt(index);
    return List.unmodifiable(updated);
  }

  static double total(Iterable<PurchaseCartItem> cart) =>
      cart.fold(0, (total, item) => total + item.subtotal);

  static int totalSacks(Iterable<PurchaseCartItem> cart) =>
      cart.fold(0, (total, item) => total + item.quantitySacks);

  static String itemKey(PurchaseCartItem item) {
    final identity = item.isNewProduct
        ? 'new:${item.productName.trim().toLowerCase()}'
        : item.productId;
    return '${identity}_${item.sackSize.kilograms}';
  }

  static bool isPositiveCost(double? value) =>
      value != null && value.isFinite && value > _epsilon;
}
