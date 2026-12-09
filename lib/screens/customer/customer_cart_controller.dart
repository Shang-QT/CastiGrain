import 'package:flutter/foundation.dart';

import '../../models/customer_order.dart';
import '../../models/product.dart';
import '../../models/sale.dart';

/// Holds the customer's in-progress cart for a single ordering session.
///
/// The controller is created by the product screen and disposed when the
/// customer returns to the welcome screen, so a new customer always starts
/// with an empty cart and a new submission key.
class CustomerCartController extends ChangeNotifier {
  final List<SaleCartItem> _items = [];
  String? _submissionKey;

  List<SaleCartItem> get items => List.unmodifiable(_items);

  bool get isEmpty => _items.isEmpty;

  int get totalSacks => SalesCalculator.totalSacks(_items);

  double get totalAmount => SalesCalculator.grandTotal(_items);

  /// Stable key for this order session. It doubles as the Firestore document
  /// ID, making retries idempotent.
  String get submissionKey =>
      _submissionKey ??= CustomerOrderReference.newSubmissionKey();

  int quantityFor(String productId, SackSize sackSize) => _items
      .where((item) => item.productId == productId && item.sackSize == sackSize)
      .fold<int>(0, (total, item) => total + item.quantitySacks);

  int availableToAdd(Product product, SackSize sackSize) {
    final remaining =
        product.stockSacksFor(sackSize).floor() -
        quantityFor(product.id, sackSize);
    return remaining > 0 ? remaining : 0;
  }

  void addProduct({
    required Product product,
    required SackSize sackSize,
    required int quantitySacks,
  }) {
    final updated = SalesCalculator.addItem(
      cart: _items,
      product: product,
      sackSize: sackSize,
      quantitySacks: quantitySacks,
    );
    _items
      ..clear()
      ..addAll(updated);
    notifyListeners();
  }

  void updateQuantity({
    required int index,
    required int quantitySacks,
    required Product product,
  }) {
    final updated = SalesCalculator.updateQuantity(
      cart: _items,
      index: index,
      quantitySacks: quantitySacks,
      product: product,
    );
    _items
      ..clear()
      ..addAll(updated);
    notifyListeners();
  }

  void removeAt(int index) {
    if (index < 0 || index >= _items.length) return;
    _items.removeAt(index);
    notifyListeners();
  }

  /// Refreshes locked prices/names from the latest Inventory snapshot.
  ///
  /// Returns true when anything changed so the cart screen can ask the
  /// customer to review the new total before submitting.
  bool refreshPrices(Iterable<Product> products) {
    final byId = {for (final product in products) product.id: product};
    var changed = false;
    for (var index = 0; index < _items.length; index++) {
      final item = _items[index];
      final product = byId[item.productId];
      if (product == null) continue;
      final price = product.sellingPrice(item.sackSize);
      if (price == null) continue;
      if (price == item.pricePerSack && product.name == item.productName) {
        continue;
      }
      _items[index] = SaleCartItem(
        productId: item.productId,
        productName: product.name,
        sackSize: item.sackSize,
        quantitySacks: item.quantitySacks,
        pricePerSack: price,
      );
      changed = true;
    }
    if (changed) notifyListeners();
    return changed;
  }

  void reset() {
    _items.clear();
    _submissionKey = null;
    notifyListeners();
  }
}
