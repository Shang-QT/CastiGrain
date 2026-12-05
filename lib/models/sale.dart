import 'package:cloud_firestore/cloud_firestore.dart';

import 'product.dart';

enum SalePaymentMethod { cash, credit }

enum SalePaymentStatus { paid, unpaid }

enum SaleStatus { completed, voided }

class SaleCartItem {
  const SaleCartItem({
    required this.productId,
    required this.productName,
    required this.sackSize,
    required this.quantitySacks,
    required this.pricePerSack,
  });

  final String productId;
  final String productName;
  final SackSize sackSize;
  final int quantitySacks;
  final double pricePerSack;

  double get subtotal => quantitySacks * pricePerSack;

  SaleCartItem copyWith({int? quantitySacks}) => SaleCartItem(
    productId: productId,
    productName: productName,
    sackSize: sackSize,
    quantitySacks: quantitySacks ?? this.quantitySacks,
    pricePerSack: pricePerSack,
  );
}

class SaleCustomer {
  const SaleCustomer({required this.id, required this.name, this.phone});

  final String id;
  final String name;
  final String? phone;

  factory SaleCustomer.fromMap(String id, Map<String, dynamic> map) {
    final fullName = (map['name'] as String?)?.trim();
    final firstName = (map['firstName'] as String?)?.trim() ?? '';
    final lastName = (map['lastName'] as String?)?.trim() ?? '';
    final name = fullName?.isNotEmpty == true
        ? fullName!
        : '$firstName $lastName'.trim();
    return SaleCustomer(
      id: id,
      name: name,
      phone: (map['phone'] as String?)?.trim(),
    );
  }
}

class SaleItem {
  const SaleItem({
    required this.productId,
    required this.productName,
    required this.sackSize,
    required this.quantitySacks,
    required this.pricePerSack,
    required this.subtotal,
  });

  final String productId;
  final String productName;
  final SackSize sackSize;
  final int quantitySacks;
  final double pricePerSack;
  final double subtotal;

  factory SaleItem.fromMap(Map<String, dynamic> map) {
    final productId = map['productId'];
    final productName = map['productName'];
    final sackSize = SackSize.fromKilograms(map['sackSizeKg']);
    final quantity = map['quantitySacks'];
    final price = map['pricePerSack'];
    final subtotal = map['subtotal'];
    if (productId is! String || productId.isEmpty) {
      throw const FormatException('Sale item has no valid product ID.');
    }
    if (productName is! String || productName.isEmpty) {
      throw const FormatException('Sale item has no valid product name.');
    }
    if (sackSize == null) {
      throw const FormatException('Sale item has an unsupported sack size.');
    }
    if (quantity is! int || quantity <= 0) {
      throw const FormatException('Sale item has an invalid sack quantity.');
    }
    if (price is! num || !price.isFinite || price < 0) {
      throw const FormatException('Sale item has an invalid selling price.');
    }
    if (subtotal is! num || !subtotal.isFinite || subtotal < 0) {
      throw const FormatException('Sale item has an invalid subtotal.');
    }
    if ((subtotal - quantity * price).abs() > 0.000001) {
      throw const FormatException('Sale item subtotal does not match.');
    }
    return SaleItem(
      productId: productId,
      productName: productName,
      sackSize: sackSize,
      quantitySacks: quantity,
      pricePerSack: price.toDouble(),
      subtotal: subtotal.toDouble(),
    );
  }
}

class SaleTransaction {
  const SaleTransaction({
    required this.id,
    required this.transactionNumber,
    required this.transactionDate,
    required this.createdAt,
    required this.items,
    required this.grandTotal,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.status,
    this.customerId,
    this.customerName,
    this.customerPhone,
    this.receivableAmount = 0,
    this.voidReason,
  });

  final String id;
  final String transactionNumber;
  final DateTime transactionDate;
  final DateTime createdAt;
  final String? customerId;
  final String? customerName;
  final String? customerPhone;
  final List<SaleItem> items;
  final double grandTotal;
  final SalePaymentMethod paymentMethod;
  final SalePaymentStatus paymentStatus;
  final SaleStatus status;
  final double receivableAmount;
  final String? voidReason;

  int get totalSacks =>
      items.fold(0, (total, item) => total + item.quantitySacks);

