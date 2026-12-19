import 'package:flutter/material.dart';

import '../models/customer_order.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import 'sale_widgets.dart';

Color customerOrderStatusColor(CustomerOrderStatus status) => switch (status) {
  CustomerOrderStatus.pending => AppColors.accentInk,
  CustomerOrderStatus.confirmed => AppColors.success,
  CustomerOrderStatus.rejected => AppColors.danger,
  CustomerOrderStatus.completed => AppColors.inkSoft,
};

class CustomerOrderStatusChip extends StatelessWidget {
  const CustomerOrderStatusChip({super.key, required this.status});

  final CustomerOrderStatus status;

  @override
  Widget build(BuildContext context) => SaleStatusChip(
    label: status.label,
    color: customerOrderStatusColor(status),
  );
}

class CustomerOrderCard extends StatelessWidget {
  const CustomerOrderCard({
    super.key,
    required this.order,
    required this.onTap,
  });

  final CustomerOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      order.isPending
                          ? Icons.pending_actions_rounded
                          : Icons.receipt_long_rounded,
                      color: AppColors.ink,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          order.reference,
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
                          formatMovementDateTime(order.createdAt),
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
                  CustomerOrderStatusChip(status: order.status),
                ],
              ),
              const SizedBox(height: 11),
              for (final item in order.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.productName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: AppTextSizes.body,
                            fontWeight: AppFontWeights.semiBold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${item.quantitySacks} × ${item.sackSize.label} '
                        '@ ${formatPeso(item.pricePerSack)}',
                        style: const TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: AppTextSizes.caption,
                          fontWeight: AppFontWeights.regular,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${order.items.length} '
                      '${order.items.length == 1 ? 'product' : 'products'} · '
                      '${formatSacks(order.totalSacks)}',
                      style: const TextStyle(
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
            ],
          ),
        ),
      ),
    );
  }
}
