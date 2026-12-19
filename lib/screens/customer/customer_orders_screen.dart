import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/app_user.dart';
import '../../models/customer_order.dart';
import '../../services/customer_order_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/inventory_formatters.dart';
import '../../widgets/app_background.dart';
import '../../widgets/customer_order_widgets.dart';
import '../../widgets/sale_widgets.dart';

/// Read-only order history for the signed-in customer.
///
/// The repository query is scoped to [user.uid] and the Firestore rules also
/// restrict the list to the account owner's documents.
class CustomerOrdersScreen extends StatefulWidget {
  const CustomerOrdersScreen({
    super.key,
    required this.user,
    required this.repository,
  });

  final AppUser user;
  final CustomerOrderRepository repository;

  @override
  State<CustomerOrdersScreen> createState() => _CustomerOrdersScreenState();
}

class _CustomerOrdersScreenState extends State<CustomerOrdersScreen> {
  static const int _pageSize = 10;

  late Stream<List<CustomerOrder>> _ordersStream;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _ordersStream = widget.repository.watchCustomerOrders(widget.user.uid);
  }

  @override
  void didUpdateWidget(covariant CustomerOrdersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.user.uid != widget.user.uid) {
      _ordersStream = widget.repository.watchCustomerOrders(widget.user.uid);
    }
  }

  void _retry() {
    setState(() {
      _ordersStream = widget.repository.watchCustomerOrders(widget.user.uid);
    });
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 14, 18, 10),
                  child: _OrdersHeader(),
                ),
                Expanded(
                  child: StreamBuilder<List<CustomerOrder>>(
                    stream: _ordersStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return SaleInlineState(
                          icon: Icons.error_outline_rounded,
                          message: 'Your orders could not be loaded.',
                          action: TextButton(
                            onPressed: _retry,
                            child: const Text('Try Again'),
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.inkSoft,
                          ),
                        );
                      }
                      final orders = snapshot.data!;
                      if (orders.isEmpty) {
                        return const SaleInlineState(
                          icon: Icons.receipt_long_outlined,
                          message:
                              'You have not submitted any orders yet.\n'
                              'Orders you place will appear here.',
                        );
                      }
                      final pageCount = (orders.length / _pageSize).ceil();
                      final currentPage = _currentPage >= pageCount
                          ? pageCount - 1
                          : _currentPage;
                      final pageOrders = orders
                          .skip(currentPage * _pageSize)
                          .take(_pageSize)
                          .toList();
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 112),
                        children: [
                          for (var i = 0; i < pageOrders.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            _CustomerOrderHistoryCard(
                              key: ValueKey(
                                'customer-order-${pageOrders[i].id}',
                              ),
                              order: pageOrders[i],
                            ),
                          ],
                          if (pageCount > 1) ...[
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                IconButton(
                                  key: const ValueKey('orders-previous-page'),
                                  tooltip: 'Previous page',
                                  onPressed: currentPage == 0
                                      ? null
                                      : () => setState(
                                          () => _currentPage = currentPage - 1,
                                        ),
                                  icon: const Icon(Icons.chevron_left_rounded),
                                ),
                                Expanded(
                                  child: Text(
                                    'Page ${currentPage + 1} of $pageCount',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppColors.inkSoft,
                                      fontSize: AppTextSizes.caption,
                                      fontWeight: AppFontWeights.medium,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  key: const ValueKey('orders-next-page'),
                                  tooltip: 'Next page',
                                  onPressed: currentPage >= pageCount - 1
                                      ? null
                                      : () => setState(
                                          () => _currentPage = currentPage + 1,
                                        ),
                                  icon: const Icon(Icons.chevron_right_rounded),
                                ),
                              ],
                            ),
                          ],
                        ],
                      );
                    },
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

class _OrdersHeader extends StatelessWidget {
  const _OrdersHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            color: AppColors.taupe,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.receipt_long_rounded,
            color: AppColors.ink,
            size: 22,
          ),
        ),
        const SizedBox(width: 11),
        const Expanded(
          child: Text(
            'My Orders',
            style: TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.screenTitle,
              fontWeight: AppFontWeights.bold,
              letterSpacing: -0.5,
            ),
          ),
        ),
      ],
    );
  }
}

class _CustomerOrderHistoryCard extends StatefulWidget {
  const _CustomerOrderHistoryCard({super.key, required this.order});

  final CustomerOrder order;

  @override
  State<_CustomerOrderHistoryCard> createState() =>
      _CustomerOrderHistoryCardState();
}

class _CustomerOrderHistoryCardState extends State<_CustomerOrderHistoryCard> {
  static const int _collapsedItemCount = 3;

  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    final hasMoreItems = order.items.length > _collapsedItemCount;
    final visibleItems = _expanded
        ? order.items
        : order.items.take(_collapsedItemCount);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  order.reference,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.cardTitle,
                    fontWeight: AppFontWeights.bold,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
              CustomerOrderStatusChip(status: order.status),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Submitted ${formatMovementDateTime(order.createdAt)}',
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: AppTextSizes.caption,
              fontWeight: AppFontWeights.regular,
            ),
          ),
          const SizedBox(height: 12),
          for (final item in visibleItems)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      item.productName,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.body,
                        fontWeight: AppFontWeights.semiBold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${item.quantitySacks} × ${item.sackSize.label}',
                    style: const TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: AppTextSizes.caption,
                      fontWeight: AppFontWeights.regular,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 76,
                    child: Text(
                      formatPeso(item.subtotal),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.regular,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (hasMoreItems)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: ValueKey('order-view-more-${order.id}'),
                onPressed: () => setState(() => _expanded = !_expanded),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.taupeDeep,
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                child: Text(_expanded ? 'View less' : 'View more'),
              ),
            ),
          const Divider(color: AppColors.border, height: 18),
          Row(
            children: [
              const Icon(
                Icons.storefront_rounded,
                size: 15,
                color: AppColors.inkSoft,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Store pickup',
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.regular,
                  ),
                ),
              ),
              Text(
                formatPeso(order.totalAmount),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: AppTextSizes.cardTitle,
                  fontWeight: AppFontWeights.bold,
                ),
              ),
            ],
          ),
          if (order.rejectionReason != null) ...[
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'Reason: ${order.rejectionReason}',
                style: const TextStyle(
                  color: AppColors.danger,
                  fontSize: AppTextSizes.caption,
                  fontWeight: AppFontWeights.medium,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
