import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/product.dart';
import '../theme/app_theme.dart';
import 'app_background.dart';

/// Shared scrollable shell for the inventory sub-pages.
class InventoryPageScaffold extends StatelessWidget {
  const InventoryPageScaffold({
    super.key,
    required this.children,
    this.floatingActionButton,
  });

  final List<Widget> children;
  final Widget? floatingActionButton;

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
          floatingActionButton: floatingActionButton,
          body: SafeArea(
            bottom: false,
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 36),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Back button and page heading used by Add, Edit, Details and Adjustment.
class InventoryPageHeader extends StatelessWidget {
  const InventoryPageHeader({
    super.key,
    this.eyebrow,
    required this.title,
    required this.onBack,
    this.trailing,
  });

  final String? eyebrow;
  final String title;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          onPressed: onBack,
          tooltip: 'Back',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surfaceMuted,
            foregroundColor: AppColors.ink,
            fixedSize: const Size(42, 42),
            shape: const CircleBorder(),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(Icons.arrow_back_rounded, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) ...[
                Text(
                  eyebrow!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.inkSoft.withValues(alpha: 0.9),
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.medium,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: AppTextSizes.screenTitle,
                  fontWeight: AppFontWeights.bold,
                  letterSpacing: -0.5,
                  height: 1.15,
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

class InventorySectionLabel extends StatelessWidget {
  const InventorySectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: AppTextSizes.sectionHeader,
        fontWeight: AppFontWeights.semiBold,
        letterSpacing: 0.4,
      ),
    );
  }
}

/// Compact, flat header used by the Edit and Adjust sub-pages.
///
/// The back affordance is kept because these pages are pushed on top of the
/// inventory detail view, but the eyebrow, subtitle, and large heading are
/// intentionally omitted to match the Add Product layout.
class InventorySubPageHeader extends StatelessWidget {
  const InventorySubPageHeader({
    super.key,
    required this.title,
    required this.onBack,
  });

  final String title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onBack,
          tooltip: 'Back',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surfaceMuted,
            foregroundColor: AppColors.ink,
            fixedSize: const Size(38, 38),
            shape: const CircleBorder(),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(Icons.arrow_back_rounded, size: 18),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.screenTitle,
              fontWeight: AppFontWeights.bold,
              letterSpacing: -0.5,
              height: 1.15,
            ),
          ),
        ),
      ],
    );
  }
}

/// Title-only page header used by the flat inventory sub-pages.
class InventoryPageTitle extends StatelessWidget {
  const InventoryPageTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: AppTextSizes.screenTitle,
        fontWeight: AppFontWeights.bold,
        letterSpacing: -0.5,
        height: 1.1,
      ),
    );
  }
}

/// Section heading for flat forms. No surrounding card is used.
class InventoryFormHeading extends StatelessWidget {
  const InventoryFormHeading(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return InventorySectionLabel(title);
  }
}

class InventoryFieldLabel extends StatelessWidget {
  const InventoryFieldLabel(this.text, {super.key, this.isOptional = false});

  final String text;
  final bool isOptional;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.semiBold,
                letterSpacing: 0.1,
              ),
            ),
          ),
          if (isOptional) ...[
            const SizedBox(width: 6),
            Text(
              'optional',
              style: TextStyle(
                color: AppColors.inkSoft.withValues(alpha: 0.85),
                fontSize: AppTextSizes.caption,
                fontWeight: AppFontWeights.regular,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

InputDecoration inventoryFieldDecoration({
  required String hint,
  bool enabled = true,
  IconData? prefixIcon,
  Widget? suffixIcon,
  String? helperText,
}) {
  OutlineInputBorder border(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      color: AppColors.inkSoft.withValues(alpha: enabled ? 0.9 : 0.45),
      fontSize: AppTextSizes.body,
      fontWeight: AppFontWeights.medium,
    ),
    filled: true,
    fillColor: enabled ? AppColors.surface : AppColors.surfaceMuted,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
    prefixIcon: prefixIcon == null
        ? null
        : Icon(prefixIcon, size: 19, color: AppColors.ink),
    prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    suffixIcon: suffixIcon,
    suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
    border: border(AppColors.border, 1),
    enabledBorder: border(AppColors.border, 1),
    disabledBorder: border(AppColors.border, 1),
    focusedBorder: border(AppColors.ink, 1.4),
    errorBorder: border(AppColors.danger, 1.4),
    focusedErrorBorder: border(AppColors.danger, 1.8),
    errorMaxLines: 2,
    helperText: helperText,
    helperStyle: const TextStyle(
      color: AppColors.inkSoft,
      fontSize: AppTextSizes.caption,
      fontWeight: AppFontWeights.regular,
      height: 1.4,
    ),
    errorStyle: const TextStyle(
      color: AppColors.danger,
      fontSize: AppTextSizes.caption,
      fontWeight: AppFontWeights.medium,
      height: 1.4,
    ),
  );
}

const TextStyle inventoryFieldTextStyle = TextStyle(
  color: AppColors.ink,
  fontSize: AppTextSizes.body,
  fontWeight: AppFontWeights.semiBold,
  letterSpacing: 0.1,
);

class InventoryChoiceChip extends StatelessWidget {
  const InventoryChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final foreground = selected ? AppColors.ink : AppColors.inkSoft;
    return Material(
      color: selected ? AppColors.accent : AppColors.taupeSoft,
      borderRadius: BorderRadius.circular(13),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(13)),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 15, color: AppColors.ink),
                  const SizedBox(width: 6),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontSize: AppTextSizes.body,
                    fontWeight: selected
                        ? AppFontWeights.semiBold
                        : AppFontWeights.medium,
                    letterSpacing: 0.1,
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

class InventoryPrimaryButton extends StatelessWidget {
  const InventoryPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.loadingLabel = 'Saving...',
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final String loadingLabel;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: isLoading ? null : onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.ink,
        disabledBackgroundColor: AppColors.accent.withValues(alpha: 0.55),
        disabledForegroundColor: AppColors.ink.withValues(alpha: 0.8),
        elevation: 0,
        minimumSize: const Size.fromHeight(52),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.semiBold,
          letterSpacing: 0.1,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(17)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: isLoading
            ? Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(loadingLabel),
                ],
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 19),
                    const SizedBox(width: 8),
                  ],
                  Text(label),
                ],
              ),
      ),
    );
  }
}

