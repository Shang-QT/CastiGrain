import 'package:cloud_firestore/cloud_firestore.dart';

import 'product.dart';

/// Kinds of stock movements retained in the immutable movement ledger.
enum StockMovementType {
  opening('opening', 'Opening Stock'),
  received('received', 'Stock Received'),
  deducted('deducted', 'Stock Deducted'),
  adjustment('adjustment', 'Stock Adjustment'),
  damaged('damaged', 'Damaged / Spoiled');

  const StockMovementType(this.storageValue, this.label);

  final String storageValue;
  final String label;

  static StockMovementType? fromStorage(Object? value) {
    for (final type in values) {
      if (type.storageValue == value) return type;
    }
    return null;
  }

  /// Whether this movement must increase stock. Adjustments may go either
  /// way, so their direction is derived from the signed quantity instead.
  bool get alwaysIncreases =>
      this == StockMovementType.opening || this == StockMovementType.received;

  bool get alwaysDecreases =>
      this == StockMovementType.deducted || this == StockMovementType.damaged;
}

/// An immutable record of a completed stock movement.
///
/// [quantityKg] is the signed stock change: positive increases and negative
/// decreases. [quantitySacks] follows the same sign when the entry was made in
/// sacks, while [sackSize] records which sack size was used.
class StockMovement {
  const StockMovement({
    required this.id,
    required this.productId,
    required this.productName,
    required this.createdAt,
    required this.type,
    required this.quantityKg,
    required this.previousStockKg,
    required this.newStockKg,
    this.quantitySacks,
    this.sackSize,
    this.reason,
    this.referenceType,
    this.referenceId,
    this.unitCostPerKg,
    this.weightedAverageCostPerKg,
  });

  final String id;
  final String productId;
  final String productName;
  final DateTime createdAt;
  final StockMovementType type;

  /// Signed stock change in kilograms.
  final double quantityKg;

  /// Signed original quantity in sacks, when the entry was made in sacks.
  final double? quantitySacks;

  /// The sack size used for this movement, even if the product no longer
  /// supports that size for new entries.
  final SackSize? sackSize;

  final double previousStockKg;
  final double newStockKg;
  final String? reason;
  final String? referenceType;
  final String? referenceId;

  /// Cost snapshot for movements that establish or change average cost.
  final double? unitCostPerKg;

  /// Weighted average cost per kilogram immediately after this movement.
  final double? weightedAverageCostPerKg;

  bool get increasesStock => quantityKg > 0;

  factory StockMovement.fromMap(String id, Map<String, dynamic> map) {
    final rawType =
        StockMovementType.fromStorage(map['type']) ??
        StockMovementType.adjustment;
    final rawSacks = map['quantitySacks'];
    return StockMovement(
      id: id,
      productId: (map['productId'] as String?) ?? '',
      productName: (map['productName'] as String?) ?? '',
      createdAt: _readDateTime(map['createdAt']),
      type: rawType,
      quantityKg: _readDouble(map['quantityKg']),
      quantitySacks: rawSacks == null ? null : _readDouble(rawSacks),
      sackSize: SackSize.fromKilograms(map['sackSizeKg']),
      previousStockKg: _readDouble(map['previousStockKg']),
      newStockKg: _readDouble(map['newStockKg']),
      reason: (map['reason'] as String?)?.trim(),
      referenceType: (map['referenceType'] as String?)?.trim(),
      referenceId: (map['referenceId'] as String?)?.trim(),
      unitCostPerKg: map['unitCostPerKg'] == null
          ? null
          : _readDouble(map['unitCostPerKg']),
      weightedAverageCostPerKg: map['weightedAverageCostPerKg'] == null
          ? null
          : _readDouble(map['weightedAverageCostPerKg']),
    );
  }
}

double _readDouble(Object? value) {
  if (value is num) return value.toDouble();
  return 0;
}

DateTime _readDateTime(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.fromMillisecondsSinceEpoch(0);
}
