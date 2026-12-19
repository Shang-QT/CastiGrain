import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/product.dart';
import '../models/purchase.dart';
import '../models/sale.dart';
import '../services/dashboard_repository.dart';
import '../services/firestore_dashboard_repository.dart';
import '../services/firestore_inventory_repository.dart';
import '../services/firestore_purchase_repository.dart';
import '../services/firestore_sales_repository.dart';
import '../services/inventory_repository.dart';
import '../services/purchase_repository.dart';
import '../services/sales_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_header.dart';
import 'purchase_details_screen.dart';
import 'product_details_screen.dart';
import 'sale_details_screen.dart';

enum _DashboardPeriod { weekly, monthly }

const _dashboardPageSize = 5;

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    this.inventoryRepository,
    this.dashboardRepository,
    this.salesRepository,
    this.purchaseRepository,
    this.onOpenInventory,
    this.onOpenSales,
    this.onOpenPurchases,
    this.onOpenUnpaidPurchases,
    this.onOpenSettings,
    this.isActive = true,
    this.now,
  });

  final InventoryRepository? inventoryRepository;
  final DashboardRepository? dashboardRepository;
  final SalesRepository? salesRepository;
  final PurchaseRepository? purchaseRepository;
  final VoidCallback? onOpenInventory;
  final VoidCallback? onOpenSales;
  final VoidCallback? onOpenPurchases;
  final VoidCallback? onOpenUnpaidPurchases;
  final VoidCallback? onOpenSettings;
  final bool isActive;

  /// Fixed date used by golden/widget tests. Production uses the real clock.
  final DateTime? now;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late final InventoryRepository _inventoryRepository =
      widget.inventoryRepository ?? FirestoreInventoryRepository();
  late final DashboardRepository _dashboardRepository =
      widget.dashboardRepository ?? FirestoreDashboardRepository();
  late final SalesRepository _salesRepository =
      widget.salesRepository ?? FirestoreSalesRepository();
  late final PurchaseRepository _purchaseRepository =
      widget.purchaseRepository ?? FirestorePurchaseRepository();

  Stream<List<Product>>? _productsStream;
  Stream<List<SaleTransaction>>? _salesPeriodStream;
  Stream<List<PurchaseRecord>>? _purchasesPeriodStream;
  Stream<List<PurchaseRecord>>? _unpaidPurchasesStream;
  Stream<List<SaleTransaction>>? _recentSalesStream;
  Stream<List<PurchaseRecord>>? _recentPurchasesStream;
  _DashboardPeriod _period = _DashboardPeriod.weekly;
  int _recentTransactionsPage = 0;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _resetStreams();
  }

  @override
  void didUpdateWidget(covariant DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      _resetStreams();
    }
  }

  void _resetStreams() {
    if (!widget.isActive) {
      _productsStream = null;
      _unpaidPurchasesStream = null;
      _recentSalesStream = null;
      _recentPurchasesStream = null;
      _recentTransactionsPage = 0;
      _salesPeriodStream = null;
      _purchasesPeriodStream = null;
      return;
    }
    _productsStream = _inventoryRepository.watchProducts();
    _unpaidPurchasesStream = _dashboardRepository.watchUnpaidPurchases();
    _recentTransactionsPage = 0;
    _refreshRecentTransactionStreams();
    _refreshPeriodStreams();
  }

  void _refreshRecentTransactionStreams() {
    final limit = (_recentTransactionsPage + 1) * _dashboardPageSize + 1;
    _recentSalesStream = _dashboardRepository.watchRecentSales(limit: limit);
    _recentPurchasesStream = _dashboardRepository.watchRecentPurchases(
      limit: limit,
    );
  }

  void _selectRecentTransactionsPage(int page) {
    if (page < 0 || page == _recentTransactionsPage) return;
    setState(() {
      _recentTransactionsPage = page;
      _refreshRecentTransactionStreams();
    });
  }

  void _refreshPeriodStreams() {
    if (!widget.isActive) return;
    final bounds = _periodBounds(_now, _period);
    _salesPeriodStream = _dashboardRepository.watchSalesBetween(
      bounds.start,
      bounds.end,
    );
    _purchasesPeriodStream = _dashboardRepository.watchPurchasesBetween(
      bounds.start,
      bounds.end,
    );
  }

  void _retry() => setState(_resetStreams);

  void _selectPeriod(_DashboardPeriod period) {
    if (_period == period) return;
    setState(() {
      _period = period;
      _refreshPeriodStreams();
    });
  }

  Future<void> _openSale(SaleTransaction sale) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            SaleDetailsScreen(sale: sale, salesRepository: _salesRepository),
      ),
    );
  }

  Future<void> _openPurchase(PurchaseRecord purchase) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PurchaseDetailsScreen(
          purchase: purchase,
          purchaseRepository: _purchaseRepository,
        ),
      ),
    );
  }

  Future<void> _openProduct(Product product) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ProductDetailsScreen(
          repository: _inventoryRepository,
          productId: product.id,
          initialProduct: product,
        ),
      ),
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _open(VoidCallback? callback, String unavailableMessage) {
    if (callback != null) {
      callback();
    } else {
      _showMessage(unavailableMessage);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) return const SizedBox.shrink();

    final now = _now;
    return StreamBuilder<List<SaleTransaction>>(
      stream: _salesPeriodStream,
      builder: (context, salesSnapshot) {
        return StreamBuilder<List<PurchaseRecord>>(
          stream: _purchasesPeriodStream,
          builder: (context, purchasesSnapshot) {
            return StreamBuilder<List<Product>>(
              stream: _productsStream,
              builder: (context, productsSnapshot) {
                return SafeArea(
                  bottom: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 112),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AppHeader(
                          onNotifications: () =>
                              _showMessage('No new notifications.'),
                          onProfile:
                              widget.onOpenSettings ??
                              () => _showMessage(
                                'Admin Settings are unavailable.',
                              ),
                        ),
                        const SizedBox(height: 24),
                        _Greeting(date: now),
                        const SizedBox(height: 20),
                        if (salesSnapshot.hasError ||
                            purchasesSnapshot.hasError)
                          _ErrorBanner(onRetry: _retry),
                        _SummaryGrid(
                          date: now,
                          salesSnapshot: salesSnapshot,
                          purchasesSnapshot: purchasesSnapshot,
                          productsSnapshot: productsSnapshot,
                          unpaidPurchasesStream: _unpaidPurchasesStream,
                          onOpenSales: () => _open(
                            widget.onOpenSales,
                            'Sales history is unavailable.',
                          ),
                          onOpenPurchases: () => _open(
                            widget.onOpenPurchases,
                            'Purchases are unavailable.',
                          ),
                          onOpenInventory: () => _open(
                            widget.onOpenInventory,
                            'Inventory is unavailable.',
                          ),
                          onOpenUnpaidPurchases: () => _open(
                            widget.onOpenUnpaidPurchases ??
                                widget.onOpenPurchases,
                            'Purchases are unavailable.',
                          ),
                          onRetry: _retry,
                        ),
                        const SizedBox(height: 24),
                        _SalesPerformance(
                          date: now,
                          salesSnapshot: salesSnapshot,
                          period: _period,
                          onPeriodChanged: _selectPeriod,
                          onRetry: _retry,
                        ),
                        const SizedBox(height: 24),
                        _InventoryAlerts(
                          productsSnapshot: productsSnapshot,
                          onOpenProduct: _openProduct,
                          onOpenInventory: () => _open(
                            widget.onOpenInventory,
                            'Inventory is unavailable.',
                          ),
                          onRetry: _retry,
                        ),
                        const SizedBox(height: 24),
                        _RecentTransactions(
                          salesStream: _recentSalesStream,
                          purchasesStream: _recentPurchasesStream,
                          page: _recentTransactionsPage,
                          onPageChanged: _selectRecentTransactionsPage,
                          onOpenSale: _openSale,
                          onOpenPurchase: _openPurchase,
                          onOpenSales: () => _open(
                            widget.onOpenSales,
                            'Sales history is unavailable.',
                          ),
                          onOpenPurchases: () => _open(
                            widget.onOpenPurchases,
                            'Purchases are unavailable.',
                          ),
                          onRetry: _retry,
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

({DateTime start, DateTime end}) _periodBounds(
  DateTime now,
  _DashboardPeriod period,
) {
  final today = DateTime(now.year, now.month, now.day);
  if (period == _DashboardPeriod.weekly) {
    return (
      start: today.subtract(const Duration(days: 6)),
      end: today.add(const Duration(days: 1)),
    );
  }
  final monthStart = DateTime(now.year, now.month);
  return (start: monthStart, end: DateTime(now.year, now.month + 1));
}

class _Greeting extends StatelessWidget {
  const _Greeting({required this.date});

  final DateTime date;

  static const _weekdays = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_weekdays[date.weekday - 1].toUpperCase()}, '
          '${date.day} ${_months[date.month - 1].toUpperCase()}',
          style: TextStyle(
            color: AppColors.inkSoft.withValues(alpha: 0.9),
            fontSize: AppTextSizes.caption,
            fontWeight: AppFontWeights.medium,
            letterSpacing: 1.4,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Good Day, Admin!',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.screenTitle,
            fontWeight: AppFontWeights.bold,
            letterSpacing: -0.5,
            height: 1.15,
          ),
        ),
      ],
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({
    required this.date,
    required this.salesSnapshot,
    required this.purchasesSnapshot,
    required this.productsSnapshot,
    required this.unpaidPurchasesStream,
    required this.onOpenSales,
    required this.onOpenPurchases,
    required this.onOpenInventory,
    required this.onOpenUnpaidPurchases,
    required this.onRetry,
  });

  final DateTime date;
  final AsyncSnapshot<List<SaleTransaction>> salesSnapshot;
  final AsyncSnapshot<List<PurchaseRecord>> purchasesSnapshot;
  final AsyncSnapshot<List<Product>> productsSnapshot;
  final Stream<List<PurchaseRecord>>? unpaidPurchasesStream;
  final VoidCallback onOpenSales;
  final VoidCallback onOpenPurchases;
  final VoidCallback onOpenInventory;
  final VoidCallback onOpenUnpaidPurchases;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final todaySales =
        salesSnapshot.data
            ?.where(
              (sale) =>
                  sale.status == SaleStatus.completed &&
                  _sameDay(sale.transactionDate, date),
            )
            .fold<double>(0, (total, sale) => total + sale.grandTotal) ??
        0;
    final todayPurchases =
        purchasesSnapshot.data
            ?.where(
              (purchase) =>
                  purchase.receivingStatus !=
                      PurchaseReceivingStatus.cancelled &&
                  _sameDay(purchase.purchaseDate, date),
            )
            .fold<double>(
              0,
              (total, purchase) => total + purchase.totalPurchaseCost,
            ) ??
        0;
    final salesReady = salesSnapshot.hasData && !salesSnapshot.hasError;
    final purchasesReady =
        purchasesSnapshot.hasData && !purchasesSnapshot.hasError;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _SummaryCard(
                label: "Today's Sales",
                value: salesReady ? formatPeso(todaySales) : '—',
                icon: Icons.point_of_sale_rounded,
                onTap: onOpenSales,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SummaryCard(
                label: "Today's Purchases",
                value: purchasesReady ? formatPeso(todayPurchases) : '—',
                icon: Icons.shopping_bag_rounded,
                onTap: onOpenPurchases,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _SummaryCard(
                label: 'Total Stock',
                value: productsSnapshot.hasError
                    ? 'Error'
                    : productsSnapshot.hasData
                    ? formatSacks(_totalSacks(productsSnapshot.data!))
                    : '—',
                icon: Icons.warehouse_rounded,
                onTap: onOpenInventory,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StreamBuilder<List<PurchaseRecord>>(
                stream: unpaidPurchasesStream,
                builder: (context, snapshot) {
                  final unpaid = snapshot.data?.fold<double>(
                    0,
                    (total, purchase) => total + purchase.outstandingAmount,
                  );
                  return _SummaryCard(
                    label: 'Unpaid Purchases',
                    value: snapshot.hasError
                        ? 'Error'
                        : unpaid == null
                        ? '—'
                        : formatPeso(unpaid),
                    icon: Icons.account_balance_wallet_rounded,
                    onTap: onOpenUnpaidPurchases,
                  );
                },
              ),
            ),
          ],
        ),
        if (salesSnapshot.connectionState == ConnectionState.waiting &&
                !salesSnapshot.hasData ||
            purchasesSnapshot.connectionState == ConnectionState.waiting &&
                !purchasesSnapshot.hasData)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  color: AppColors.inkSoft,
                  strokeWidth: 2,
                ),
              ),
            ),
          ),
        if (salesSnapshot.hasError || purchasesSnapshot.hasError)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: onRetry,
              child: const Text('Retry dashboard data'),
            ),
          ),
      ],
    );
  }
}

