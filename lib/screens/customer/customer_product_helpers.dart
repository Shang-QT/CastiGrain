import '../../models/product.dart';
import '../../models/sale.dart';

/// Whether a size can be offered to customers at all.
///
/// Prices always come from Inventory, and multi-size products must have an
/// explicit per-size stock balance before they are orderable.
bool customerCanSellSackSize(Product product, SackSize sackSize) {
  if (!product.supportsSackSize(sackSize)) return false;
  if (!SalesCalculator.hasUsableSackStock(product)) return false;
  final price = product.sellingPrice(sackSize);
  if (price == null || !price.isFinite || price < 0) return false;
  return product.stockSacksFor(sackSize) > 0.000001;
}
