import 'dart:async';

import 'package:castigrain/models/sale.dart';
import 'package:castigrain/services/sales_repository.dart';

class FakeSalesRepository implements SalesRepository {
  final List<SaleTransaction> _sales = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();
  int _id = 0;

  @override
  Stream<List<SaleTransaction>> watchSales() async* {
    yield List.unmodifiable(_sales);
    await for (final _ in _changes.stream) {
      yield List.unmodifiable(_sales);
    }
  }

  @override
  Stream<List<SaleCustomer>> watchCustomers() async* {
    yield const [];
  }

  @override
  Future<String> completeSale({
    required List<SaleCartItem> items,
    required SalePaymentMethod paymentMethod,
    SaleCustomer? customer,
  }) async {
    final id = 'sale-${++_id}';
    final now = DateTime.now();
    final total = SalesCalculator.grandTotal(items);
    _sales.add(
      SaleTransaction(
        id: id,
        transactionNumber: 'SAL-$id',
        transactionDate: now,
        createdAt: now,
        customerId: customer?.id,
        customerName: customer?.name,
        customerPhone: customer?.phone,
        items: [
          for (final item in items)
            SaleItem(
              productId: item.productId,
              productName: item.productName,
              sackSize: item.sackSize,
              quantitySacks: item.quantitySacks,
              pricePerSack: item.pricePerSack,
              subtotal: item.subtotal,
            ),
        ],
        grandTotal: total,
        paymentMethod: paymentMethod,
        paymentStatus: SalesCalculator.statusFor(paymentMethod),
        status: SaleStatus.completed,
        receivableAmount: paymentMethod == SalePaymentMethod.credit ? total : 0,
      ),
    );
    _changes.add(null);
    return id;
  }

  @override
  Future<void> voidSale({
    required String saleId,
    required String reason,
  }) async {
    final index = _sales.indexWhere((sale) => sale.id == saleId);
    if (index == -1) throw const SalesException('Sale not found.');
    final sale = _sales[index];
    if (sale.status != SaleStatus.completed) {
      throw const SalesException('Sale has already been voided.');
    }
    if (reason.trim().isEmpty) {
      throw const SalesException('A reason is required.');
    }
    _sales[index] = SaleTransaction(
      id: sale.id,
      transactionNumber: sale.transactionNumber,
      transactionDate: sale.transactionDate,
      createdAt: sale.createdAt,
      customerId: sale.customerId,
      customerName: sale.customerName,
      customerPhone: sale.customerPhone,
      items: sale.items,
      grandTotal: sale.grandTotal,
      paymentMethod: sale.paymentMethod,
      paymentStatus: sale.paymentStatus,
      status: SaleStatus.voided,
      receivableAmount: 0,
      voidReason: reason.trim(),
    );
    _changes.add(null);
  }
}