bool _sameDay(DateTime first, DateTime second) {
  final localFirst = first.toLocal();
  final localSecond = second.toLocal();
  return localFirst.year == localSecond.year &&
      localFirst.month == localSecond.month &&
      localFirst.day == localSecond.day;
}

double _totalSacks(List<Product> products) {
  var total = 0.0;
  for (final product in products.where((product) => !product.isArchived)) {
    for (final size in product.sackSizes) {
      total += product.stockSacksFor(size);
    }
  }
  return total;
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 82,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: AppTextSizes.caption,
                          fontWeight: AppFontWeights.medium,
                          height: 1.15,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: AppColors.ink.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(icon, size: 15, color: AppColors.ink),
                    ),
                  ],
                ),
                const Spacer(),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: AppTextSizes.cardTitle,
                      fontWeight: AppFontWeights.bold,
                      letterSpacing: -0.4,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SalesPerformance extends StatelessWidget {
  const _SalesPerformance({
    required this.date,
    required this.salesSnapshot,
    required this.period,
    required this.onPeriodChanged,
    required this.onRetry,
  });

  final DateTime date;
  final AsyncSnapshot<List<SaleTransaction>> salesSnapshot;
  final _DashboardPeriod period;
  final ValueChanged<_DashboardPeriod> onPeriodChanged;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final sales =
        salesSnapshot.data
            ?.where((sale) => sale.status == SaleStatus.completed)
            .toList() ??
        const <SaleTransaction>[];
    final buckets = _salesBuckets(date, period, sales);
    final total = buckets.fold<double>(0, (sum, bucket) => sum + bucket.amount);
    final hasSales = buckets.any((bucket) => bucket.amount > 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          title: 'Sales Performance',
          trailing: _PeriodSelector(
            selected: period,
            onChanged: onPeriodChanged,
          ),
        ),
        const SizedBox(height: 12),
        _SurfaceCard(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: salesSnapshot.hasError
                ? _InlineState(
                    icon: Icons.error_outline_rounded,
                    message: 'Sales data could not be loaded.',
                    actionLabel: 'Retry',
                    onAction: onRetry,
                  )
                : !salesSnapshot.hasData
                ? const _LoadingState()
                : !hasSales
                ? const _InlineState(
                    icon: Icons.show_chart_rounded,
                    message: 'No sales recorded in this period.',
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Sales revenue',
                              style: TextStyle(
                                color: AppColors.inkSoft,
                                fontSize: AppTextSizes.caption,
                                fontWeight: AppFontWeights.medium,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 180),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Text(
                                formatPeso(total),
                                maxLines: 1,
                                style: const TextStyle(
                                  color: AppColors.ink,
                                  fontSize: AppTextSizes.cardTitle,
                                  fontWeight: AppFontWeights.bold,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _Chart(buckets: buckets),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

List<({String label, double amount})> _salesBuckets(
  DateTime date,
  _DashboardPeriod period,
  List<SaleTransaction> sales,
) {
  final bounds = _periodBounds(date, period);
  final dayCount = period == _DashboardPeriod.weekly
      ? 7
      : DateTime(date.year, date.month + 1).difference(bounds.start).inDays;
  final totals = List<double>.filled(dayCount, 0);
  for (final sale in sales) {
    final localDate = sale.transactionDate.toLocal();
    final day = DateTime(localDate.year, localDate.month, localDate.day);
    final index = day.difference(bounds.start).inDays;
    if (index >= 0 && index < dayCount) {
      totals[index] += sale.grandTotal;
    }
  }
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return [
    for (var index = 0; index < dayCount; index++)
      (
        label: period == _DashboardPeriod.weekly
            ? weekdays[bounds.start.add(Duration(days: index)).weekday - 1]
            : '${index + 1}',
        amount: totals[index],
      ),
  ];
}

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({required this.selected, required this.onChanged});

  final _DashboardPeriod selected;
  final ValueChanged<_DashboardPeriod> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.taupeSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PeriodButton(
            label: 'Weekly',
            selected: selected == _DashboardPeriod.weekly,
            onTap: () => onChanged(_DashboardPeriod.weekly),
          ),
          _PeriodButton(
            label: 'Monthly',
            selected: selected == _DashboardPeriod.monthly,
            onTap: () => onChanged(_DashboardPeriod.monthly),
          ),
        ],
      ),
    );
  }
}