  factory SaleTransaction.fromMap(String id, Map<String, dynamic> map) {
    DateTime requiredDate(Object? value, String field) {
      if (value is Timestamp) return value.toDate();
      if (value is DateTime) return value;
      throw FormatException('Sale has no valid $field timestamp.');
    }

    String? optionalString(Object? value, String field) {
      if (value == null) return null;
      if (value is String) return value;
      throw FormatException('Sale has an invalid $field.');
    }

    final transactionNumber = map['transactionNumber'];
    final rawItems = map['items'];
    final total = map['grandTotal'];
    final rawReceivable = map['receivableAmount'];
    if (transactionNumber is! String || transactionNumber.isEmpty) {
      throw const FormatException('Sale has no transaction number.');
    }
    if (rawItems is! Iterable || rawItems.isEmpty) {
      throw const FormatException('Sale has no transaction items.');
    }
    if (total is! num || !total.isFinite || total < 0) {
      throw const FormatException('Sale has an invalid grand total.');
    }
    if (rawReceivable is! num || !rawReceivable.isFinite || rawReceivable < 0) {
      throw const FormatException('Sale has an invalid receivable amount.');
    }

    final items = rawItems.map((rawItem) {
      if (rawItem is! Map<String, dynamic>) {
        throw const FormatException('Sale contains an invalid item record.');
      }
      return SaleItem.fromMap(rawItem);
    }).toList();
    final calculatedTotal = items.fold<double>(
      0,
      (accumulated, item) => accumulated + item.subtotal,
    );
    if ((calculatedTotal - total).abs() > 0.000001) {
      throw const FormatException('Sale total does not match its items.');
    }

    final paymentMethod = switch (map['paymentMethod']) {
      'Cash' => SalePaymentMethod.cash,
      'Credit' => SalePaymentMethod.credit,
      _ => throw const FormatException('Sale has an invalid payment method.'),
    };
    final paymentStatus = switch (map['paymentStatus']) {
      'Paid' => SalePaymentStatus.paid,
      'Unpaid' => SalePaymentStatus.unpaid,
      _ => throw const FormatException('Sale has an invalid payment status.'),
    };
    final status = switch (map['status']) {
      'Completed' => SaleStatus.completed,
      'Voided' => SaleStatus.voided,
      _ => throw const FormatException(
        'Sale has an invalid transaction status.',
      ),
    };
    final expectedReceivable = status == SaleStatus.voided
        ? 0
        : paymentMethod == SalePaymentMethod.credit
        ? total.toDouble()
        : 0;
    if (rawReceivable.toDouble() != expectedReceivable) {
      throw const FormatException('Sale receivable does not match its status.');
    }
    if (status == SaleStatus.completed &&
        paymentStatus !=
            (paymentMethod == SalePaymentMethod.cash
                ? SalePaymentStatus.paid
                : SalePaymentStatus.unpaid)) {
      throw const FormatException('Sale payment details are inconsistent.');
    }

    return SaleTransaction(
      id: id,
      transactionNumber: transactionNumber,
      transactionDate: requiredDate(map['transactionDate'], 'transaction date'),
      createdAt: requiredDate(map['createdAt'], 'creation'),
      customerId: optionalString(map['customerId'], 'customer ID'),
      customerName: optionalString(map['customerName'], 'customer name'),
      customerPhone: optionalString(map['customerPhone'], 'customer phone'),
      items: items,
      grandTotal: total.toDouble(),
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus,
      status: status,
      receivableAmount: rawReceivable.toDouble(),
      voidReason: optionalString(map['voidReason'], 'void reason'),
    );
  }
}

abstract final class SalesCalculator {
  static const double _epsilon = 0.000001;

  static List<SaleCartItem> addItem({
    required List<SaleCartItem> cart,
    required Product product,
    required SackSize sackSize,
    required int quantitySacks,
  }) {
    if (product.isArchived) {
      throw ArgumentError('This product is no longer active.');
    }
    if (!product.supportsSackSize(sackSize)) {
      throw ArgumentError('${sackSize.label} sacks are not supported.');
    }
    if (!hasUsableSackStock(product)) {
      throw ArgumentError(
        'Per-size stock is not fully recorded for ${product.name}. '
        'Update this product in Inventory first.',
      );
    }
    if (quantitySacks <= 0) {
      throw ArgumentError('Enter a positive number of sacks.');
    }
    final price = product.sellingPrice(sackSize);
    if (price == null || !price.isFinite || price < 0) {
      throw ArgumentError('No selling price is set for ${sackSize.label}.');
    }

    final updated = List<SaleCartItem>.of(cart);
    final index = updated.indexWhere(
      (item) => item.productId == product.id && item.sackSize == sackSize,
    );
    final combinedQuantity =
        quantitySacks + (index == -1 ? 0 : updated[index].quantitySacks);
    if (combinedQuantity - product.stockSacksFor(sackSize) > _epsilon) {
      throw ArgumentError(
        'Only ${product.stockSacksFor(sackSize).floor()} '
        '${sackSize.label} sacks are available.',
      );
    }

    final item = SaleCartItem(
      productId: product.id,
      productName: product.name,
      sackSize: sackSize,
      quantitySacks: combinedQuantity,
      pricePerSack: price,
    );
    if (index == -1) {
      updated.add(item);
    } else {
      updated[index] = item;
    }
    return List.unmodifiable(updated);
  }

  static List<SaleCartItem> updateQuantity({
    required List<SaleCartItem> cart,
    required int index,
    required int quantitySacks,
    required Product product,
  }) {
    if (quantitySacks <= 0) {
      throw ArgumentError('Quantity must be at least one sack.');
    }
    if (quantitySacks - product.stockSacksFor(cart[index].sackSize) >
        _epsilon) {
      throw ArgumentError('Quantity exceeds the available stock.');
    }
    final updated = List<SaleCartItem>.of(cart);
    updated[index] = updated[index].copyWith(quantitySacks: quantitySacks);
    return List.unmodifiable(updated);
  }

  static double grandTotal(Iterable<SaleCartItem> cart) =>
      cart.fold(0, (total, item) => total + item.subtotal);

  static int totalSacks(Iterable<SaleCartItem> cart) =>
      cart.fold(0, (total, item) => total + item.quantitySacks);

  static SalePaymentStatus statusFor(SalePaymentMethod method) =>
      method == SalePaymentMethod.cash
      ? SalePaymentStatus.paid
      : SalePaymentStatus.unpaid;

  static bool _hasExplicitSackStock(Product product, SackSize size) =>
      switch (size) {
        SackSize.kg25 => product.stock25KgSacks != null,
        SackSize.kg50 => product.stock50KgSacks != null,
      };

  static bool hasUsableSackStock(Product product) =>
      product.sackSizes.length == 1 ||
      product.sackSizes.every((size) => _hasExplicitSackStock(product, size));
}
