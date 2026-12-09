import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import 'sale.dart';

/// Lifecycle of a store-pickup customer order.
///
/// Only [pending] orders can be confirmed or rejected. Confirming an order
/// deducts its stock immediately; [completed] orders leave the customer-order
/// queue and appear in Sales History.
enum CustomerOrderStatus {
  pending('Pending', 'Pending'),
  confirmed('Confirmed', 'Confirmed'),
  rejected('Rejected', 'Rejected'),
  completed('Completed', 'Completed');

  const CustomerOrderStatus(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static CustomerOrderStatus fromStorage(Object? value) {
    // Older records may still use the removed "Preparing" phase. Treat them as
    // confirmed so existing data keeps loading.
    if (value == 'Preparing') return CustomerOrderStatus.confirmed;
    for (final status in values) {
      if (status.storageValue == value) return status;
    }
    throw const FormatException('Customer order has an invalid status.');
  }
}

/// A submitted customer order.
///
/// Product names, sack sizes, quantities, and prices are snapshots taken when
/// the customer submitted the order. Admin never edits these fields; the order
/// is only confirmed, rejected, or fulfilled into a sale.
class CustomerOrder {
  const CustomerOrder({
    required this.id,
    required this.reference,
    required this.createdAt,
    required this.items,
    required this.totalAmount,
    required this.status,
    this.createdBy,
    this.confirmedAt,
    this.rejectedAt,
    this.rejectionReason,
    this.completedAt,
    this.saleId,
    this.stockDeducted = false,
  });

  final String id;
  final String reference;
  final DateTime createdAt;
  final String? createdBy;
  final List<SaleItem> items;
  final double totalAmount;
  final CustomerOrderStatus status;
  final DateTime? confirmedAt;
  final DateTime? rejectedAt;
  final String? rejectionReason;
  final DateTime? completedAt;
  final String? saleId;

  /// True once physical stock has been deducted for this order.
  ///
  /// Orders confirmed before stock deduction moved to confirmation may not have
  /// this field; [completeOrder] deducts their stock before recording the sale.
  final bool stockDeducted;

  int get totalSacks =>
      items.fold(0, (total, item) => total + item.quantitySacks);

  bool get isPending => status == CustomerOrderStatus.pending;

  bool get isConfirmed => status == CustomerOrderStatus.confirmed;

  /// Confirmed orders have already had their stock deducted and can be
  /// completed into a sale.
  bool get isReadyForSale => isConfirmed;

  bool get isRejected => status == CustomerOrderStatus.rejected;

  bool get isCompleted => status == CustomerOrderStatus.completed;

  CustomerOrder copyWith({
    CustomerOrderStatus? status,
    DateTime? confirmedAt,
    DateTime? rejectedAt,
    String? rejectionReason,
    DateTime? completedAt,
    String? saleId,
    bool? stockDeducted,
  }) {
    return CustomerOrder(
      id: id,
      reference: reference,
      createdAt: createdAt,
      createdBy: createdBy,
      items: items,
      totalAmount: totalAmount,
      status: status ?? this.status,
      confirmedAt: confirmedAt ?? this.confirmedAt,
      rejectedAt: rejectedAt ?? this.rejectedAt,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      completedAt: completedAt ?? this.completedAt,
      saleId: saleId ?? this.saleId,
      stockDeducted: stockDeducted ?? this.stockDeducted,
    );
  }

  factory CustomerOrder.fromMap(String id, Map<String, dynamic> map) {
    final reference = map['reference'];
    final rawItems = map['items'];
    final rawTotal = map['totalAmount'];
    if (reference is! String || reference.trim().isEmpty) {
      throw const FormatException('Customer order has no reference.');
    }
    if (rawItems is! Iterable || rawItems.isEmpty) {
      throw const FormatException('Customer order has no items.');
    }
    if (rawTotal is! num || !rawTotal.isFinite || rawTotal < 0) {
      throw const FormatException('Customer order has an invalid total.');
    }
    final items = rawItems.map((rawItem) {
      if (rawItem is! Map<String, dynamic>) {
        throw const FormatException('Customer order contains an invalid item.');
      }
      return SaleItem.fromMap(rawItem);
    }).toList();
    final calculatedTotal = items.fold<double>(
      0,
      (accumulated, item) => accumulated + item.subtotal,
    );
    if ((calculatedTotal - rawTotal).abs() > 0.000001) {
      throw const FormatException(
        'Customer order total does not match its items.',
      );
    }

    return CustomerOrder(
      id: id,
      reference: reference.trim(),
      createdAt: _requiredDate(map['createdAt'], 'creation'),
      createdBy: _optionalString(map['createdBy']),
      items: items,
      totalAmount: rawTotal.toDouble(),
      status: CustomerOrderStatus.fromStorage(map['status']),
      confirmedAt: _optionalDate(map['confirmedAt']),
      rejectedAt: _optionalDate(map['rejectedAt']),
      rejectionReason: _optionalString(map['rejectionReason']),
      completedAt: _optionalDate(map['completedAt']),
      saleId: _optionalString(map['saleId']),
      stockDeducted: map['stockDeducted'] == true,
    );
  }
}

/// Generates idempotent submission keys and their customer-facing references.
///
/// The submission key doubles as the Firestore document ID. Re-submitting the
/// same key returns the original order instead of creating a duplicate.
abstract final class CustomerOrderReference {
  static const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static String newSubmissionKey({DateTime? now, Random? random}) {
    final date = (now ?? DateTime.now()).toLocal();
    final generator = random ?? Random.secure();
    final code = List.generate(
      7,
      (_) => _alphabet[generator.nextInt(_alphabet.length)],
    ).join();
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}$month$day-$code';
  }

  static String forSubmissionKey(String submissionKey) =>
      'ORD-${submissionKey.toUpperCase()}';
}

DateTime _requiredDate(Object? value, String field) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  throw FormatException('Customer order has no valid $field timestamp.');
}

DateTime? _optionalDate(Object? value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  throw const FormatException('Customer order has an invalid timestamp.');
}

String? _optionalString(Object? value) {
  if (value == null) return null;
  if (value is String) return value;
  throw const FormatException('Customer order has an invalid text field.');
}