class _PeriodButton extends StatelessWidget {
  const _PeriodButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(9),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.ink : AppColors.inkSoft,
              fontSize: AppTextSizes.body,
              fontWeight: selected
                  ? AppFontWeights.semiBold
                  : AppFontWeights.medium,
            ),
          ),
        ),
      ),
    );
  }
}

class _Chart extends StatelessWidget {
  const _Chart({required this.buckets});

  final List<({String label, double amount})> buckets;

  @override
  Widget build(BuildContext context) {
    final peak = buckets.fold<double>(
      0,
      (largest, bucket) => math.max(largest, bucket.amount),
    );
    final intervalUnits = math.max(1, (peak / (8 * _salesAxisBaseStep)).ceil());
    final interval = intervalUnits * _salesAxisBaseStep;
    final maxValue = (peak / interval).ceil() * interval;
    final tickCount = (maxValue / interval).round();
    final labels = _chartLabels(buckets);
    return Column(
      children: [
        SizedBox(
          height: 132,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 52,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var tick = tickCount; tick >= 0; tick--)
                      _AxisLabel(value: tick * interval),
                  ],
                ),
              ),
              Expanded(
                child: CustomPaint(
                  painter: _SalesChartPainter(
                    values: buckets.map((bucket) => bucket.amount).toList(),
                    maxValue: maxValue,
                    interval: interval,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 7),
        Row(
          children: [
            const SizedBox(width: 52),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final index in labels)
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          buckets[index].label,
                          maxLines: 1,
                          style: const TextStyle(
                            color: AppColors.inkSoft,
                            fontSize: AppTextSizes.caption,
                            fontWeight: AppFontWeights.medium,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  List<int> _chartLabels(List<({String label, double amount})> values) {
    if (values.length == 7) {
      return List.generate(values.length, (index) => index);
    }
    final indices = <int>{0, 6, 13, 20, 27, values.length - 1};
    return indices.where((index) => index < values.length).toList()..sort();
  }
}

const double _salesAxisBaseStep = 10000;

class _AxisLabel extends StatelessWidget {
  const _AxisLabel({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(
      formatPeso(value),
      maxLines: 1,
      style: const TextStyle(
        color: AppColors.inkSoft,
        fontSize: AppTextSizes.caption,
        fontWeight: AppFontWeights.regular,
      ),
    ),
  );
}

class _SalesChartPainter extends CustomPainter {
  const _SalesChartPainter({
    required this.values,
    required this.maxValue,
    required this.interval,
  });

  final List<double> values;
  final double maxValue;
  final double interval;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = AppColors.inkSoft.withValues(alpha: 0.16)
      ..strokeWidth = 1;
    for (var value = 0.0; value <= maxValue; value += interval) {
      final y = size.height * (1 - value / maxValue);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    if (values.isEmpty) return;
    final points = <Offset>[];
    for (var index = 0; index < values.length; index++) {
      final x = values.length == 1
          ? size.width / 2
          : size.width * index / (values.length - 1);
      final normalized = (values[index] / maxValue).clamp(0.0, 1.0);
      points.add(Offset(x, size.height * (1 - normalized)));
    }

    final area = Path()..moveTo(points.first.dx, size.height);
    area.lineTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      area.lineTo(point.dx, point.dy);
    }
    area
      ..lineTo(points.last.dx, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()..color = AppColors.taupe.withValues(alpha: 0.14),
    );

    final line = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..color = AppColors.taupe
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final pointPaint = Paint()..color = AppColors.accent;
    for (final point in points) {
      canvas.drawCircle(point, 3.2, pointPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SalesChartPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.maxValue != maxValue;
}

class _InventoryAlerts extends StatefulWidget {
  const _InventoryAlerts({
    required this.productsSnapshot,
    required this.onOpenProduct,
    required this.onOpenInventory,
    required this.onRetry,
  });

  final AsyncSnapshot<List<Product>> productsSnapshot;
  final ValueChanged<Product> onOpenProduct;
  final VoidCallback onOpenInventory;
  final VoidCallback onRetry;

  @override
  State<_InventoryAlerts> createState() => _InventoryAlertsState();
}

class _InventoryAlertsState extends State<_InventoryAlerts> {
  int _currentPage = 0;

  @override
  Widget build(BuildContext context) {
    final alerts = <({Product product, SackSize size, double quantity})>[];
    for (final product in widget.productsSnapshot.data ?? const <Product>[]) {
      if (product.isArchived) continue;
      for (final size in product.sackSizes) {
        final quantity = product.stockSacksFor(size);
        if (quantity <= 10) {
          alerts.add((product: product, size: size, quantity: quantity));
        }
      }
    }
    final pageCount = (alerts.length / _dashboardPageSize).ceil();
    final page = pageCount == 0
        ? 0
        : (_currentPage >= pageCount ? pageCount - 1 : _currentPage);
    final pageAlerts = alerts
        .skip(page * _dashboardPageSize)
        .take(_dashboardPageSize)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          title: 'Inventory Alerts',
          actionLabel: 'Inventory',
          onAction: widget.onOpenInventory,
        ),
        const SizedBox(height: 12),
        _SurfaceCard(
          child: widget.productsSnapshot.hasError
              ? _InlineState(
                  icon: Icons.error_outline_rounded,
                  message: 'Inventory alerts could not be loaded.',
                  actionLabel: 'Retry',
                  onAction: widget.onRetry,
                )
              : !widget.productsSnapshot.hasData
              ? const _LoadingState()
              : alerts.isEmpty
              ? const _InlineState(
                  icon: Icons.check_circle_outline_rounded,
                  message: 'No low-stock products to report.',
                )
              : Column(
                  children: [
                    for (var index = 0; index < pageAlerts.length; index++) ...[
                      if (index > 0) const _Divider(),
                      _InventoryAlertRow(
                        alert: pageAlerts[index],
                        onTap: () =>
                            widget.onOpenProduct(pageAlerts[index].product),
                      ),
                    ],
                    if (pageCount > 1) ...[
                      const SizedBox(height: 4),
                      _DashboardPageControls(
                        keyPrefix: 'inventory-alerts',
                        currentPage: page,
                        hasNextPage: page < pageCount - 1,
                        onPageChanged: (nextPage) =>
                            setState(() => _currentPage = nextPage),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _InventoryAlertRow extends StatelessWidget {
  const _InventoryAlertRow({required this.alert, required this.onTap});

  final ({Product product, SackSize size, double quantity}) alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.ink.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.ink,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.cardTitle,
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${alert.size.label} sacks | '
                      '${formatSacks(alert.quantity)} remaining',
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.regular,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.danger.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'LOW',
                  style: TextStyle(
                    color: AppColors.danger,
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.medium,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentTransactions extends StatelessWidget {
  const _RecentTransactions({
    required this.salesStream,
    required this.purchasesStream,
    required this.page,
    required this.onPageChanged,
    required this.onOpenSale,
    required this.onOpenPurchase,
    required this.onOpenSales,
    required this.onOpenPurchases,
    required this.onRetry,
  });

  final Stream<List<SaleTransaction>>? salesStream;
  final Stream<List<PurchaseRecord>>? purchasesStream;
  final int page;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<SaleTransaction> onOpenSale;
  final ValueChanged<PurchaseRecord> onOpenPurchase;
  final VoidCallback onOpenSales;
  final VoidCallback onOpenPurchases;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(
          title: 'Recent Transactions',
          action: PopupMenuButton<String>(
            tooltip: 'View all transactions',
            color: AppColors.surface,
            onSelected: (value) {
              if (value == 'sales') onOpenSales();
              if (value == 'purchases') onOpenPurchases();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(value: 'sales', child: Text('Sales history')),
              PopupMenuItem(
                value: 'purchases',
                child: Text('Purchase history'),
              ),
            ],
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'View all',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.ink,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<SaleTransaction>>(
          stream: salesStream,
          builder: (context, salesSnapshot) {
            return StreamBuilder<List<PurchaseRecord>>(
              stream: purchasesStream,
              builder: (context, purchasesSnapshot) {
                if (salesSnapshot.hasError || purchasesSnapshot.hasError) {
                  return _SurfaceCard(
                    child: _InlineState(
                      icon: Icons.error_outline_rounded,
                      message: 'Recent transactions could not be loaded.',
                      actionLabel: 'Retry',
                      onAction: onRetry,
                    ),
                  );
                }
                if (!salesSnapshot.hasData || !purchasesSnapshot.hasData) {
                  return const _SurfaceCard(child: _LoadingState());
                }
                final entries = <_RecentEntry>[
                  for (final sale in salesSnapshot.data!)
                    _RecentEntry.sale(sale),
                  for (final purchase in purchasesSnapshot.data!)
                    _RecentEntry.purchase(purchase),
                ]..sort((a, b) => b.date.compareTo(a.date));
                final startIndex = math.min(
                  page * _dashboardPageSize,
                  entries.length,
                );
                final endIndex = math.min(
                  startIndex + _dashboardPageSize,
                  entries.length,
                );
                final latest = entries.sublist(startIndex, endIndex);
                final hasNextPage = entries.length > endIndex;
                return _SurfaceCard(
                  child: Column(
                    children: [
                      if (latest.isEmpty)
                        const _InlineState(
                          icon: Icons.receipt_long_outlined,
                          message: 'No sales or purchases recorded yet.',
                        )
                      else
                        for (var index = 0; index < latest.length; index++) ...[
                          if (index > 0) const _Divider(),
                          _RecentTransactionRow(
                            entry: latest[index],
                            onTap: () {
                              final sale = latest[index].sale;
                              if (sale != null) {
                                onOpenSale(sale);
                              } else {
                                onOpenPurchase(latest[index].purchase!);
                              }
                            },
                          ),
                        ],
                      if (page > 0 || hasNextPage) ...[
                        const SizedBox(height: 4),
                        _DashboardPageControls(
                          keyPrefix: 'recent-transactions',
                          currentPage: page,
                          hasNextPage: hasNextPage,
                          onPageChanged: onPageChanged,
                        ),
                      ],
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }
}

class _RecentEntry {
  const _RecentEntry._({required this.date, this.sale, this.purchase});

  factory _RecentEntry.sale(SaleTransaction sale) =>
      _RecentEntry._(date: sale.transactionDate, sale: sale);

  factory _RecentEntry.purchase(PurchaseRecord purchase) =>
      _RecentEntry._(date: purchase.purchaseDate, purchase: purchase);

  final DateTime date;
  final SaleTransaction? sale;
  final PurchaseRecord? purchase;
}

class _RecentTransactionRow extends StatelessWidget {
  const _RecentTransactionRow({required this.entry, required this.onTap});

  final _RecentEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final sale = entry.sale;
    final isSale = sale != null;
    final reference = sale?.transactionNumber ?? entry.purchase!.purchaseNumber;
    final name = isSale
        ? ((sale.customerName?.trim().isNotEmpty ?? false)
              ? sale.customerName!.trim()
              : 'Walk-in customer')
        : entry.purchase!.supplierName;
    final status = isSale
        ? sale.status == SaleStatus.voided
              ? 'Voided'
              : 'Completed | '
                    '${sale.paymentStatus == SalePaymentStatus.paid ? 'Paid' : 'Unpaid'}'
        : entry.purchase!.receivingStatus == PurchaseReceivingStatus.cancelled
        ? 'Cancelled'
        : '${entry.purchase!.receivingStatus.label} | '
              '${entry.purchase!.paymentStatus.label}';
    final amount = isSale ? sale.grandTotal : entry.purchase!.totalPurchaseCost;
    final date = formatMovementDateTime(entry.date);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.ink.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isSale ? Icons.south_west_rounded : Icons.north_east_rounded,
                  color: AppColors.ink,
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reference,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.cardTitle,
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${isSale ? 'Sale' : 'Purchase'} | $name',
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
                      '$date | $status',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    formatPeso(amount),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: isSale ? AppColors.ink : AppColors.ink,
                      fontSize: AppTextSizes.cardTitle,
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    this.actionLabel,
    this.onAction,
    this.trailing,
    this.action,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          margin: const EdgeInsets.only(right: 9),
          decoration: BoxDecoration(
            color: AppColors.taupe,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.sectionHeader,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
        ),
        ?trailing,
        ?action,
        if (actionLabel != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.ink,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(0, 34),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              actionLabel!,
              style: const TextStyle(
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
          ),
      ],
    );
  }
}

class _DashboardPageControls extends StatelessWidget {
  const _DashboardPageControls({
    required this.keyPrefix,
    required this.currentPage,
    required this.hasNextPage,
    required this.onPageChanged,
  });

  final String keyPrefix;
  final int currentPage;
  final bool hasNextPage;
  final ValueChanged<int> onPageChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          key: ValueKey('$keyPrefix-previous-page'),
          tooltip: 'Previous page',
          onPressed: currentPage == 0
              ? null
              : () => onPageChanged(currentPage - 1),
          icon: const Icon(Icons.chevron_left_rounded),
          visualDensity: VisualDensity.compact,
        ),
        Expanded(
          child: Text(
            'Page ${currentPage + 1}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: AppTextSizes.caption,
              fontWeight: AppFontWeights.medium,
            ),
          ),
        ),
        IconButton(
          key: ValueKey('$keyPrefix-next-page'),
          tooltip: 'Next page',
          onPressed: hasNextPage ? () => onPageChanged(currentPage + 1) : null,
          icon: const Icon(Icons.chevron_right_rounded),
          visualDensity: VisualDensity.compact,
        ),
      ],
    );
  }
}

class _SurfaceCard extends StatelessWidget {
  const _SurfaceCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, indent: 58, endIndent: 12, color: AppColors.taupe);
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(24),
    child: Center(
      child: SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          color: AppColors.taupeDeep,
          strokeWidth: 2,
        ),
      ),
    ),
  );
}

class _InlineState extends StatelessWidget {
  const _InlineState({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      children: [
        Icon(icon, color: AppColors.ink, size: 24),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.inkSoft,
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.medium,
            height: 1.4,
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(onPressed: onAction, child: Text(actionLabel!)),
      ],
    ),
  );
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.danger.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          child: Row(
            children: [
              const Icon(
                Icons.cloud_off_rounded,
                color: AppColors.ink,
                size: 17,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Some dashboard data is unavailable.',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                  ),
                ),
              ),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      ),
    );
  }
}
