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
  late Stream<List<CustomerOrder>> _ordersStream;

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
                      return ListView.separated(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 28),
                        itemCount: orders.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) =>
                            _CustomerOrderHistoryCard(order: orders[index]),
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
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.taupeSoft,
            borderRadius: BorderRadius.circular(11),
          ),
          child: const Icon(
            Icons.receipt_long_rounded,
            color: AppColors.ink,
            size: 22,
          ),
        ),
        const SizedBox(width: 11),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'My Orders',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Store pickup only · submitted orders are read-only',
                style: TextStyle(color: AppColors.inkSoft, fontSize: 11.5),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CustomerOrderHistoryCard extends StatelessWidget {
  const _CustomerOrderHistoryCard({required this.order});

  final CustomerOrder order;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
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
            style: const TextStyle(color: AppColors.inkSoft, fontSize: 10.5),
          ),
          const SizedBox(height: 12),
          for (final item in order.items)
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
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${item.quantitySacks} × ${item.sackSize.label}',
                    style: const TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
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
                        fontSize: 11.5,
                      ),
                    ),
                  ),
                ],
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
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 10.5),
                ),
              ),
              Text(
                formatPeso(order.totalAmount),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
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
                  fontSize: 10.5,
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
