import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/product.dart';
import '../models/sale.dart';
import 'sales_repository.dart';

class FirestoreSalesRepository implements SalesRepository {
  FirestoreSalesRepository({this.firestore});

  static const String salesCollection = 'sales';
  static const String customersCollection = 'customers';
  static const String productsCollection = 'products';

  final FirebaseFirestore? firestore;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _sales =>
      _db.collection(salesCollection);

  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection(productsCollection);

  @override
  Stream<List<SaleTransaction>> watchSales() {
    return _sales.snapshots().map((snapshot) {
      final sales = snapshot.docs
          .map((doc) => SaleTransaction.fromMap(doc.id, doc.data()))
          .toList();
      sales.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
      return sales;
    });
  }

  @override
  Stream<List<SaleCustomer>> watchCustomers() {
    return _db.collection(customersCollection).snapshots().map((snapshot) {
      final customers =
          snapshot.docs
              .where((doc) => doc.data()['isArchived'] != true)
              .map((doc) => SaleCustomer.fromMap(doc.id, doc.data()))
              .where((customer) => customer.name.isNotEmpty)
              .toList()
            ..sort(
              (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
            );
      return customers;
    });
  }

  @override
  Future<String> completeSale({
    required List<SaleCartItem> items,
    required SalePaymentMethod paymentMethod,
    SaleCustomer? customer,
  }) async {
    if (items.isEmpty) throw const SalesException('Add an item to the cart.');
    if (items.length > 100) {
      throw const SalesException(
        'A sale cannot contain more than 100 cart lines.',
      );
    }

    final aggregated = <(String, SackSize), int>{};
    for (final item in items) {
      if (item.quantitySacks <= 0) {
        throw const SalesException('Every item must have a positive quantity.');
      }
      final key = (item.productId, item.sackSize);
      aggregated.update(
        key,
        (quantity) => quantity + item.quantitySacks,
        ifAbsent: () => item.quantitySacks,
      );
    }
    final cart = aggregated.entries.map((entry) {
      final original = items.firstWhere(
        (item) =>
            item.productId == entry.key.$1 && item.sackSize == entry.key.$2,
      );
      return original.copyWith(quantitySacks: entry.value);
    }).toList();

    final saleRef = _sales.doc();
    final productRefs = {
      for (final item in cart) item.productId: _products.doc(item.productId),
    };
    final customerRef = customer == null
        ? null
        : _db.collection(customersCollection).doc(customer.id);

    await _db.runTransaction((transaction) async {
      final productSnapshots =
          <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final entry in productRefs.entries) {
        productSnapshots[entry.key] = await transaction.get(entry.value);
      }
      DocumentSnapshot<Map<String, dynamic>>? customerSnapshot;
      if (customerRef != null) {
        customerSnapshot = await transaction.get(customerRef);
      }

      final saleItems = <Map<String, dynamic>>[];
      final quantitiesByProduct = <String, Map<SackSize, int>>{};
      var grandTotal = 0.0;
      for (final item in cart) {
        final snapshot = productSnapshots[item.productId]!;
        final data = snapshot.data();
        if (!snapshot.exists || data == null) {
          throw const SalesException('A selected product no longer exists.');
        }
        final product = Product.fromMap(snapshot.id, data);
        if (product.isArchived) {
          throw SalesException('${product.name} is archived.');
        }
        if (!product.supportsSackSize(item.sackSize)) {
          throw SalesException(
            '${item.sackSize.label} sacks are no longer supported for ${product.name}.',
          );
        }
        if (!SalesCalculator.hasUsableSackStock(product)) {
          throw SalesException(
            'Per-size stock is not fully recorded for ${product.name}. '
            'Update this product in Inventory first.',
          );
        }
        final price = product.sellingPrice(item.sackSize);
        if (price == null || !price.isFinite || price < 0) {
          throw SalesException(
            'No selling price is set for ${item.sackSize.label} ${product.name}.',
          );
        }
        if (item.pricePerSack != price || item.productName != product.name) {
          throw SalesException(
            'Inventory details for ${product.name} changed. Remove and add '
            'this cart item again before checkout.',
          );
        }
        final available = product.stockSacksFor(item.sackSize);
        if (item.quantitySacks > available) {
          throw SalesException(
            'Only ${available.floor()} ${item.sackSize.label} sacks of '
            '${product.name} are available.',
          );
        }

        quantitiesByProduct
            .putIfAbsent(item.productId, () => {})
            .update(
              item.sackSize,
              (quantity) => quantity + item.quantitySacks,
              ifAbsent: () => item.quantitySacks,
            );

        final subtotal = item.quantitySacks * price;
        grandTotal += subtotal;
        saleItems.add({
          'productId': product.id,
          'productName': product.name,
          'sackSizeKg': item.sackSize.kilograms,
          'quantitySacks': item.quantitySacks,
          'pricePerSack': price,
          'subtotal': subtotal,
        });
      }

      SaleCustomer? customerSnapshotValue;
      if (customerSnapshot != null) {
        final data = customerSnapshot.data();
        if (!customerSnapshot.exists || data == null) {
          throw const SalesException('The selected customer no longer exists.');
        }
        customerSnapshotValue = SaleCustomer.fromMap(customerSnapshot.id, data);
        if (customerSnapshotValue.name.isEmpty) {
          throw const SalesException('The selected customer has no name.');
        }
      }

      for (final entry in quantitiesByProduct.entries) {
        final product = Product.fromMap(
          entry.key,
          productSnapshots[entry.key]!.data()!,
        );
        final quantity25 = entry.value[SackSize.kg25] ?? 0;
        final quantity50 = entry.value[SackSize.kg50] ?? 0;
        final nextStockKg =
            product.stockKg -
            quantity25 * SackSize.kg25.kilograms -
            quantity50 * SackSize.kg50.kilograms;
        if (!nextStockKg.isFinite || nextStockKg < -0.000001) {
          throw SalesException(
            'Total stock for ${product.name} is inconsistent with its '
            'per-size sack balances. Correct Inventory before checkout.',
          );
        }
        final stockUpdate = <String, dynamic>{
          'stockKg': nextStockKg < 0 ? 0.0 : nextStockKg,
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (product.supportsSackSize(SackSize.kg25)) {
          stockUpdate['stock25KgSacks'] =
              product.stockSacksFor(SackSize.kg25) - quantity25;
        }
        if (product.supportsSackSize(SackSize.kg50)) {
          stockUpdate['stock50KgSacks'] =
              product.stockSacksFor(SackSize.kg50) - quantity50;
        }
        transaction.update(productRefs[entry.key]!, stockUpdate);
      }

      final now = DateTime.now();
      final transactionNumber =
          'SAL-${now.year}${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}-'
          '${saleRef.id.substring(0, 6).toUpperCase()}';
      final isCredit = paymentMethod == SalePaymentMethod.credit;
      transaction.set(saleRef, {
        'transactionNumber': transactionNumber,
        'transactionDate': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
        'customerId': customerSnapshotValue?.id,
        'customerName': customerSnapshotValue?.name,
        'customerPhone': customerSnapshotValue?.phone,
        'items': saleItems,
        'grandTotal': grandTotal,
        'paymentMethod': isCredit ? 'Credit' : 'Cash',
        'paymentStatus': isCredit ? 'Unpaid' : 'Paid',
        'receivableAmount': isCredit ? grandTotal : 0,
        'financialEffectsReversed': false,
        'status': 'Completed',
      });
    });

    return saleRef.id;
  }

  @override
  Future<void> voidSale({
    required String saleId,
    required String reason,
  }) async {
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw const SalesException('A reason is required to void a sale.');
    }
    final saleRef = _sales.doc(saleId);

    await _db.runTransaction((transaction) async {
      final saleSnapshot = await transaction.get(saleRef);
      final saleData = saleSnapshot.data();
      if (!saleSnapshot.exists || saleData == null) {
        throw const SalesException('This sale no longer exists.');
      }
      if (saleData['status'] != 'Completed') {
        throw const SalesException('This sale has already been voided.');
      }

      final saleItems = (saleData['items'] as Iterable? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(SaleItem.fromMap)
          .toList();
      final products = <String, Product>{};
      final references = <String, DocumentReference<Map<String, dynamic>>>{};
      for (final item in saleItems) {
        references[item.productId] = _products.doc(item.productId);
      }

      final snapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final entry in references.entries) {
        snapshots[entry.key] = await transaction.get(entry.value);
      }
      for (final entry in snapshots.entries) {
        final data = entry.value.data();
        if (!entry.value.exists || data == null) {
          throw const SalesException(
            'A product from this sale no longer exists; inventory was not restored.',
          );
        }
        products[entry.key] = Product.fromMap(entry.key, data);
      }

      final updates = <String, Map<String, dynamic>>{};
      for (final item in saleItems) {
        final product = products[item.productId]!;
        final update = updates.putIfAbsent(item.productId, () {
          final values = <String, dynamic>{
            'stockKg': product.stockKg,
            'updatedAt': FieldValue.serverTimestamp(),
          };
          if (product.supportsSackSize(SackSize.kg25) ||
              product.stock25KgSacks != null) {
            values['stock25KgSacks'] = product.stockSacksFor(SackSize.kg25);
          }
          if (product.supportsSackSize(SackSize.kg50) ||
              product.stock50KgSacks != null) {
            values['stock50KgSacks'] = product.stockSacksFor(SackSize.kg50);
          }
          return values;
        });
        update['stockKg'] =
            (update['stockKg'] as num).toDouble() +
            item.sackSize.kilograms * item.quantitySacks;
        final field = item.sackSize == SackSize.kg25
            ? 'stock25KgSacks'
            : 'stock50KgSacks';
        update[field] =
            ((update[field] as num?)?.toDouble() ?? 0) + item.quantitySacks;
      }

      for (final entry in updates.entries) {
        transaction.update(references[entry.key]!, entry.value);
      }
      transaction.update(saleRef, {
        'status': 'Voided',
        'voidReason': trimmedReason,
        'voidedAt': FieldValue.serverTimestamp(),
        'receivableAmount': 0,
        'financialEffectsReversed': true,
      });
    });
  }
}
