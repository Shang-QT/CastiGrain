import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/product.dart';
import '../models/purchase.dart';
import '../models/supplier.dart';
import 'purchase_repository.dart';

/// Firestore-backed purchases.
///
/// Creating a purchase only writes the purchase document. Receiving is a
/// single Firestore transaction that verifies the purchase is still pending,
/// increments the correct per-size sack balances, appends stock movements, and
/// marks the purchase received. That makes receiving atomic and idempotent.
class FirestorePurchaseRepository implements PurchaseRepository {
  FirestorePurchaseRepository({this.firestore});

  static const String purchasesCollection = 'purchases';
  static const String productsCollection = 'products';
  static const String suppliersCollection = 'suppliers';
  static const String movementsCollection = 'stock_movements';
  static const double _epsilon = 0.000001;

  final FirebaseFirestore? firestore;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _purchases =>
      _db.collection(purchasesCollection);

  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection(productsCollection);

  CollectionReference<Map<String, dynamic>> get _suppliers =>
      _db.collection(suppliersCollection);

  CollectionReference<Map<String, dynamic>> get _movements =>
      _db.collection(movementsCollection);

  @override
  Stream<List<PurchaseRecord>> watchPurchases() {
    return _purchases.snapshots().map((snapshot) {
      final purchases = snapshot.docs
          .map((doc) => PurchaseRecord.fromMap(doc.id, doc.data()))
          .toList();
      purchases.sort((a, b) {
        final byDate = b.purchaseDate.compareTo(a.purchaseDate);
        if (byDate != 0) return byDate;
        final byCreated = b.createdAt.compareTo(a.createdAt);
        if (byCreated != 0) return byCreated;
        return b.id.compareTo(a.id);
      });
      return purchases;
    });
  }

