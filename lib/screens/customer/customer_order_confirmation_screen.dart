import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/customer_order.dart';
import '../../theme/app_theme.dart';
import '../../utils/inventory_formatters.dart';
import '../../widgets/app_background.dart';

/// Shown after a successful submission and stays visible until New Order.
class CustomerOrderConfirmationScreen extends StatelessWidget {
  const CustomerOrderConfirmationScreen({
    super.key,
    required this.order,
    required this.onNewOrder,
  });

  final CustomerOrder order;
  final VoidCallback onNewOrder;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: AppColors.surface,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: AppBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 56,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: Container(
                                width: 92,
                                height: 92,
                                decoration: BoxDecoration(
                                  color: AppColors.success.withValues(
                                    alpha: 0.12,
                                  ),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.check_rounded,
                                  color: AppColors.success,
                                  size: 54,
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            const Text(
                              'Order Submitted',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.ink,
                                fontSize: AppTextSizes.screenTitle,
                                fontWeight: AppFontWeights.bold,
                                letterSpacing: -0.5,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Your order is pending admin confirmation. '
                              'All orders are for store pickup.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.inkSoft,
                                fontSize: AppTextSizes.body,
                                fontWeight: AppFontWeights.medium,
                              ),
                            ),
                            const SizedBox(height: 26),
                            Container(
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: AppColors.taupe.withValues(alpha: 0.55),
                                ),
                              ),
                              child: Column(
                                children: [
                                  const Text(
                                    'YOUR ORDER REFERENCE',
                                    style: TextStyle(
                                      color: AppColors.inkSoft,
                                      fontSize: AppTextSizes.caption,
                                      fontWeight: AppFontWeights.medium,
                                      letterSpacing: 1.6,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      order.reference,
                                      key: const ValueKey(
                                        'customer-order-reference',
                                      ),
                                      style: const TextStyle(
                                        color: AppColors.ink,
                                        fontSize: AppTextSizes.cardTitle,
                                        fontWeight: AppFontWeights.bold,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  const Divider(color: AppColors.taupe),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      const Expanded(
                                        child: Text(
                                          'Order total',
                                          style: TextStyle(
                                            color: AppColors.inkSoft,
                                            fontSize: AppTextSizes.body,
                                            fontWeight: AppFontWeights.medium,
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
                            const SizedBox(height: 22),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: AppColors.surfaceMuted,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: AppColors.taupe.withValues(alpha: 0.5),
                                ),
                              ),
                              child: const Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.storefront_rounded,
                                    color: AppColors.inkSoft,
                                    size: 24,
                                  ),
                                  SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      'Please present this order reference to '
                                      'store staff. Stock is confirmed when '
                                      'staff process your order.',
                                      style: TextStyle(
                                        color: AppColors.inkSoft,
                                        fontSize: AppTextSizes.body,
                                        fontWeight: AppFontWeights.medium,
                                        height: 1.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 30),
                            FilledButton(
                              key: const ValueKey('customer-new-order'),
                              onPressed: () {
                                onNewOrder();
                                Navigator.of(context)
                                    .popUntil((route) => route.isFirst);
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.accent,
                                foregroundColor: AppColors.ink,
                                minimumSize: const Size.fromHeight(62),
                                textStyle: const TextStyle(
                                  fontSize: AppTextSizes.body,
                                  fontWeight: AppFontWeights.semiBold,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(19),
                                ),
                              ),
                              child: const Text('New Order'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