class InventorySecondaryButton extends StatelessWidget {
  const InventorySecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.danger = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final foreground = danger ? AppColors.danger : AppColors.ink;
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: foreground,
        side: BorderSide(
          color: danger
              ? AppColors.danger.withValues(alpha: 0.45)
              : AppColors.border,
        ),
        minimumSize: const Size.fromHeight(48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: const TextStyle(
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.semiBold,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 17, color: AppColors.ink),
              const SizedBox(width: 7),
            ],
            Text(label),
          ],
        ),
      ),
    );
  }
}

class InventoryStatusPill extends StatelessWidget {
  const InventoryStatusPill({
    super.key,
    required this.status,
    this.archived = false,
  });

  final ProductStockStatus status;
  final bool archived;

  @override
  Widget build(BuildContext context) {
    final (label, background, foreground) = archived
        ? (
            'Archived',
            AppColors.ink.withValues(alpha: 0.14),
            AppColors.ink.withValues(alpha: 0.68),
          )
        : switch (status) {
            ProductStockStatus.inStock => (
              'In Stock',
              AppColors.success.withValues(alpha: 0.12),
              AppColors.success,
            ),
            ProductStockStatus.lowStock => (
              'Low Stock',
              AppColors.accent,
              AppColors.ink,
            ),
            ProductStockStatus.outOfStock => (
              'Out of Stock',
              AppColors.surfaceMuted,
              AppColors.danger,
            ),
          };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: 0.65),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontSize: AppTextSizes.caption,
              fontWeight: AppFontWeights.medium,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class InventorySurfaceCard extends StatelessWidget {
  const InventorySurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(15),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: child,
    );
  }
}

class InventoryFormSection extends StatelessWidget {
  const InventoryFormSection({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return InventorySurfaceCard(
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
}

class InventoryLoadingState extends StatelessWidget {
  const InventoryLoadingState({
    super.key,
    this.message = 'Loading inventory...',
  });

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(
            width: 26,
            height: 26,
            child: CircularProgressIndicator(
              strokeWidth: 2.5,
              color: AppColors.inkSoft,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: AppTextSizes.body,
              fontWeight: AppFontWeights.medium,
            ),
          ),
        ],
      ),
    );
  }
}

class InventoryErrorState extends StatelessWidget {
  const InventoryErrorState({
    super.key,
    required this.message,
    required this.onRetry,
  });

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.cloud_off_rounded, size: 28, color: AppColors.ink),
          const SizedBox(height: 10),
          const Text(
            'Unable to load inventory',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.sectionHeader,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: AppTextSizes.body,
              fontWeight: AppFontWeights.medium,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: onRetry,
            style: TextButton.styleFrom(foregroundColor: AppColors.ink),
            icon: const Icon(Icons.refresh_rounded, size: 17),
            label: const Text(
              'Try again',
              style: TextStyle(
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class InventoryEmptyState extends StatelessWidget {
  const InventoryEmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.inventory_2_outlined,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 26, color: AppColors.ink),
          const SizedBox(height: 8),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.sectionHeader,
              fontWeight: AppFontWeights.semiBold,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: AppTextSizes.body,
              fontWeight: AppFontWeights.medium,
            ),
          ),
        ],
      ),
    );
  }
}