  @override
  Future<String> createPurchase({
    required String supplierId,
    required List<PurchaseCartItem> items,
    required PurchasePaymentStatus paymentStatus,
  }) async {
    final cart = _aggregateCart(items);
    if (cart.isEmpty) {
      throw const PurchaseException('Add at least one product to the cart.');
    }
    if (cart.length > 100) {
      throw const PurchaseException(
        'A purchase cannot contain more than 100 cart lines.',
      );
    }

    final purchaseRef = _purchases.doc();
    final supplierRef = _suppliers.doc(supplierId);

    // New products are grouped by normalized name so the same new product can
    // be purchased in both sack sizes without creating two Inventory entries.
    final newProductSizes = <String, Set<SackSize>>{};
    final newProductNames = <String, String>{};
    for (final item in cart.where((item) => item.isNewProduct)) {
      final name = item.productName.trim();
      if (name.isEmpty) {
        throw const PurchaseException('Enter the new product name.');
      }
      final key = name.toLowerCase();
      newProductNames[key] = name;
      newProductSizes.putIfAbsent(key, () => <SackSize>{}).add(item.sackSize);
    }
    final newProductRefs = {
      for (final key in newProductNames.keys) key: _products.doc(),
    };

    final existingProductRefs = {
      for (final item in cart)
        if (!item.isNewProduct) item.productId: _products.doc(item.productId),
    };

    await _db.runTransaction((transaction) async {
      final supplierSnapshot = await transaction.get(supplierRef);
      final supplierData = supplierSnapshot.data();
      if (!supplierSnapshot.exists || supplierData == null) {
        throw const PurchaseException(
          'The selected supplier no longer exists.',
        );
      }
      final supplier = Supplier.fromMap(supplierSnapshot.id, supplierData);
      if (supplier.isArchived) {
        throw const PurchaseException('The selected supplier is archived.');
      }
      if (supplier.name.isEmpty) {
        throw const PurchaseException('The selected supplier has no name.');
      }

      final products = <String, Product>{};
      for (final entry in existingProductRefs.entries) {
        final snapshot = await transaction.get(entry.value);
        final data = snapshot.data();
        if (!snapshot.exists || data == null) {
          throw const PurchaseException('A selected product no longer exists.');
        }
        final product = Product.fromMap(snapshot.id, data);
        if (product.isArchived) {
          throw PurchaseException('${product.name} is archived.');
        }
        products[entry.key] = product;
      }

      // A new product is created with zero stock. The purchase itself still
      // does not change stock; receiving adds the purchased sacks later.
      for (final entry in newProductRefs.entries) {
        final sizes = newProductSizes[entry.key]!.toList()
          ..sort((a, b) => a.kilograms.compareTo(b.kilograms));
        transaction.set(entry.value, {
          'name': newProductNames[entry.key],
          'sackSizes': [for (final size in sizes) size.kilograms],
          'stockKg': 0,
          'weightedAverageCostPerKg': null,
          'sellingPrice25Kg': null,
          'sellingPrice50Kg': null,
          'stock25KgSacks': sizes.contains(SackSize.kg25) ? 0 : null,
          'stock50KgSacks': sizes.contains(SackSize.kg50) ? 0 : null,
          'isArchived': false,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      final storedItems = <Map<String, dynamic>>[];
      var total = 0.0;
      for (final item in cart) {
        final String productId;
        final String productName;
        if (item.isNewProduct) {
          final key = item.productName.trim().toLowerCase();
          productId = newProductRefs[key]!.id;
          productName = newProductNames[key]!;
        } else {
          final product = products[item.productId]!;
          productId = product.id;
          productName = product.name;
        }
        if (!item.purchaseCostPerSack.isFinite ||
            item.purchaseCostPerSack <= _epsilon) {
          throw PurchaseException(
            'Enter a valid purchase cost for $productName.',
          );
        }
        final subtotal = item.quantitySacks * item.purchaseCostPerSack;
        total += subtotal;
        storedItems.add({
          'productId': productId,
          'productName': productName,
          'sackSizeKg': item.sackSize.kilograms,
          'quantitySacks': item.quantitySacks,
          'purchaseCostPerSack': item.purchaseCostPerSack,
          'subtotal': subtotal,
        });
      }

      final now = DateTime.now();
      transaction.set(purchaseRef, {
        'purchaseNumber':
            'PUR-${now.year}${now.month.toString().padLeft(2, '0')}'
            '${now.day.toString().padLeft(2, '0')}-'
            '${purchaseRef.id.substring(0, 6).toUpperCase()}',
        'purchaseDate': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'supplierId': supplier.id,
        'supplierName': supplier.name,
        'supplierContactPerson': supplier.contactPerson,
        'supplierPhone': supplier.phone,
        'supplierAddress': supplier.address,
        'items': storedItems,
        'totalPurchaseCost': total,
        'receivingStatus': PurchaseReceivingStatus.pendingReceipt.label,
        'paymentStatus': paymentStatus.label,
        'inventoryApplied': false,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    return purchaseRef.id;
  }

  @override
  Future<void> receivePurchase(String purchaseId) async {
    final purchaseRef = _purchases.doc(purchaseId);

    await _db.runTransaction((transaction) async {
      final purchaseSnapshot = await transaction.get(purchaseRef);
      final purchaseData = purchaseSnapshot.data();
      if (!purchaseSnapshot.exists || purchaseData == null) {
        throw const PurchaseException('This purchase no longer exists.');
      }
      final receivingStatus = PurchaseReceivingStatus.fromStorage(
        purchaseData['receivingStatus'],
      );
      final inventoryApplied = purchaseData['inventoryApplied'] == true;
      if (receivingStatus == PurchaseReceivingStatus.received ||
          inventoryApplied) {
        throw const PurchaseException(
          'This purchase has already been received. Inventory was not changed.',
        );
      }
      if (receivingStatus != PurchaseReceivingStatus.pendingReceipt) {
        throw const PurchaseException(
          'Only a pending purchase can be marked as received.',
        );
      }

      final rawItems = purchaseData['items'];
      if (rawItems is! Iterable || rawItems.isEmpty) {
        throw const PurchaseException('This purchase has no items to receive.');
      }
      final items = rawItems.map((rawItem) {
        if (rawItem is! Map<String, dynamic>) {
          throw const PurchaseException(
            'This purchase contains an invalid item.',
          );
        }
        return PurchaseItem.fromMap(rawItem);
      }).toList();

      final productRefs = {
        for (final item in items) item.productId: _products.doc(item.productId),
      };
      final productSnapshots =
          <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final entry in productRefs.entries) {
        productSnapshots[entry.key] = await transaction.get(entry.value);
      }

      final products = <String, Product>{};
      for (final entry in productSnapshots.entries) {
        final data = entry.value.data();
        if (!entry.value.exists || data == null) {
          throw const PurchaseException(
            'A product from this purchase no longer exists. Inventory was not changed.',
          );
        }
        products[entry.key] = Product.fromMap(entry.key, data);
      }

      final quantities = <String, Map<SackSize, int>>{};
      for (final item in items) {
        quantities
            .putIfAbsent(item.productId, () => {})
            .update(
              item.sackSize,
              (quantity) => quantity + item.quantitySacks,
              ifAbsent: () => item.quantitySacks,
            );
      }

      // A purchase may contain the same product in both sack sizes and may use
      // a size the product did not previously support. Receiving extends the
      // supported sizes, keeps the kilogram balance aligned, and increases only
      // the matching per-size sack fields.
      for (final entry in quantities.entries) {
        final product = products[entry.key]!;
        final quantity25 = entry.value[SackSize.kg25] ?? 0;
        final quantity50 = entry.value[SackSize.kg50] ?? 0;
        final addedKg =
            quantity25 * SackSize.kg25.kilograms +
            quantity50 * SackSize.kg50.kilograms;
        final nextStockKg = product.stockKg + addedKg;
        if (!nextStockKg.isFinite || nextStockKg < 0) {
          throw PurchaseException(
            'Stock for ${product.name} could not be updated.',
          );
        }

        final supportedSizes = <SackSize>{
          ...product.sackSizes,
          ...entry.value.keys,
        }.toList()..sort((a, b) => a.kilograms.compareTo(b.kilograms));

        final update = <String, dynamic>{
          'stockKg': nextStockKg,
          'sackSizes': [for (final size in supportedSizes) size.kilograms],
          'updatedAt': FieldValue.serverTimestamp(),
        };
        for (final size in supportedSizes) {
          final existing = product.stockSacksFor(size);
          final added = size == SackSize.kg25 ? quantity25 : quantity50;
          final next = existing + added;
          if (size == SackSize.kg25) {
            update['stock25KgSacks'] = next;
          } else {
            update['stock50KgSacks'] = next;
          }
        }
        transaction.update(productRefs[entry.key]!, update);
      }

      final purchaseNumber =
          (purchaseData['purchaseNumber'] as String?)?.trim() ?? 'Purchase';
      var previousStock = {
        for (final product in products.values) product.id: product.stockKg,
      };
      for (final item in items) {
        final product = products[item.productId]!;
        final quantityKg = item.quantitySacks * item.sackSize.kilograms;
        final before = previousStock[product.id] ?? product.stockKg;
        final after = before + quantityKg;
        final movementRef = _movements.doc();
        transaction.set(movementRef, {
          'productId': product.id,
          'productName': product.name,
          'createdAt': FieldValue.serverTimestamp(),
          'type': 'received',
          'quantityKg': quantityKg,
          'quantitySacks': item.quantitySacks,
          'sackSizeKg': item.sackSize.kilograms,
          'previousStockKg': before,
          'newStockKg': after,
          'reason': 'Received against $purchaseNumber',
          'referenceType': 'purchase',
          'referenceId': purchaseId,
          'unitCostPerKg': null,
          'weightedAverageCostPerKg': product.weightedAverageCostPerKg,
        });
        previousStock[product.id] = after;
      }

      transaction.update(purchaseRef, {
        'receivingStatus': PurchaseReceivingStatus.received.label,
        'inventoryApplied': true,
        'receivedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> cancelPurchase({
    required String purchaseId,
    String? reason,
  }) async {
    final purchaseRef = _purchases.doc(purchaseId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(purchaseRef);
      final data = snapshot.data();
      if (!snapshot.exists || data == null) {
        throw const PurchaseException('This purchase no longer exists.');
      }
      final status = PurchaseReceivingStatus.fromStorage(
        data['receivingStatus'],
      );
      if (data['inventoryApplied'] == true ||
          status == PurchaseReceivingStatus.received) {
        throw const PurchaseException(
          'A received purchase cannot be cancelled.',
        );
      }
      if (status == PurchaseReceivingStatus.cancelled) {
        throw const PurchaseException('This purchase is already cancelled.');
      }
      if (status != PurchaseReceivingStatus.pendingReceipt) {
        throw const PurchaseException(
          'Only a pending purchase can be cancelled.',
        );
      }

      final trimmedReason = reason?.trim();
      transaction.update(purchaseRef, {
        'receivingStatus': PurchaseReceivingStatus.cancelled.label,
        'inventoryApplied': false,
        'cancelledAt': FieldValue.serverTimestamp(),
        'cancellationReason': trimmedReason == null || trimmedReason.isEmpty
            ? null
            : trimmedReason,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> updatePaymentStatus({
    required String purchaseId,
    required PurchasePaymentStatus paymentStatus,
  }) async {
    final purchaseRef = _purchases.doc(purchaseId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(purchaseRef);
      if (!snapshot.exists) {
        throw const PurchaseException('This purchase no longer exists.');
      }
      transaction.update(purchaseRef, {
        'paymentStatus': paymentStatus.label,
        'paidAt': paymentStatus == PurchasePaymentStatus.paid
            ? FieldValue.serverTimestamp()
            : null,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  List<PurchaseCartItem> _aggregateCart(List<PurchaseCartItem> items) {
    final aggregated = <String, PurchaseCartItem>{};
    for (final item in items) {
      if (item.quantitySacks <= 0) {
        throw const PurchaseException(
          'Every item must have a positive sack quantity.',
        );
      }
      if (!item.purchaseCostPerSack.isFinite ||
          item.purchaseCostPerSack <= _epsilon) {
        throw PurchaseException(
          'Enter a valid purchase cost for ${item.productName}.',
        );
      }
      final key = PurchaseCalculator.itemKey(item);
      final existing = aggregated[key];
      if (existing == null) {
        aggregated[key] = item;
        continue;
      }
      if ((existing.purchaseCostPerSack - item.purchaseCostPerSack).abs() >
          _epsilon) {
        throw PurchaseException(
          '${item.productName} has two different costs for the same sack size. '
          'Keep one cost per product and sack size.',
        );
      }
      aggregated[key] = existing.copyWith(
        quantitySacks: existing.quantitySacks + item.quantitySacks,
      );
    }
    return aggregated.values.toList(growable: false);
  }
}
