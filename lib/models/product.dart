import 'package:cloud_firestore/cloud_firestore.dart';

/// The two sack sizes CastiGrain supports.
///
/// Kilograms remain the single source of truth for stock. A [SackSize] is
/// only used to convert sack entries to kilograms and to calculate equivalent
/// sack counts for display.
enum SackSize {
  kg25(25),
  kg50(50);

  const SackSize(this.kilograms);

  final int kilograms;

  String get label => '$kilograms kg';

  static SackSize? fromKilograms(Object? value) {
    if (value is num) {
      for (final size in values) {
        if (size.kilograms == value) return size;
      }
    }
    return null;
  }
}

/// The stock status of a product at its current kilogram balance.
enum ProductStockStatus { inStock, lowStock, outOfStock }

/// A milled rice product.
///
/// Only fields relevant to inventory are stored. Quality attributes such as
/// grade, moisture, or milling degree are intentionally out of scope.
class Product {
  const Product({
    required this.id,
    required this.name,
    required this.sackSizes,
    required this.stockKg,
    required this.isArchived,
    required this.createdAt,
    required this.updatedAt,
    this.weightedAverageCostPerKg,
    this.sellingPrice25Kg,
    this.sellingPrice50Kg,
    this.stock25KgSacks,
    this.stock50KgSacks,
  });

  /// A product is low on stock when any supported sack size has 10 sacks or
  /// fewer remaining.
  static const double lowStockThresholdSacks = 10;

  /// Fallback threshold for legacy products without configured sack sizes.
  static const double lowStockThresholdKg = 250;

  final String id;
  final String name;

  /// Sack sizes available for *new* stock entries. Historical movements keep
  /// the sack size that was actually used even after it is removed here.
  final List<SackSize> sackSizes;

  /// Current stock in kilograms. This is the single source of truth.
  final double stockKg;

  /// Weighted average cost is established by future purchase/costing records.
  /// It is intentionally null for products created without costing data.
  final double? weightedAverageCostPerKg;

  /// Fixed, independent selling prices per sack. A price is null when the
  /// corresponding sack size is not supported.
  final double? sellingPrice25Kg;
  final double? sellingPrice50Kg;

  /// Sack-level stock for each size.
  ///
  /// Inventory still keeps [stockKg] as the total balance. These fields split
  /// that balance by sack size so a sale can deduct only the size that was
  /// actually sold. They are null for legacy products that were created before
  /// per-size tracking existed; [stockSacksFor] then derives a best-effort
  /// split from [stockKg].
  final double? stock25KgSacks;
  final double? stock50KgSacks;

  final bool isArchived;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool supportsSackSize(SackSize size) => sackSizes.contains(size);

  /// The sack size used to express stock as a sack count in the UI.
  ///
  /// Products that support both sizes use their smallest size (25 kg). This
  /// keeps the count aligned with the fixed 250 kg low-stock threshold, which
  /// is defined as 10 × 25 kg sacks.
  SackSize? get stockCountSackSize =>
      sackSizes.isEmpty ? null : sackSizes.first;

  /// Current stock expressed in sacks of [stockCountSackSize].
  double get stockSacks {
    final size = stockCountSackSize;
    if (size == null) return 0;
    return stockKg / size.kilograms;
  }

  double equivalentSacks(SackSize size) => stockKg / size.kilograms;

  /// Stock available for a single sack size.
  ///
  /// When the split has been recorded explicitly it is used directly. Legacy
  /// documents without a split fall back to the kilogram balance: a
  /// single-size product owns the whole balance, while a multi-size product is
  /// divided evenly by weight so the fallback never double-counts stock.
  double stockSacksFor(SackSize size) {
    final explicit = switch (size) {
      SackSize.kg25 => stock25KgSacks,
      SackSize.kg50 => stock50KgSacks,
    };
    if (explicit != null) return explicit < 0 ? 0 : explicit;
    if (!supportsSackSize(size)) return 0;
    if (sackSizes.length <= 1) return stockKg / size.kilograms;
    return (stockKg / sackSizes.length) / size.kilograms;
  }

  bool isLowStockFor(SackSize size) =>
      stockSacksFor(size) <= lowStockThresholdSacks;

  bool isOutOfStockFor(SackSize size) => stockSacksFor(size) <= 0.000001;

  double? sellingPrice(SackSize size) => switch (size) {
    SackSize.kg25 => sellingPrice25Kg,
    SackSize.kg50 => sellingPrice50Kg,
  };

  /// Null when no average cost has been established yet.
  double? get totalInventoryValue {
    final cost = weightedAverageCostPerKg;
    if (cost == null) return null;
    return stockKg * cost;
  }

