import '../models/product.dart';

/// Pure inventory and costing calculations.
///
/// Keeping these functions free of Flutter and Firestore makes the business
/// rules easy to test and safe to reuse from future Sales and Purchases flows.
abstract final class InventoryCalculator {
  static const double _epsilon = 0.000001;

  static double sacksToKilograms(num sacks, SackSize size) {
    if (sacks < 0) {
      throw ArgumentError.value(sacks, 'sacks', 'Sacks cannot be negative.');
    }
    return sacks.toDouble() * size.kilograms;
  }

  /// `(25 kg sacks × 25) + (50 kg sacks × 50)`.
  static double openingStockKilograms({num sacks25Kg = 0, num sacks50Kg = 0}) {
    if (sacks25Kg < 0 || sacks50Kg < 0) {
      throw ArgumentError('Opening sack quantities cannot be negative.');
    }
    return sacksToKilograms(sacks25Kg, SackSize.kg25) +
        sacksToKilograms(sacks50Kg, SackSize.kg50);
  }

  /// Equivalent sack count for a kilogram balance.
  ///
  /// This is always calculated from stock in kilograms and is never stored as
  /// a separate stock figure.
  static double equivalentSacks(double stockKg, SackSize size) {
    if (stockKg < 0) {
      throw ArgumentError.value(
        stockKg,
        'stockKg',
        'Stock cannot be negative.',
      );
    }
    return stockKg / size.kilograms;
  }

  static double inventoryValue(double stockKg, double costPerKg) {
    if (stockKg < 0 || costPerKg < 0) {
      throw ArgumentError('Stock and cost cannot be negative.');
    }
    return stockKg * costPerKg;
  }

  /// Weighted average cost after adding stock at [incomingCostPerKg].
  ///
  /// Opening stock uses this when current stock is zero. Purchases can reuse
  /// the same formula in the future.
  static double weightedAverageCost({
    required double currentStockKg,
    required double currentAverageCostPerKg,
    required double incomingStockKg,
    required double incomingCostPerKg,
  }) {
    if (currentStockKg < 0 ||
        currentAverageCostPerKg < 0 ||
        incomingStockKg < 0 ||
        incomingCostPerKg < 0) {
      throw ArgumentError('Stock and cost cannot be negative.');
    }
    if (incomingStockKg <= _epsilon) return currentAverageCostPerKg;
    final totalStock = currentStockKg + incomingStockKg;
    if (totalStock <= _epsilon) return incomingCostPerKg;
    final totalValue =
        (currentStockKg * currentAverageCostPerKg) +
        (incomingStockKg * incomingCostPerKg);
    return totalValue / totalStock;
  }

  /// Stock status uses the fixed low-stock threshold of 250 kg (10 × 25 kg).
  static ProductStockStatus stockStatus({required double stockKg}) {
    if (stockKg <= _epsilon) return ProductStockStatus.outOfStock;
    if (stockKg <= Product.lowStockThresholdKg) {
      return ProductStockStatus.lowStock;
    }
    return ProductStockStatus.inStock;
  }

  /// Validates a decrease against the current stock balance.
  static String? validateDecrease({
    required double currentStockKg,
    required double decreaseKg,
  }) {
    if (decreaseKg <= _epsilon) {
      return 'Quantity must be greater than zero.';
    }
    if (decreaseKg - currentStockKg > _epsilon) {
      return 'Quantity exceeds the available stock.';
    }
    return null;
  }

  /// Validates that a sack size is available for a *new* stock entry.
  static String? validateSupportedSackSize({
    required SackSize? sackSize,
    required Iterable<SackSize> supported,
  }) {
    if (sackSize == null) return 'Select a sack size.';
    if (!supported.contains(sackSize)) {
      return '${sackSize.label} sacks are not supported for this product.';
    }
    return null;
  }
}

/// Shared text and number validation used by inventory forms.
abstract final class InventoryValidation {
  static String? requiredText(String? value, {required String label}) {
    if ((value?.trim() ?? '').isEmpty) return 'Enter $label.';
    return null;
  }

  /// Parses a non-negative decimal. Empty values are invalid when [required].
  static String? nonNegativeNumber(
    String? value, {
    required String label,
    bool required = true,
    bool allowZero = true,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return required ? 'Enter $label.' : null;
    }
    final parsed = double.tryParse(text);
    if (parsed == null || !parsed.isFinite) {
      return 'Enter a valid number for $label.';
    }
    if (parsed < 0) return '$label cannot be negative.';
    if (!allowZero && parsed <= 0) return '$label must be greater than zero.';
    return null;
  }

  static String? nonNegativeWholeNumber(
    String? value, {
    required String label,
    bool required = true,
  }) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) {
      return required ? 'Enter $label.' : null;
    }
    final parsed = double.tryParse(text);
    if (parsed == null || !parsed.isFinite) {
      return 'Enter a valid number for $label.';
    }
    if (parsed < 0) return '$label cannot be negative.';
    if (parsed != parsed.roundToDouble()) {
      return '$label must be a whole number of sacks.';
    }
    return null;
  }

  static String? positiveWholeNumber(String? value, {required String label}) {
    final error = nonNegativeWholeNumber(value, label: label);
    if (error != null) return error;
    if ((double.tryParse(value?.trim() ?? '') ?? 0) <= 0) {
      return '$label must be greater than zero.';
    }
    return null;
  }

  static String? positiveQuantity(String? value, {required String label}) {
    return nonNegativeNumber(value, label: label, allowZero: false);
  }
}
