import 'package:castigrain/models/purchase.dart';
import 'package:castigrain/models/sale.dart';
import 'package:castigrain/services/dashboard_repository.dart';

class FakeDashboardRepository implements DashboardRepository {
  FakeDashboardRepository({
    List<SaleTransaction> sales = const [],
    List<PurchaseRecord> purchases = const [],
  }) : _sales = [...sales],
       _purchases = [...purchases];

  final List<SaleTransaction> _sales;
  final List<PurchaseRecord> _purchases;

  @override
  Stream<List<SaleTransaction>> watchSalesBetween(
    DateTime startInclusive,
    DateTime endExclusive,
  ) => Stream.value(
    _sales
        .where(
          (sale) =>
              !sale.transactionDate.isBefore(startInclusive) &&
              sale.transactionDate.isBefore(endExclusive),
        )
        .toList(),
  );

  @override
  Stream<List<PurchaseRecord>> watchPurchasesBetween(
    DateTime startInclusive,
    DateTime endExclusive,
  ) => Stream.value(
    _purchases
        .where(
          (purchase) =>
              !purchase.purchaseDate.isBefore(startInclusive) &&
              purchase.purchaseDate.isBefore(endExclusive),
        )
        .toList(),
  );

  @override
  Stream<List<PurchaseRecord>> watchUnpaidPurchases() => Stream.value(
    _purchases
        .where(
          (purchase) =>
              purchase.paymentStatus == PurchasePaymentStatus.unpaid &&
              purchase.receivingStatus != PurchaseReceivingStatus.cancelled,
        )
        .toList(),
  );

  @override
  Stream<List<SaleTransaction>> watchRecentSales({int limit = 5}) =>
      Stream.value(
        (_sales.toList()
              ..sort((a, b) => b.transactionDate.compareTo(a.transactionDate)))
            .take(limit)
            .toList(),
      );

  @override
  Stream<List<PurchaseRecord>> watchRecentPurchases({int limit = 5}) =>
      Stream.value(
        (_purchases.toList()
              ..sort((a, b) => b.purchaseDate.compareTo(a.purchaseDate)))
            .take(limit)
            .toList(),
      );
}