  /// Selling value of the available stock, using its displayed sack size.
  ///
  /// Products with multiple supported sizes use [stockCountSackSize], which is
  /// the smallest supported size. A value is unavailable until that size has a
  /// selling price.
  double? get sellingInventoryValue {
    final size = stockCountSackSize;
    if (size == null) return null;
    final price = sellingPrice(size);
    if (price == null) return null;
    return stockSacks * price;
  }

  ProductStockStatus get stockStatus {
    if (stockKg <= 0.000001) return ProductStockStatus.outOfStock;
    if (sackSizes.isEmpty) {
      return stockKg <= lowStockThresholdKg
          ? ProductStockStatus.lowStock
          : ProductStockStatus.inStock;
    }
    if (sackSizes.any(isLowStockFor)) return ProductStockStatus.lowStock;
    return ProductStockStatus.inStock;
  }

  Product copyWith({
    String? name,
    List<SackSize>? sackSizes,
    double? stockKg,
    double? weightedAverageCostPerKg,
    double? sellingPrice25Kg,
    double? sellingPrice50Kg,
    double? stock25KgSacks,
    double? stock50KgSacks,
    bool clearSellingPrice25Kg = false,
    bool clearSellingPrice50Kg = false,
    bool clearStock25KgSacks = false,
    bool clearStock50KgSacks = false,
    bool? isArchived,
    DateTime? updatedAt,
  }) {
    return Product(
      id: id,
      name: name ?? this.name,
      sackSizes: sackSizes ?? this.sackSizes,
      stockKg: stockKg ?? this.stockKg,
      weightedAverageCostPerKg:
          weightedAverageCostPerKg ?? this.weightedAverageCostPerKg,
      sellingPrice25Kg: clearSellingPrice25Kg
          ? null
          : (sellingPrice25Kg ?? this.sellingPrice25Kg),
      sellingPrice50Kg: clearSellingPrice50Kg
          ? null
          : (sellingPrice50Kg ?? this.sellingPrice50Kg),
      stock25KgSacks: clearStock25KgSacks
          ? null
          : (stock25KgSacks ?? this.stock25KgSacks),
      stock50KgSacks: clearStock50KgSacks
          ? null
          : (stock50KgSacks ?? this.stock50KgSacks),
      isArchived: isArchived ?? this.isArchived,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory Product.fromMap(String id, Map<String, dynamic> map) {
    final rawSackSizes = map['sackSizes'];
    final sackSizes = <SackSize>{};
    if (rawSackSizes is Iterable) {
      for (final raw in rawSackSizes) {
        final size = SackSize.fromKilograms(raw);
        if (size != null) sackSizes.add(size);
      }
    }
    final sortedSackSizes = sackSizes.toList()
      ..sort((a, b) => a.kilograms.compareTo(b.kilograms));

    return Product(
      id: id,
      name: (map['name'] as String?)?.trim() ?? '',
      sackSizes: sortedSackSizes,
      stockKg: _readDouble(map['stockKg']),
      weightedAverageCostPerKg: _readNullableDouble(
        map['weightedAverageCostPerKg'],
      ),
      sellingPrice25Kg: _readNullableDouble(map['sellingPrice25Kg']),
      sellingPrice50Kg: _readNullableDouble(map['sellingPrice50Kg']),
      stock25KgSacks: _readNullableDouble(map['stock25KgSacks']),
      stock50KgSacks: _readNullableDouble(map['stock50KgSacks']),
      isArchived: map['isArchived'] == true,
      createdAt: _readDateTime(map['createdAt']),
      updatedAt: _readDateTime(map['updatedAt']),
    );
  }
}

/// Values submitted when creating a product.
///
/// Opening stock is entered in sacks, but the produced [openingStockKg] is the
/// only quantity persisted as stock.
class ProductDraft {
  const ProductDraft({
    required this.name,
    required this.sackSizes,
    required this.opening25KgSacks,
    required this.opening50KgSacks,
    this.sellingPrice25Kg,
    this.sellingPrice50Kg,
  });

  final String name;
  final List<SackSize> sackSizes;
  final double opening25KgSacks;
  final double opening50KgSacks;
  final double? sellingPrice25Kg;
  final double? sellingPrice50Kg;

  double get openingStockKg {
    var total = 0.0;
    if (sackSizes.contains(SackSize.kg25)) {
      total += opening25KgSacks * SackSize.kg25.kilograms;
    }
    if (sackSizes.contains(SackSize.kg50)) {
      total += opening50KgSacks * SackSize.kg50.kilograms;
    }
    return total;
  }
}

double _readDouble(Object? value) {
  if (value is num) return value.toDouble();
  return 0;
}

double? _readNullableDouble(Object? value) {
  if (value is num) return value.toDouble();
  return null;
}

DateTime _readDateTime(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.fromMillisecondsSinceEpoch(0);
}
