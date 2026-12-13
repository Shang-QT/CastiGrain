import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sale.dart';
import '../services/sales_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_background.dart';
import '../widgets/app_list_controls.dart';
import '../widgets/sale_widgets.dart';
import '../widgets/subpage_header.dart';
import 'sale_details_screen.dart';

/// Full-page record of completed and voided sales.
class SalesHistoryScreen extends StatefulWidget {
  const SalesHistoryScreen({super.key, required this.salesRepository});

  final SalesRepository salesRepository;

  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  final _searchController = TextEditingController();
  late Stream<List<SaleTransaction>> _salesStream;

  String _paymentFilter = 'All';
  String _dateFilter = 'All time';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _startStream();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _startStream() {
    _salesStream = widget.salesRepository.watchSales();
  }

  Future<void> _openDetails(SaleTransaction sale) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SaleDetailsScreen(
          sale: sale,
          salesRepository: widget.salesRepository,
        ),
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
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SubpageHeader(
                    title: 'Sales History',
                    onBack: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: AppSearchField(
                          fieldKey: const ValueKey('sales-history-search'),
                          controller: _searchController,
                          hintText: 'Search transaction number',
                          onChanged: (value) => setState(() => _search = value),
                        ),
                      ),
                      const SizedBox(width: 10),
                      AppFilterButton(
                        key: const ValueKey('sales-history-date-filter'),
                        tooltip: 'Filter sales',
                        isActive:
                            _dateFilter != 'All time' ||
                            _paymentFilter != 'All',
                        onPressed: () => showAppFilterSheet(
                          context,
                          title: 'Filter sales',
                          sections: [
                            AppFilterSection(
                              label: 'Date',
                              options: [
                                for (final option in const [
                                  'All time',
                                  'Today',
                                  '7 days',
                                  '30 days',
                                ])
                                  AppFilterOption(
                                    label: option,
                                    selected: option == _dateFilter,
                                    onTap: () =>
                                        setState(() => _dateFilter = option),
                                  ),
                              ],
                            ),
                            AppFilterSection(
                              label: 'Payment',
                              options: [
                                for (final option in const [
                                  'All',
                                  'Paid',
                                  'Unpaid',
                                ])
                                  AppFilterOption(
                                    key: ValueKey(
                                      'sales-history-payment-$option',
                                    ),
                                    label: option,
                                    selected: option == _paymentFilter,
                                    onTap: () =>
                                        setState(() => _paymentFilter = option),
                                  ),
                              ],
                            ),
                          ],
                          onReset: () => setState(() {
                            _dateFilter = 'All time';
                            _paymentFilter = 'All';
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  StreamBuilder<List<SaleTransaction>>(
                    stream: _salesStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return SaleInlineState(
                          icon: Icons.error_outline_rounded,
                          message: 'Sales could not be loaded.',
                          action: TextButton(
                            onPressed: () => setState(_startStream),
                            child: const Text('Retry'),
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Padding(
                          padding: EdgeInsets.all(28),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.inkSoft,
                            ),
                          ),
                        );
                      }
                      return _salesContent(snapshot.data!);
                    },
                  ),
                ],
              ),
            ),
          ),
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (voided ? AppColors.danger : AppColors.success)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  size: 19,
                  color: voided ? AppColors.danger : AppColors.success,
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
                        color: AppColors.ink,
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
                        color: AppColors.inkSoft,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatMovementDateTime(sale.transactionDate),
                      style: const TextStyle(
                        color: AppColors.inkSoft,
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
                      color: AppColors.ink,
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
                        ? AppColors.success
                        : AppColors.accentInk,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    sale.paymentMethod == SalePaymentMethod.cash
                        ? 'Cash'
                        : 'Credit',
                    style: const TextStyle(
                      color: AppColors.inkSoft,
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
