import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/customer_order.dart';
import '../models/sale.dart';
import '../services/customer_order_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_background.dart';
import '../widgets/customer_order_widgets.dart';
import '../widgets/sale_widgets.dart';
import '../widgets/subpage_header.dart';

/// Admin review screen. Submitted product lines are read-only.
class CustomerOrderDetailsScreen extends StatefulWidget {
  const CustomerOrderDetailsScreen({
    super.key,
    required this.order,
    required this.repository,
    this.onConfirmed,
  });

  final CustomerOrder order;
  final CustomerOrderRepository repository;

  /// Called after a pending order is confirmed so the orders queue can show
  /// the confirmed filter when this screen is closed.
  final VoidCallback? onConfirmed;

  @override
  State<CustomerOrderDetailsScreen> createState() =>
      _CustomerOrderDetailsScreenState();
}

class _CustomerOrderDetailsScreenState
    extends State<CustomerOrderDetailsScreen> {
  late CustomerOrder _order = widget.order;
  final _rejectionController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _rejectionController.dispose();
    super.dispose();
  }

  void _message(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _confirmOrder() async {
    if (_busy || !_order.isPending) return;
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Confirm this order?',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.screenTitle,
            fontWeight: AppFontWeights.bold,
          ),
        ),
        content: const Text(
          'Stock for the requested sacks will be deducted immediately when '
          'this order is confirmed.',
          style: TextStyle(
            color: AppColors.inkSoft,
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.medium,
            height: 1.45,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.ink,
            ),
            child: const Text('Confirm order'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final updated = await widget.repository.confirmOrder(_order.id);
      if (!mounted) return;
      setState(() => _order = updated);
      widget.onConfirmed?.call();
      _message('Order confirmed. Stock has been deducted.');
    } on CustomerOrderException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Order could not be confirmed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rejectOrder() async {
    if (_busy || !_order.isPending) return;
    _rejectionController.clear();
    final rejected = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Reject this order?',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.screenTitle,
            fontWeight: AppFontWeights.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'The order will be kept in the record but removed from pending '
              'orders. Stock is not affected.',
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.medium,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rejectionController,
              maxLines: 3,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.medium,
              ),
              decoration: saleInputDecoration(hint: 'Reason (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: AppColors.ink,
            ),
            child: const Text('Reject order'),
          ),
        ],
      ),
    );
    if (rejected != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final updated = await widget.repository.rejectOrder(
        orderId: _order.id,
        reason: _rejectionController.text,
      );
      if (!mounted) return;
      setState(() => _order = updated);
      _message('Order rejected and removed from pending orders.');
    } on CustomerOrderException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Order could not be rejected.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _completeSale() async {
    if (_busy || !_order.isReadyForSale) return;
    final method = await showDialog<SalePaymentMethod>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (context) {
        var selected = SalePaymentMethod.cash;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: const Text(
              'Complete this sale?',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: AppTextSizes.screenTitle,
                fontWeight: AppFontWeights.bold,
              ),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'A completed sale will be recorded and this order will move '
                  'to Sales History. Stock was already deducted when the order '
                  'was confirmed.',
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 14),
                _PaymentChoice(
                  title: 'Cash',
                  selected: selected == SalePaymentMethod.cash,
                  onTap: () =>
                      setDialogState(() => selected = SalePaymentMethod.cash),
                ),
                _PaymentChoice(
                  title: 'Credit',
                  selected: selected == SalePaymentMethod.credit,
                  onTap: () =>
                      setDialogState(() => selected = SalePaymentMethod.credit),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, selected),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.ink,
                ),
                child: const Text('Complete sale'),
              ),
            ],
          ),
        );
      },
    );
    if (method == null || !mounted) return;

    setState(() => _busy = true);
    try {
      final updated = await widget.repository.completeOrder(
        orderId: _order.id,
        paymentMethod: method,
      );
      if (!mounted) return;
      setState(() => _order = updated);
      _message('Sale completed. This order now appears in Sales History.');
    } on CustomerOrderException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'The sale could not be completed.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final order = _order;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.surface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            iconTheme: const IconThemeData(color: AppColors.ink),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 30),
            children: [
              const SubpageHeader(title: 'Customer Order'),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    const SizedBox(height: 6),
                    Text(
                      'Submitted ${formatMovementDateTime(order.createdAt)}',
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.regular,
                      ),
                    ),
                    const SizedBox(height: 10),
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
              ),
              const SizedBox(height: 12),
              SaleSectionCard(
                title: 'Ordered products · ${formatSacks(order.totalSacks)}',
                child: Column(
                  children: [
                    for (final item in order.items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: AppColors.ink.withValues(alpha: 0.08),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.rice_bowl_rounded,
                                size: 17,
                                color: AppColors.ink,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.productName,
                                    style: const TextStyle(
                                      color: AppColors.ink,
                                      fontSize: AppTextSizes.cardTitle,
                                      fontWeight: AppFontWeights.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    '${item.quantitySacks} × '
                                    '${item.sackSize.label} @ '
                                    '${formatPeso(item.pricePerSack)} per sack',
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
                            Text(
                              formatPeso(item.subtotal),
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: AppTextSizes.cardTitle,
                                fontWeight: AppFontWeights.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const Divider(color: AppColors.taupe, height: 20),
                    SaleDetailRow('Order total', formatPeso(order.totalAmount)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SaleSectionCard(
                title: 'Order status',
                child: Column(
                  children: [
                    SaleDetailRow('Status', order.status.label),
                    SaleDetailRow(
                      'Submitted',
                      formatMovementDateTime(order.createdAt),
                    ),
                    if (order.confirmedAt != null)
                      SaleDetailRow(
                        'Confirmed',
                        formatMovementDateTime(order.confirmedAt!),
                      ),
                    if (order.rejectedAt != null)
                      SaleDetailRow(
                        'Rejected',
                        formatMovementDateTime(order.rejectedAt!),
                      ),
                    if (order.rejectionReason != null)
                      SaleDetailRow('Rejection reason', order.rejectionReason!),
                    if (order.completedAt != null)
                      SaleDetailRow(
                        'Completed',
                        formatMovementDateTime(order.completedAt!),
                      ),
                    if (order.saleId != null)
                      SaleDetailRow('Sale record', order.saleId!),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (order.isPending) ...[
                FilledButton.icon(
                  key: const ValueKey('admin-confirm-order'),
                  onPressed: _busy ? null : _confirmOrder,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline_rounded),
                  label: const Text('Confirm Order'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.ink,
                    minimumSize: const Size.fromHeight(50),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const ValueKey('admin-reject-order'),
                  onPressed: _busy ? null : _rejectOrder,
                  icon: const Icon(Icons.cancel_outlined, color: AppColors.ink),
                  label: const Text('Reject Order'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    minimumSize: const Size.fromHeight(50),
                    side: BorderSide(
                      color: AppColors.danger.withValues(alpha: 0.45),
                    ),
                  ),
                ),
              ] else if (order.isConfirmed) ...[
                const Text(
                  'Stock has already been deducted for this order. Complete '
                  'the sale when the customer receives the rice.',
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  key: const ValueKey('admin-complete-order'),
                  onPressed: _busy ? null : _completeSale,
                  icon: _busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.point_of_sale_rounded),
                  label: const Text('Complete Sale'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.ink,
                    minimumSize: const Size.fromHeight(52),
                  ),
                ),
              ] else if (order.isCompleted) ...[
                const Text(
                  'This order is completed and now appears in Sales History. '
                  'Stock was deducted when the order was confirmed.',
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                    height: 1.45,
                  ),
                ),
              ] else ...[
                const Text(
                  'This order was rejected and kept for recordkeeping. It never '
                  'affected inventory.',
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                    height: 1.45,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentChoice extends StatelessWidget {
  const _PaymentChoice({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: AppColors.ink,
              size: 21,
            ),
            const SizedBox(width: 11),
            Text(
              title,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
