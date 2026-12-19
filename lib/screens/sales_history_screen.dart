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

  String _dateFilter = 'All time';
  String _sortFilter = 'Newest';
  DateTime? _rangeStart;
  DateTime? _rangeEndExclusive;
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

  Future<DateTime?> _pickDate({
    required String title,
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
  }) {
    var selected = initialDate;
    if (selected.isBefore(firstDate)) selected = firstDate;
    if (selected.isAfter(lastDate)) selected = lastDate;
    return showDialog<DateTime>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          backgroundColor: AppColors.surface,
          insetPadding: const EdgeInsets.symmetric(horizontal: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: AppTextSizes.screenTitle,
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  height: 330,
                  child: CalendarDatePicker(
                    initialDate: selected,
                    firstDate: firstDate,
                    lastDate: lastDate,
                    onDateChanged: (value) =>
                        setDialogState(() => selected = value),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 6),
                      FilledButton(
                        key: const ValueKey('sales-history-range-confirm'),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.accent,
                          foregroundColor: AppColors.ink,
                        ),
                        onPressed: () =>
                            Navigator.of(dialogContext).pop(selected),
                        child: const Text('Select'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _pickRangeStart(VoidCallback rebuildSheet) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await _pickDate(
      title: 'Range start date',
      initialDate: _rangeStart ?? today,
      firstDate: DateTime(2000),
      lastDate: today,
    );
    if (!mounted || picked == null) return;
    final start = DateTime(picked.year, picked.month, picked.day);
    setState(() {
      _dateFilter = 'Range';
      _rangeStart = start;
      final end = _rangeEndExclusive;
      if (end == null || !end.isAfter(start)) {
        _rangeEndExclusive = start.add(const Duration(days: 1));
      }
    });
    rebuildSheet();
  }

  Future<void> _pickRangeEnd(VoidCallback rebuildSheet) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = _rangeStart ?? DateTime(2000);
    final firstDate = start.isAfter(today) ? today : start;
    var initialDate = today;
    if (_rangeEndExclusive != null) {
      initialDate = _rangeEndExclusive!.subtract(const Duration(days: 1));
      if (initialDate.isBefore(firstDate)) initialDate = firstDate;
      if (initialDate.isAfter(today)) initialDate = today;
    }
    final picked = await _pickDate(
      title: 'Range end date',
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: today,
    );
    if (!mounted || picked == null) return;
    final end = DateTime(picked.year, picked.month, picked.day);
    setState(() {
      _dateFilter = 'Range';
      final existingStart = _rangeStart;
      if (existingStart == null || end.isBefore(existingStart)) {
        _rangeStart = end;
      }
      _rangeEndExclusive = end.add(const Duration(days: 1));
    });
    rebuildSheet();
  }

  List<SaleTransaction> _filterSales(List<SaleTransaction> sales) {
    final now = DateTime.now();
    final search = _search.trim().toLowerCase();
    final filtered = sales.where((sale) {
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
      if (_dateFilter == 'Range') {
        if (_rangeStart == null || _rangeEndExclusive == null) return false;
        if (sale.transactionDate.isBefore(_rangeStart!) ||
            !sale.transactionDate.isBefore(_rangeEndExclusive!)) {
          return false;
        }
      }
      if (search.isNotEmpty &&
          !sale.transactionNumber.toLowerCase().contains(search)) {
        return false;
      }
      return true;
    }).toList();
    switch (_sortFilter) {
      case 'Oldest':
        filtered.sort((a, b) => a.transactionDate.compareTo(b.transactionDate));
      case 'Smallest':
        filtered.sort((a, b) => a.grandTotal.compareTo(b.grandTotal));
      case 'Biggest':
        filtered.sort((a, b) => b.grandTotal.compareTo(a.grandTotal));
      default:
        filtered.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
    }
    return filtered;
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
        iconColor: AppColors.ink,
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
                            _sortFilter != 'Newest',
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
                                    key: ValueKey('sales-history-date-$option'),
                                    label: option,
                                    selected: option == _dateFilter,
                                    onTap: () => setState(() {
                                      _dateFilter = option;
                                      _rangeStart = null;
                                      _rangeEndExclusive = null;
                                    }),
                                  ),
                              ],
                            ),
                            AppFilterSection(
                              label: 'Range',
                              builder: (context, rebuildSheet) {
                                final rangeActive = _dateFilter == 'Range';
                                return Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    AppFilterPill(
                                      key: const ValueKey(
                                        'sales-history-range-start',
                                      ),
                                      label: _rangeStart == null
                                          ? 'From date'
                                          : 'From ${formatMovementDate(_rangeStart!)}',
                                      selected:
                                          rangeActive && _rangeStart != null,
                                      onTap: () =>
                                          _pickRangeStart(rebuildSheet),
                                    ),
                                    AppFilterPill(
                                      key: const ValueKey(
                                        'sales-history-range-end',
                                      ),
                                      label: _rangeEndExclusive == null
                                          ? 'To date'
                                          : 'To ${formatMovementDate(_rangeEndExclusive!.subtract(const Duration(days: 1)))}',
                                      selected:
                                          rangeActive &&
                                          _rangeEndExclusive != null,
                                      onTap: () => _pickRangeEnd(rebuildSheet),
                                    ),
                                  ],
                                );
                              },
                            ),
                            AppFilterSection(
                              label: 'Sort by',
                              options: [
                                for (final option in const [
                                  'Newest',
                                  'Oldest',
                                  'Smallest',
                                  'Biggest',
                                ])
                                  AppFilterOption(
                                    key: ValueKey('sales-history-sort-$option'),
                                    label: option,
                                    selected: option == _sortFilter,
                                    onTap: () =>
                                        setState(() => _sortFilter = option),
                                  ),
                              ],
                            ),
                          ],
                          onReset: () => setState(() {
                            _dateFilter = 'All time';
                            _sortFilter = 'Newest';
                            _rangeStart = null;
                            _rangeEndExclusive = null;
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
                          iconColor: AppColors.ink,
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
                  color: AppColors.ink.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  size: 19,
                  color: AppColors.ink,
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
                        fontSize: AppTextSizes.cardTitle,
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      itemLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.regular,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatMovementDateTime(sale.transactionDate),
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.regular,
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
                      fontSize: AppTextSizes.cardTitle,
                      fontWeight: AppFontWeights.bold,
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
                      fontSize: AppTextSizes.caption,
                      fontWeight: AppFontWeights.regular,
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
