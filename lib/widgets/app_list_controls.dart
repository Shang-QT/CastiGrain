import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Page title row used by list screens.
///
/// Matches the Inventory page title so Purchases and Sales keep the same
/// spacing, typography, and primary action placement.
class AppPageTitle extends StatelessWidget {
  const AppPageTitle({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: AppTextSizes.screenTitle,
                fontWeight: AppFontWeights.bold,
                letterSpacing: -0.5,
                height: 1.15,
              ),
            ),
          ),
          if (action != null) ...[const SizedBox(width: 10), action!],
        ],
      ),
    );
  }
}

/// Accent primary action used beside a page title.
class AppPageAction extends StatelessWidget {
  const AppPageAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18, color: AppColors.ink),
      label: Text(label),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.ink,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        minimumSize: const Size(0, 44),
        textStyle: const TextStyle(
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.semiBold,
        ),
      ),
    );
  }
}

/// Search field used by list screens.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    required this.hintText,
    required this.onChanged,
    this.fieldKey,
  });

  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String> onChanged;
  final Key? fieldKey;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: fieldKey,
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      cursorColor: AppColors.ink,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: AppTextSizes.body,
        fontWeight: AppFontWeights.medium,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(vertical: 14),
        hintStyle: const TextStyle(
          color: AppColors.inkSoft,
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.medium,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          size: 20,
          color: AppColors.ink,
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 44),
        border: _border(),
        enabledBorder: _border(),
        focusedBorder: _border(color: AppColors.ink, width: 1.4),
      ),
    );
  }

  OutlineInputBorder _border({Color? color, double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color ?? AppColors.border, width: width),
    );
  }
}

/// Square filter button used beside [AppSearchField].
///
/// Tapping it opens [showAppFilterSheet], matching the customer catalog's
/// filter button instead of a small popup menu.
class AppFilterButton extends StatelessWidget {
  const AppFilterButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
    this.isActive = false,
    this.height = 50,
  });

  final String tooltip;
  final VoidCallback onPressed;
  final bool isActive;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppColors.ink.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 50,
            height: height,
            child: Stack(
              alignment: Alignment.center,
              children: [
                const Icon(
                  Icons.filter_list_rounded,
                  color: AppColors.ink,
                  size: 21,
                ),
                if (isActive)
                  Positioned(
                    top: 9,
                    right: 9,
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        color: AppColors.accent,
                        shape: BoxShape.circle,
                      ),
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

/// A single selectable choice inside [showAppFilterSheet].
class AppFilterOption {
  const AppFilterOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.key,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Key? key;
}

typedef AppFilterSectionBuilder = Widget Function(
  BuildContext context,
  VoidCallback rebuildSheet,
);

/// A labelled group of [AppFilterOption]s inside [showAppFilterSheet].
///
/// Supply either [options] or a custom [builder] for controls that need to
/// stay inside the sheet while they are edited.
class AppFilterSection {
  const AppFilterSection({
    required this.label,
    this.options = const [],
    this.builder,
  });

  final String label;
  final List<AppFilterOption> options;
  final AppFilterSectionBuilder? builder;
}

/// Bottom sheet shared by every admin list filter.
///
/// Mirrors the customer catalog filter sheet: rounded top, grabber, reset
/// action, and pill-shaped options grouped by section.
Future<void> showAppFilterSheet(
  BuildContext context, {
  required String title,
  required List<AppFilterSection> sections,
  VoidCallback? onReset,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setSheetState) {
          return Container(
            decoration: const BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 42,
                        height: 5,
                        decoration: BoxDecoration(
                          color: AppColors.taupe,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              color: AppColors.ink,
                              fontSize: AppTextSizes.screenTitle,
                              fontWeight: AppFontWeights.bold,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        if (onReset != null)
                          TextButton(
                            onPressed: () {
                              onReset();
                              Navigator.of(sheetContext).pop();
                            },
                            child: const Text('Reset'),
                          ),
                      ],
                    ),
                    for (final section in sections) ...[
                      const SizedBox(height: 6),
                      Text(
                        section.label,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: AppTextSizes.sectionHeader,
                          fontWeight: AppFontWeights.semiBold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (section.builder != null)
                        section.builder!(context, () => setSheetState(() {}))
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final option in section.options)
                              _AppFilterPill(
                                option: option,
                                onTap: () {
                                  option.onTap();
                                  Navigator.of(sheetContext).pop();
                                },
                              ),
                          ],
                        ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

/// Selectable pill used for range controls kept open inside the filter sheet.
class AppFilterPill extends StatelessWidget {
  const AppFilterPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accent : AppColors.taupeSoft,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(Icons.check_rounded, size: 14, color: AppColors.ink),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? AppColors.ink : AppColors.inkSoft,
                    fontSize: AppTextSizes.body,
                    fontWeight: selected
                        ? AppFontWeights.semiBold
                        : AppFontWeights.medium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppFilterPill extends StatelessWidget {
  const _AppFilterPill({required this.option, required this.onTap});

  final AppFilterOption option;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selected = option.selected;
    return Material(
      key: option.key,
      color: selected ? AppColors.accent : AppColors.taupeSoft,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(Icons.check_rounded, size: 14, color: AppColors.ink),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected ? AppColors.ink : AppColors.inkSoft,
                    fontSize: AppTextSizes.body,
                    fontWeight: selected
                        ? AppFontWeights.semiBold
                        : AppFontWeights.medium,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
