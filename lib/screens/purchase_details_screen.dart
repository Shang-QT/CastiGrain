import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/purchase.dart';
import '../services/purchase_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_background.dart';
import '../widgets/purchase_widgets.dart';
import '../widgets/subpage_header.dart';

/// Full purchase record with independent receiving and payment actions.
class PurchaseDetailsScreen extends StatefulWidget {
  const PurchaseDetailsScreen({
    super.key,
    required this.purchase,
    required this.purchaseRepository,
  });

  final PurchaseRecord purchase;
  final PurchaseRepository purchaseRepository;

  @override
  State<PurchaseDetailsScreen> createState() => _PurchaseDetailsScreenState();
}

class _PurchaseDetailsScreenState extends State<PurchaseDetailsScreen> {
  late PurchaseRecord _purchase = widget.purchase;
  final _reasonController = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _receive() async {
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Mark as Received?',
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
              'The following sacks will be added to Inventory. This can only '
              'happen once.',
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.medium,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            for (final item in _purchase.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  '${formatSacks(item.quantitySacks)} × '
                  '${item.sackSize.label} · ${item.productName}',
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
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
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.ink,
            ),
            child: const Text('Confirm Received'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await widget.purchaseRepository.receivePurchase(_purchase.id);
      if (!mounted) return;
      _message('Purchase received and inventory updated.');
      Navigator.of(context).pop(true);
    } on PurchaseException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Purchase could not be received.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancel() async {
    _reasonController.clear();
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Cancel this purchase?',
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
              'The purchase will be kept in history as Cancelled. Inventory '
              'will not change.',
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.medium,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reasonController,
              maxLines: 2,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.medium,
              ),
              decoration: purchaseFieldDecoration(hint: 'Reason (optional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep Purchase'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: AppColors.ink,
            ),
            child: const Text('Cancel Purchase'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await widget.purchaseRepository.cancelPurchase(
        purchaseId: _purchase.id,
        reason: _reasonController.text.trim(),
      );
      if (!mounted) return;
      _message('Purchase cancelled. Inventory was not changed.');
      Navigator.of(context).pop(true);
    } on PurchaseException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Purchase could not be cancelled.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _togglePayment() async {
    if (_busy) return;
    final next = _purchase.paymentStatus == PurchasePaymentStatus.paid
        ? PurchasePaymentStatus.unpaid
        : PurchasePaymentStatus.paid;
    setState(() => _busy = true);
    try {
      await widget.purchaseRepository.updatePaymentStatus(
        purchaseId: _purchase.id,
        paymentStatus: next,
      );
      if (!mounted) return;
      setState(() => _purchase = _purchase.copyWith(paymentStatus: next));
      _message(
        next == PurchasePaymentStatus.paid
            ? 'Purchase marked as Paid.'
            : 'Purchase marked as Unpaid.',
      );
    } on PurchaseException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Payment status could not be updated.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final purchase = _purchase;
    final cancelled =
        purchase.receivingStatus == PurchaseReceivingStatus.cancelled;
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
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            iconTheme: const IconThemeData(color: AppColors.ink),
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SubpageHeader(title: 'Purchase Details'),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              purchase.purchaseNumber,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: AppTextSizes.cardTitle,
                                fontWeight: AppFontWeights.bold,
                                letterSpacing: -0.2,
                              ),
                            ),
                          ),
                          PurchaseStatusChip(
                            label: purchase.receivingStatus.label,
                            tone: purchaseReceivingTone(
                              purchase.receivingStatus,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        formatMovementDateTime(purchase.purchaseDate),
                        style: const TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: AppTextSizes.caption,
                          fontWeight: AppFontWeights.regular,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          PurchaseStatusChip(
                            label: purchase.paymentStatus.label,
                            tone: purchasePaymentTone(purchase.paymentStatus),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            formatPeso(purchase.totalPurchaseCost),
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
                const SizedBox(height: 12),
                PurchaseSectionCard(
                  title: 'Supplier',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        purchase.supplierName,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: AppTextSizes.body,
                          fontWeight: AppFontWeights.semiBold,
                        ),
                      ),
                      if (purchase.supplierContactPerson != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Contact: ${purchase.supplierContactPerson}',
                          style: const TextStyle(
                            color: AppColors.inkSoft,
                            fontSize: AppTextSizes.caption,
                            fontWeight: AppFontWeights.regular,
                          ),
                        ),
                      ],
                      if (purchase.supplierPhone != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Phone: ${purchase.supplierPhone}',
                          style: const TextStyle(
                            color: AppColors.inkSoft,
                            fontSize: AppTextSizes.caption,
                            fontWeight: AppFontWeights.regular,
                          ),
                        ),
                      ],
                      if (purchase.supplierAddress != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          purchase.supplierAddress!,
                          style: const TextStyle(
                            color: AppColors.inkSoft,
                            fontSize: AppTextSizes.caption,
                            fontWeight: AppFontWeights.regular,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                PurchaseSectionCard(
                  title: 'Items · ${formatSacks(purchase.totalSacks)}',
                  child: Column(
                    children: [
                      for (
                        var index = 0;
                        index < purchase.items.length;
                        index++
                      )
                        _PurchaseItemRow(
                          item: purchase.items[index],
                          last: index == purchase.items.length - 1,
                        ),
                      const Divider(color: AppColors.taupe, height: 20),
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Total purchase cost',
                              style: TextStyle(
                                color: AppColors.ink,
                                fontSize: AppTextSizes.body,
                                fontWeight: AppFontWeights.semiBold,
                              ),
                            ),
                          ),
                          Text(
                            formatPeso(purchase.totalPurchaseCost),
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
                const SizedBox(height: 12),
                PurchaseSectionCard(
                  title: 'Statuses',
                  child: Column(
                    children: [
                      PurchaseDetailRow(
                        'Status',
                        purchase.receivingStatus.label,
                        valueColor: cancelled
                            ? AppColors.danger
                            : purchase.receivingStatus ==
                                  PurchaseReceivingStatus.received
                            ? AppColors.taupe
                            : AppColors.accent,
                      ),
                      PurchaseDetailRow(
                        'Payment',
                        purchase.paymentStatus.label,
                        valueColor:
                            purchase.paymentStatus == PurchasePaymentStatus.paid
                            ? AppColors.taupe
                            : AppColors.accent,
                      ),
                      if (purchase.receivedAt != null)
                        PurchaseDetailRow(
                          'Received on',
                          formatMovementDateTime(purchase.receivedAt!),
                        ),
                      if (purchase.cancelledAt != null)
                        PurchaseDetailRow(
                          'Cancelled on',
                          formatMovementDateTime(purchase.cancelledAt!),
                        ),
                      if (purchase.cancellationReason != null)
                        PurchaseDetailRow(
                          'Cancellation reason',
                          purchase.cancellationReason!,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _busy ? null : _togglePayment,
                  icon: Icon(
                    purchase.paymentStatus == PurchasePaymentStatus.paid
                        ? Icons.undo_rounded
                        : Icons.check_circle_outline_rounded,
                    size: 18,
                  ),
                  label: Text(
                    purchase.paymentStatus == PurchasePaymentStatus.paid
                        ? 'Mark as Unpaid'
                        : 'Mark as Paid',
                  ),
                ),
                if (purchase.canReceive) ...[
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _busy ? null : _receive,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.ink,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.inventory_rounded, size: 19),
                    label: const Text(
                      'Mark as Received',
                      style: TextStyle(
                        fontSize: AppTextSizes.body,
                        fontWeight: AppFontWeights.semiBold,
                      ),
                    ),
                  ),
                ],
                if (purchase.canCancel) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _cancel,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                      side: BorderSide(
                        color: AppColors.danger.withValues(alpha: 0.45),
                      ),
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    icon: const Icon(
                      Icons.cancel_outlined,
                      size: 18,
                      color: AppColors.ink,
                    ),
                    label: const Text('Cancel Purchase'),
                  ),
                ],
                if (cancelled) ...[
                  const SizedBox(height: 14),
                  const Text(
                    'This purchase is cancelled and never affected inventory.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: AppTextSizes.caption,
                      fontWeight: AppFontWeights.regular,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PurchaseItemRow extends StatelessWidget {
  const _PurchaseItemRow({required this.item, required this.last});

  final PurchaseItem item;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 11),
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
                  '${item.sackSize.label} · ${formatSacks(item.quantitySacks)} '
                  '× ${formatPeso(item.purchaseCostPerSack)}',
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
    );
  }
}
