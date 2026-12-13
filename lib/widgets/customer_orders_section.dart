import 'package:flutter/material.dart';

import '../models/customer_order.dart';
import '../services/customer_order_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_list_controls.dart';
import '../widgets/customer_order_widgets.dart';
import '../widgets/sale_widgets.dart';
import '../screens/customer_order_details_screen.dart';

enum _OrderFilter {
  all('All'),
  pending('Pending'),
  confirmed('Confirmed'),
  rejected('Rejected');

  const _OrderFilter(this.label);

  final String label;
}

/// Incoming customer orders shown on the Sales page.
///
/// Completed orders leave this queue and are available from Sales History.
class CustomerOrdersSection extends StatefulWidget {
  const CustomerOrdersSection({super.key, required this.repository});

  final CustomerOrderRepository repository;

  @override
  State<CustomerOrdersSection> createState() => _CustomerOrdersSectionState();
}

class _CustomerOrdersSectionState extends State<CustomerOrdersSection> {
  late Stream<List<CustomerOrder>> _ordersStream;
  _OrderFilter _filter = _OrderFilter.pending;

  @override
  void initState() {
    super.initState();
    _ordersStream = widget.repository.watchOrders();
  }

  void _retry() {
    setState(() => _ordersStream = widget.repository.watchOrders());
  }

  Future<void> _openOrder(CustomerOrder order) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => CustomerOrderDetailsScreen(
          order: order,
          repository: widget.repository,
        ),
      ),
    );
  }

  String _filterLabel(_OrderFilter filter, Map<_OrderFilter, int> counts) =>
      '${filter.label} (${counts[filter] ?? 0})';

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<CustomerOrder>>(
      stream: _ordersStream,
      builder: (context, snapshot) {
        // Completed orders belong to Sales History, not this queue.
        final orders =
            snapshot.data
                ?.where(
                  (order) => order.status != CustomerOrderStatus.completed,
                )
                .toList() ??
            const <CustomerOrder>[];
        final counts = <_OrderFilter, int>{
          _OrderFilter.all: orders.length,
          _OrderFilter.pending: orders
              .where((order) => order.status == CustomerOrderStatus.pending)
              .length,
          _OrderFilter.confirmed: orders
              .where((order) => order.status == CustomerOrderStatus.confirmed)
              .length,
          _OrderFilter.rejected: orders
              .where((order) => order.status == CustomerOrderStatus.rejected)
              .length,
        };
        final pendingCount = counts[_OrderFilter.pending] ?? 0;
        final filtered = switch (_filter) {
          _OrderFilter.all => orders,
          _OrderFilter.pending =>
            orders
                .where((order) => order.status == CustomerOrderStatus.pending)
                .toList(),
          _OrderFilter.confirmed =>
            orders
                .where((order) => order.status == CustomerOrderStatus.confirmed)
                .toList(),
          _OrderFilter.rejected =>
            orders
                .where((order) => order.status == CustomerOrderStatus.rejected)
                .toList(),
        };

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.taupe,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.storefront_rounded,
                    color: AppColors.ink,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'New Customer Orders',
                        style: TextStyle(
                          color: AppColors.ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Confirm to deduct stock automatically',
                        style: TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                if (pendingCount > 0) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$pendingCount pending',
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                AppFilterButton(
                  key: const ValueKey('orders-filter-button'),
                  tooltip: 'Filter customer orders',
                  isActive: _filter != _OrderFilter.pending,
                  onPressed: () => showAppFilterSheet(
                    context,
                    title: 'Filter orders',
                    sections: [
                      AppFilterSection(
                        label: 'Status',
                        options: [
                          for (final filter in _OrderFilter.values)
                            AppFilterOption(
                              key: ValueKey('orders-filter-${filter.name}'),
                              label: _filterLabel(filter, counts),
                              selected: filter == _filter,
                              onTap: () => setState(() => _filter = filter),
                            ),
                        ],
                      ),
                    ],
                    onReset: () =>
                        setState(() => _filter = _OrderFilter.pending),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              SaleInlineState(
                icon: Icons.error_outline_rounded,
                message: 'Customer orders could not be loaded.',
                action: TextButton(
                  onPressed: _retry,
                  child: const Text('Retry'),
                ),
              )
            else if (!snapshot.hasData)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.inkSoft),
                ),
              )
            else if (filtered.isEmpty)
              SaleInlineState(
                icon: _filter == _OrderFilter.pending
                    ? Icons.inbox_outlined
                    : Icons.receipt_long_outlined,
                message: switch (_filter) {
                  _OrderFilter.all => 'No customer orders yet.',
                  _OrderFilter.pending => 'No pending customer orders.',
                  _OrderFilter.confirmed =>
                    'No confirmed orders waiting to be completed.',
                  _OrderFilter.rejected => 'No rejected customer orders.',
                },
              )
            else
              Column(
                children: [
                  for (final order in filtered) ...[
                    CustomerOrderCard(
                      order: order,
                      onTap: () => _openOrder(order),
                    ),
                    const SizedBox(height: 9),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }
}
