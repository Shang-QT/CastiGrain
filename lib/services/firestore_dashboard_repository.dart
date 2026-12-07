import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/purchase.dart';
import '../models/sale.dart';
import 'dashboard_repository.dart';
import 'firestore_purchase_repository.dart';
import 'firestore_sales_repository.dart';

class FirestoreDashboardRepository implements DashboardRepository {
  FirestoreDashboardRepository({this.firestore});

  final FirebaseFirestore? firestore;

  FirebaseFirestore get _db => firestore ?? FirebaseFirestore.instance;

  @override
  Stream<List<SaleTransaction>> watchSalesBetween(
    DateTime startInclusive,
    DateTime endExclusive,
  ) {
    return _db
        .collection(FirestoreSalesRepository.salesCollection)
        .where(
          'transactionDate',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startInclusive),
        )
        .where('transactionDate', isLessThan: Timestamp.fromDate(endExclusive))
        .snapshots()
        .map((snapshot) {
          final sales = snapshot.docs
              .map((doc) => SaleTransaction.fromMap(doc.id, doc.data()))
              .toList();
          sales.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
          return sales;
        });
  }

  @override
  Stream<List<PurchaseRecord>> watchPurchasesBetween(
    DateTime startInclusive,
    DateTime endExclusive,
  ) {
    return _db
        .collection(FirestorePurchaseRepository.purchasesCollection)
        .where(
          'purchaseDate',
          isGreaterThanOrEqualTo: Timestamp.fromDate(startInclusive),
        )
        .where('purchaseDate', isLessThan: Timestamp.fromDate(endExclusive))
        .snapshots()
        .map((snapshot) {
          final purchases = snapshot.docs
              .map((doc) => PurchaseRecord.fromMap(doc.id, doc.data()))
              .toList();
          purchases.sort((a, b) => b.purchaseDate.compareTo(a.purchaseDate));
          return purchases;
        });
  }

  @override
  Stream<List<PurchaseRecord>> watchUnpaidPurchases() {
    return _db
        .collection(FirestorePurchaseRepository.purchasesCollection)
        .where('paymentStatus', isEqualTo: PurchasePaymentStatus.unpaid.label)
        .snapshots()
        .map((snapshot) {
          final purchases = snapshot.docs
              .map((doc) => PurchaseRecord.fromMap(doc.id, doc.data()))
              .where(
                (purchase) =>
                    purchase.receivingStatus !=
                    PurchaseReceivingStatus.cancelled,
              )
              .toList();
          purchases.sort((a, b) => b.purchaseDate.compareTo(a.purchaseDate));
          return purchases;
        });
  }

  @override
  Stream<List<SaleTransaction>> watchRecentSales({int limit = 5}) {
    return _db
        .collection(FirestoreSalesRepository.salesCollection)
        .orderBy('transactionDate', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => SaleTransaction.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }

  @override
  Stream<List<PurchaseRecord>> watchRecentPurchases({int limit = 5}) {
    return _db
        .collection(FirestorePurchaseRepository.purchasesCollection)
        .orderBy('purchaseDate', descending: true)
        .limit(limit)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => PurchaseRecord.fromMap(doc.id, doc.data()))
              .toList(),
        );
  }
}
