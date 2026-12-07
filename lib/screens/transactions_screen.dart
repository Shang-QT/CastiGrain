import 'package:flutter/material.dart';

import '../models/sale.dart';
import '../services/firestore_sales_repository.dart';
import '../services/inventory_repository.dart';
import '../services/sales_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_header.dart';
import '../widgets/app_list_controls.dart';
import '../widgets/sale_widgets.dart';
import 'new_sale_screen.dart';
import 'sale_details_screen.dart';

export 'new_sale_screen.dart';
export 'sale_details_screen.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({
    super.key,
    required this.inventoryRepository,
    required this.isActive,
    this.salesRepository,
    this.onOpenSettings,
  });

  final InventoryRepository inventoryRepository;
  final SalesRepository? salesRepository;
  final bool isActive;
  final VoidCallback? onOpenSettings;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  late final SalesRepository _salesRepository =
      widget.salesRepository ?? FirestoreSalesRepository();
  final _searchController = TextEditingController();
  Stream<List<SaleTransaction>>? _salesStream;

  String _paymentFilter = 'All';
  String _dateFilter = 'All time';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _startSalesStream();
  }

  @override
  void didUpdateWidget(covariant TransactionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      _startSalesStream();
    }
  }

  void _startSalesStream() {
    _salesStream = widget.isActive ? _salesRepository.watchSales() : null;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openNewSale() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NewSaleScreen(
          inventoryRepository: widget.inventoryRepository,
          salesRepository: _salesRepository,
        ),
      ),
    );
    if (created == true && mounted) {
      _showMessage('Sale completed and inventory updated.');
    }
  }

  Future<void> _openDetails(SaleTransaction sale) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            SaleDetailsScreen(sale: sale, salesRepository: _salesRepository),
      ),
    );
  }

  List<SaleTransaction> _filterSales(List<SaleTransaction> sales) {
    final now = DateTime.now();
    final search = _search.trim().toLowerCase();
    return sales.where((sale) {
      if (_paymentFilter == 'Paid' &&
          sale.paymentStatus != SalePaymentStatus.paid) {
        return false;
      }
      if (_paymentFilter == 'Unpaid' &&
          sale.paymentStatus != SalePaymentStatus.unpaid) {
        return false;
      }
      if (_dateFilter == 'Today' && !_sameDay(sale.transactionDate, now)) {
        return false;
      }
      if (_dateFilter == '7 days' &&
          sale.transactionDate.isBefore(
            now.subtract(const Duration(days: 7)),
          )) {
        return false;
      }
      if (_dateFilter == '30 days' &&
          sale.transactionDate.isBefore(
            now.subtract(const Duration(days: 30)),
          )) {
        return false;
      }
      if (search.isNotEmpty &&
          !sale.transactionNumber.toLowerCase().contains(search)) {
        return false;
      }
      return true;
    }).toList();
  }

  bool _sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  Widget _salesContent(List<SaleTransaction> records) {
    final sales = _filterSales(records);
    if (sales.isEmpty) {
      return SaleInlineState(
        icon: Icons.receipt_long_rounded,
        message: records.isEmpty
            ? 'No sales recorded yet.'
            : 'No sales match these filters.',
      );
    }
    return Column(
      children: [
        for (final sale in sales) ...[
          _SaleHistoryCard(sale: sale, onTap: () => _openDetails(sale)),
          const SizedBox(height: 9),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) return const SizedBox.shrink();
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 126),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppHeader(
              onNotifications: () => _showMessage('No new notifications.'),
              onProfile:
                  widget.onOpenSettings ??
                  () => _showMessage('Profile settings are unavailable.'),
            ),
            const SizedBox(height: 24),
            AppPageTitle(
              title: 'Sales',
              action: AppPageAction(
                label: 'New Sale',
                icon: Icons.add_shopping_cart_rounded,
                onPressed: _openNewSale,
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: AppSearchField(
                    fieldKey: const ValueKey('sales-search-field'),
                    controller: _searchController,
                    hintText: 'Search transaction number',
                    onChanged: (value) => setState(() => _search = value),
                  ),
                ),
                const SizedBox(width: 10),
                AppFilterButton<String>(
                  tooltip: 'Filter sale date',
                  isActive: _dateFilter != 'All time',
                  itemBuilder: (context) => [
                    for (final option in const [
                      'All time',
                      'Today',
                      '7 days',
                      '30 days',
                    ])
                      PopupMenuItem<String>(
                        value: option,
                        child: Text(
                          option,
                          style: const TextStyle(
                            color: AppColors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                  onSelected: (value) => setState(() => _dateFilter = value),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppSegmentedNav<String>(
              values: const ['All', 'Paid', 'Unpaid'],
              selected: _paymentFilter,
              labelBuilder: (value) => value,
              segmentKey: (value) => ValueKey('sales-payment-$value'),
              onChanged: (value) => setState(() => _paymentFilter = value),
            ),
            const SizedBox(height: 18),
            StreamBuilder<List<SaleTransaction>>(
              stream: _salesStream,
              builder: (context, snapshot) {
                final content = snapshot.hasError
                    ? SaleInlineState(
                        icon: Icons.error_outline_rounded,
                        message: 'Sales could not be loaded.',
                        action: TextButton(
                          onPressed: () => setState(_startSalesStream),
                          child: const Text('Retry'),
                        ),
                      )
                    : !snapshot.hasData
                    ? const Padding(
                        padding: EdgeInsets.all(28),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.accent,
                          ),
                        ),
                      )
                    : _salesContent(snapshot.data!);
                return content;
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SaleHistoryCard extends StatelessWidget {
  const _SaleHistoryCard({required this.sale, required this.onTap});

  final SaleTransaction sale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final voided = sale.status == SaleStatus.voided;
    final itemLabel =
        '${sale.items.length} ${sale.items.length == 1 ? 'item' : 'items'}'
        ' · ${formatSacks(sale.totalSacks)}';
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (voided ? AppColors.danger : AppColors.sage)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  size: 19,
                  color: voided ? AppColors.danger : AppColors.sage,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sale.transactionNumber,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      itemLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.mist,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatMovementDateTime(sale.transactionDate),
                      style: const TextStyle(
                        color: AppColors.mistDim,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatPeso(sale.grandTotal),
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  SaleStatusChip(
                    label: voided
                        ? 'Voided'
                        : sale.paymentStatus == SalePaymentStatus.paid
                        ? 'Paid'
                        : 'Unpaid',
                    color: voided
                        ? AppColors.danger
                        : sale.paymentStatus == SalePaymentStatus.paid
                        ? AppColors.sage
                        : AppColors.accent,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    sale.paymentMethod == SalePaymentMethod.cash
                        ? 'Cash'
                        : 'Credit',
                    style: const TextStyle(
                      color: AppColors.mist,
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
