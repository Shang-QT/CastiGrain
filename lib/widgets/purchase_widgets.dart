import 'package:flutter/material.dart';

import '../models/purchase.dart';
import '../theme/app_theme.dart';

enum PurchaseChipTone { sage, accent, danger, muted }

class PurchaseStatusChip extends StatelessWidget {
  const PurchaseStatusChip({
    super.key,
    required this.label,
    required this.tone,
  });

  final String label;
  final PurchaseChipTone tone;

  @override
  Widget build(BuildContext context) {
    final color = switch (tone) {
      PurchaseChipTone.sage => AppColors.success,
      PurchaseChipTone.accent => AppColors.accentInk,
      PurchaseChipTone.danger => AppColors.danger,
      PurchaseChipTone.muted => AppColors.inkSoft,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: AppTextSizes.caption,
          fontWeight: AppFontWeights.medium,
        ),
      ),
    );
  }
}

PurchaseChipTone purchaseReceivingTone(PurchaseReceivingStatus status) =>
    switch (status) {
      PurchaseReceivingStatus.pendingReceipt => PurchaseChipTone.accent,
      PurchaseReceivingStatus.received => PurchaseChipTone.sage,
      PurchaseReceivingStatus.cancelled => PurchaseChipTone.danger,
    };

PurchaseChipTone purchasePaymentTone(PurchasePaymentStatus status) =>
    status == PurchasePaymentStatus.paid
    ? PurchaseChipTone.sage
    : PurchaseChipTone.accent;

class PurchaseSectionCard extends StatelessWidget {
  const PurchaseSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.trailing,
  });

  final String title;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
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
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class PurchaseDetailRow extends StatelessWidget {
  const PurchaseDetailRow(
    this.label,
    this.value, {
    super.key,
    this.valueColor = AppColors.ink,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.caption,
                fontWeight: AppFontWeights.regular,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor,
                fontSize: AppTextSizes.caption,
                fontWeight: AppFontWeights.medium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

InputDecoration purchaseFieldDecoration({
  String? hint,
  String? label,
  String? errorText,
  String? helperText,
  Widget? suffixIcon,
  bool enabled = true,
}) {
  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );

  return InputDecoration(
    hintText: hint,
    labelText: label,
    hintStyle: TextStyle(
      color: AppColors.inkSoft.withValues(alpha: enabled ? 0.9 : 0.45),
      fontSize: AppTextSizes.body,
      fontWeight: AppFontWeights.medium,
    ),
    labelStyle: TextStyle(
      color: AppColors.inkSoft.withValues(alpha: enabled ? 1 : 0.5),
      fontSize: AppTextSizes.body,
      fontWeight: AppFontWeights.medium,
    ),
    filled: true,
    fillColor: enabled ? AppColors.surface : AppColors.surfaceMuted,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
    suffixIcon: suffixIcon,
    errorText: errorText,
    helperText: helperText,
    helperMaxLines: 2,
    helperStyle: const TextStyle(
      color: AppColors.inkSoft,
      fontSize: AppTextSizes.caption,
      fontWeight: AppFontWeights.regular,
      height: 1.35,
    ),
    errorMaxLines: 2,
    errorStyle: const TextStyle(
      color: AppColors.danger,
      fontSize: AppTextSizes.caption,
      fontWeight: AppFontWeights.medium,
    ),
    border: border(AppColors.border, 1),
    enabledBorder: border(AppColors.border, 1),
    disabledBorder: border(AppColors.border, 1),
    focusedBorder: border(AppColors.ink, 1.4),
    errorBorder: border(AppColors.danger, 1.4),
    focusedErrorBorder: border(AppColors.danger, 1.8),
  );
}

const TextStyle purchaseFieldTextStyle = TextStyle(
  color: AppColors.ink,
  fontSize: AppTextSizes.body,
  fontWeight: AppFontWeights.semiBold,
);
