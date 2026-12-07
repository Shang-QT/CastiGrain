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
      PurchaseChipTone.sage => AppColors.sage,
      PurchaseChipTone.accent => AppColors.accent,
      PurchaseChipTone.danger => AppColors.danger,
      PurchaseChipTone.muted => AppColors.mist,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 9,
          fontWeight: FontWeight.w700,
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
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.1)),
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
                    color: AppColors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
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
    this.valueColor = AppColors.white,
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
              style: const TextStyle(color: AppColors.mist, fontSize: 11),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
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
      color: AppColors.navy.withValues(alpha: enabled ? 0.55 : 0.35),
      fontSize: 13,
    ),
    labelStyle: TextStyle(
      color: AppColors.navy.withValues(alpha: enabled ? 0.7 : 0.4),
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
    filled: true,
    fillColor: enabled
        ? AppColors.sage
        : AppColors.sage.withValues(alpha: 0.55),
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
    suffixIcon: suffixIcon,
    errorText: errorText,
    helperText: helperText,
    helperMaxLines: 2,
    helperStyle: const TextStyle(
      color: AppColors.mist,
      fontSize: 10.5,
      height: 1.35,
    ),
    errorMaxLines: 2,
    errorStyle: const TextStyle(
      color: AppColors.danger,
      fontSize: 10.5,
      fontWeight: FontWeight.w600,
    ),
    border: border(AppColors.navy.withValues(alpha: 0.16), 1),
    enabledBorder: border(AppColors.navy.withValues(alpha: 0.16), 1),
    disabledBorder: border(AppColors.navy.withValues(alpha: 0.1), 1),
    focusedBorder: border(AppColors.accentDeep, 1.6),
    errorBorder: border(AppColors.danger, 1.4),
    focusedErrorBorder: border(AppColors.danger, 1.8),
  );
}

const TextStyle purchaseFieldTextStyle = TextStyle(
  color: AppColors.navy,
  fontSize: 14,
  fontWeight: FontWeight.w700,
);
