import '../models/purchase.dart';
import '../models/sale.dart';

abstract class DashboardRepository {
  Stream<List<SaleTransaction>> watchSalesBetween(
    DateTime startInclusive,
    DateTime endExclusive,
  );

  Stream<List<PurchaseRecord>> watchPurchasesBetween(
    DateTime startInclusive,
    DateTime endExclusive,
  );

  Stream<List<PurchaseRecord>> watchUnpaidPurchases();

  Stream<List<SaleTransaction>> watchRecentSales({int limit = 5});

  Stream<List<PurchaseRecord>> watchRecentPurchases({int limit = 5});
}
