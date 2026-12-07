import 'dart:async';

import 'package:castigrain/models/product.dart';
import 'package:castigrain/models/purchase.dart';
import 'package:castigrain/models/stock_movement.dart';
import 'package:castigrain/services/purchase_repository.dart';

import 'fake_inventory_repository.dart';
import 'fake_supplier_repository.dart';

class FakePurchaseRepository implements PurchaseRepository {
  FakePurchaseRepository({required this.inventory, required this.suppliers});

  final FakeInventoryRepository inventory;
  final FakeSupplierRepository suppliers;
  final List<PurchaseRecord> _purchases = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _id = 0;

  @override
  Stream<List<PurchaseRecord>> watchPurchases() async* {
    yield List.unmodifiable(_purchases);
    await for (final _ in _changes.stream) {
      yield List.unmodifiable(_purchases);
    }
  }

  List<PurchaseRecord> get purchases => List.unmodifiable(_purchases);

  @override
  Future<String> createPurchase({
    required String supplierId,
    required List<PurchaseCartItem> items,
    required PurchasePaymentStatus paymentStatus,
  }) async {
    if (items.isEmpty) {
      throw const PurchaseException('Add at least one product to the cart.');
    }
    final supplier = suppliers.findSupplier(supplierId);
    if (supplier == null) {
      throw const PurchaseException('The selected supplier no longer exists.');
    }
    if (supplier.isArchived) {
      throw const PurchaseException('The selected supplier is archived.');
    }
    final now = DateTime.now();
    final id = 'purchase-${++_id}';

    for (final item in items) {
      if (item.quantitySacks <= 0 || item.purchaseCostPerSack <= 0) {
        throw const PurchaseException(
          'Every item must have a valid quantity and cost.',
        );
      }
    }

    // Create any brand-new products with zero stock, grouping by name so the
    // same new product can be bought in both sack sizes.
    final newProductSizes = <String, Set<SackSize>>{};
    final newProductNames = <String, String>{};
    for (final item in items.where((item) => item.isNewProduct)) {
      final name = item.productName.trim();
      if (name.isEmpty) {
        throw const PurchaseException('Enter the new product name.');
      }
      final key = name.toLowerCase();
      newProductNames[key] = name;
      newProductSizes.putIfAbsent(key, () => <SackSize>{}).add(item.sackSize);
    }
    final newProductIds = <String, String>{};
    for (final entry in newProductSizes.entries) {
      final product = inventory.createPurchaseProduct(
        name: newProductNames[entry.key]!,
        sackSizes: entry.value,
      );
      newProductIds[entry.key] = product.id;
    }

    final storedItems = <PurchaseItem>[];
    var total = 0.0;
    for (final item in items) {
      if (item.quantitySacks <= 0 || item.purchaseCostPerSack <= 0) {
        throw const PurchaseException(
          'Every item must have a valid quantity and cost.',
        );
      }
      final isNew = item.isNewProduct;
      final key = item.productName.trim().toLowerCase();
      final productId = isNew ? newProductIds[key]! : item.productId;
      final productName = isNew ? newProductNames[key]! : item.productName;
      final subtotal = item.quantitySacks * item.purchaseCostPerSack;
      total += subtotal;
      storedItems.add(
        PurchaseItem(
          productId: productId,
          productName: productName,
          sackSize: item.sackSize,
          quantitySacks: item.quantitySacks,
          purchaseCostPerSack: item.purchaseCostPerSack,
          subtotal: subtotal,
        ),
      );
    }
    _purchases.add(
      PurchaseRecord(
        id: id,
        purchaseNumber: 'PUR-$id',
        purchaseDate: now,
        createdAt: now,
        supplierId: supplier.id,
        supplierName: supplier.name,
        supplierContactPerson: supplier.contactPerson,
        supplierPhone: supplier.phone,
        supplierAddress: supplier.address,
        items: List.unmodifiable(storedItems),
        totalPurchaseCost: total,
        receivingStatus: PurchaseReceivingStatus.pendingReceipt,
        paymentStatus: paymentStatus,
        inventoryApplied: false,
      ),
    );
    _notify();
    return id;
  }

  @override
  Future<void> receivePurchase(String purchaseId) async {
    final index = _findIndex(purchaseId);
    final purchase = _purchases[index];
    if (purchase.receivingStatus == PurchaseReceivingStatus.received ||
        purchase.inventoryApplied) {
      throw const PurchaseException(
        'This purchase has already been received. Inventory was not changed.',
      );
    }
    if (!purchase.canReceive) {
      throw const PurchaseException(
        'Only a pending purchase can be marked as received.',
      );
    }

    final sizesByProduct = <String, Set<SackSize>>{};
    for (final item in purchase.items) {
      sizesByProduct
          .putIfAbsent(item.productId, () => <SackSize>{})
          .add(item.sackSize);
    }
    for (final entry in sizesByProduct.entries) {
      inventory.ensureSackSizes(entry.key, entry.value);
    }

    for (final item in purchase.items) {
      await inventory.recordStockMovement(
        productId: item.productId,
        type: StockMovementType.received,
        quantityKg: (item.quantitySacks * item.sackSize.kilograms).toDouble(),
        quantitySacks: item.quantitySacks.toDouble(),
        sackSize: item.sackSize,
        reason: 'Received against ${purchase.purchaseNumber}',
        referenceType: 'purchase',
        referenceId: purchase.id,
      );
    }

    _purchases[index] = purchase.copyWith(
      receivingStatus: PurchaseReceivingStatus.received,
      inventoryApplied: true,
      receivedAt: DateTime.now(),
    );
    _notify();
  }

  @override
  Future<void> cancelPurchase({
    required String purchaseId,
    String? reason,
  }) async {
    final index = _findIndex(purchaseId);
    final purchase = _purchases[index];
    if (purchase.inventoryApplied ||
        purchase.receivingStatus == PurchaseReceivingStatus.received) {
      throw const PurchaseException('A received purchase cannot be cancelled.');
    }
    if (purchase.receivingStatus == PurchaseReceivingStatus.cancelled) {
      throw const PurchaseException('This purchase is already cancelled.');
    }
    if (!purchase.canCancel) {
      throw const PurchaseException(
        'Only a pending purchase can be cancelled.',
      );
    }
    _purchases[index] = purchase.copyWith(
      receivingStatus: PurchaseReceivingStatus.cancelled,
      inventoryApplied: false,
      cancelledAt: DateTime.now(),
      cancellationReason: (reason?.trim().isEmpty ?? true)
          ? null
          : reason!.trim(),
    );
    _notify();
  }

  @override
  Future<void> updatePaymentStatus({
    required String purchaseId,
    required PurchasePaymentStatus paymentStatus,
  }) async {
    final index = _findIndex(purchaseId);
    _purchases[index] = _purchases[index].copyWith(
      paymentStatus: paymentStatus,
    );
    _notify();
  }

  int _findIndex(String purchaseId) {
    final index = _purchases.indexWhere(
      (purchase) => purchase.id == purchaseId,
    );
    if (index == -1) throw const PurchaseException('Purchase not found.');
    return index;
  }

  void _notify() {
    if (!_changes.isClosed) _changes.add(null);
  }
}
