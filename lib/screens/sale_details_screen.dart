import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/sale.dart';
import '../services/sales_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_background.dart';
import '../widgets/sale_widgets.dart';
import '../widgets/subpage_header.dart';

class SaleDetailsScreen extends StatefulWidget {
  const SaleDetailsScreen({
    super.key,
    required this.sale,
    required this.salesRepository,
  });

  final SaleTransaction sale;
  final SalesRepository salesRepository;

  @override
  State<SaleDetailsScreen> createState() => _SaleDetailsScreenState();
}

class _SaleDetailsScreenState extends State<SaleDetailsScreen> {
  final _voidReasonController = TextEditingController();
  bool _voiding = false;

  @override
  void dispose() {
    _voidReasonController.dispose();
    super.dispose();
  }

  Future<void> _voidSale() async {
    _voidReasonController.clear();
    final reason = await showDialog<String>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Void this sale?',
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
              'Inventory will be restored and the receivable reversed. This cannot be undone.',
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.medium,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _voidReasonController,
              maxLines: 3,
              decoration: saleInputDecoration(hint: 'Required reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (_voidReasonController.text.trim().isEmpty) return;
              Navigator.pop(context, _voidReasonController.text.trim());
            },
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: AppColors.surface,
            ),
            child: const Text('Void sale'),
          ),
        ],
      ),
    );
    if (reason == null || !mounted) return;

    setState(() => _voiding = true);
    try {
      await widget.salesRepository.voidSale(
        saleId: widget.sale.id,
        reason: reason,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sale voided and stock restored.')),
        );
        Navigator.of(context).pop();
      }
    } on SalesException catch (error) {
      _showError(error.message);
    } on FirebaseException catch (error) {
      _showError(error.message ?? 'Sale could not be voided.');
    } finally {
      if (mounted) setState(() => _voiding = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    final isVoided = sale.status == SaleStatus.voided;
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
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
            children: [
              const SubpageHeader(title: 'Sale Details'),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            sale.transactionNumber,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: AppTextSizes.cardTitle,
                              fontWeight: AppFontWeights.bold,
                              letterSpacing: -0.2,
                            ),
                          ),
                        ),
                        SaleStatusChip(
                          label: isVoided ? 'Voided' : 'Completed',
                          color: isVoided
                              ? AppColors.danger
                              : AppColors.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      formatMovementDateTime(sale.transactionDate),
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.regular,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        SaleStatusChip(
                          label: sale.paymentStatus == SalePaymentStatus.paid
                              ? 'Paid'
                              : 'Unpaid',
                          color: sale.paymentStatus == SalePaymentStatus.paid
                              ? AppColors.success
                              : AppColors.accentInk,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          formatPeso(sale.grandTotal),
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
              SaleSectionCard(
                title: 'Items · ${formatSacks(sale.totalSacks)}',
                child: Column(
                  children: [
                    for (final item in sale.items)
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
                                    '${item.sackSize.label} · '
                                    '${formatSacks(item.quantitySacks)} × '
                                    '${formatPeso(item.pricePerSack)}',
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
                    SaleDetailRow('Grand total', formatPeso(sale.grandTotal)),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SaleSectionCard(
                title: 'Statuses',
                child: Column(
                  children: [
                    SaleDetailRow('Status', isVoided ? 'Voided' : 'Completed'),
                    SaleDetailRow(
                      'Payment method',
                      sale.paymentMethod == SalePaymentMethod.cash
                          ? 'Cash'
                          : 'Credit',
                    ),
                    SaleDetailRow(
                      'Payment',
                      sale.paymentStatus == SalePaymentStatus.paid
                          ? 'Paid'
                          : 'Unpaid',
                    ),
                    if (sale.paymentStatus == SalePaymentStatus.unpaid)
                      SaleDetailRow(
                        'Receivable',
                        formatPeso(isVoided ? 0 : sale.receivableAmount),
                      ),
                    if (isVoided && sale.voidReason != null)
                      SaleDetailRow('Void reason', sale.voidReason!),
                  ],
                ),
              ),
              if (!isVoided) ...[
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _voiding ? null : _voidSale,
                  icon: _voiding
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.block_rounded, color: AppColors.ink),
                  label: const Text('Void sale'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    minimumSize: const Size.fromHeight(48),
                    side: BorderSide(
                      color: AppColors.danger.withValues(alpha: 0.45),
                    ),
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
