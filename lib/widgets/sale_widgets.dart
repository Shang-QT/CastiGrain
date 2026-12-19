import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class SaleSectionCard extends StatelessWidget {
  const SaleSectionCard({super.key, required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.sectionHeader,
            fontWeight: AppFontWeights.semiBold,
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

class SaleStatusChip extends StatelessWidget {
  const SaleStatusChip({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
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

class SaleInlineState extends StatelessWidget {
  const SaleInlineState({
    super.key,
    required this.icon,
    required this.message,
    this.action,
    this.iconColor = AppColors.inkSoft,
  });

  final IconData icon;
  final String message;
  final Widget? action;
  final Color iconColor;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        Icon(icon, size: 26, color: iconColor),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.inkSoft,
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.medium,
          ),
        ),
        ?action,
      ],
    ),
  );
}

class SaleStageIntro extends StatelessWidget {
  const SaleStageIntro({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.description,
  });

  final String eyebrow;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        eyebrow,
        style: const TextStyle(
          color: AppColors.inkSoft,
          fontSize: AppTextSizes.caption,
          fontWeight: AppFontWeights.medium,
          letterSpacing: 1.5,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        title,
        style: const TextStyle(
          color: AppColors.ink,
          fontSize: AppTextSizes.screenTitle,
          fontWeight: AppFontWeights.bold,
          letterSpacing: -0.5,
        ),
      ),
      const SizedBox(height: 5),
      Text(
        description,
        style: const TextStyle(
          color: AppColors.inkSoft,
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.medium,
          height: 1.4,
        ),
      ),
    ],
  );
}

class SaleDetailRow extends StatelessWidget {
  const SaleDetailRow(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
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
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.caption,
              fontWeight: AppFontWeights.medium,
            ),
          ),
        ),
      ],
    ),
  );
}

InputDecoration saleInputDecoration({String? hint}) => InputDecoration(
  hintText: hint,
  hintStyle: const TextStyle(
    color: AppColors.inkSoft,
    fontSize: AppTextSizes.body,
    fontWeight: AppFontWeights.medium,
  ),
  filled: true,
  fillColor: AppColors.surface,
  contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.border),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.border),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.ink, width: 1.4),
  ),
);
