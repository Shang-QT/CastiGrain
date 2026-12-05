import '../models/sale.dart';

class SalesException implements Exception {
  const SalesException(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract class SalesRepository {
  Stream<List<SaleTransaction>> watchSales();

  Stream<List<SaleCustomer>> watchCustomers();

  Future<String> completeSale({
    required List<SaleCartItem> items,
    required SalePaymentMethod paymentMethod,
    SaleCustomer? customer,
  });

  Future<void> voidSale({required String saleId, required String reason});
}
