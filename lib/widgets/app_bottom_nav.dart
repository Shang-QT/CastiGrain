import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class NavDestination {
  const NavDestination(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// Bottom navigation shared by the admin and customer shells.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    this.items,
    this.badges,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Optional destination set. Admin screens use [destinations]; the customer
  /// shell supplies Home / Cart / My Orders / Profile.
  final List<NavDestination>? items;

  /// Optional numeric badges aligned with [items]. A null or zero entry shows
  /// no badge. The customer shell uses this for the live cart count.
  final List<int?>? badges;

  static const destinations = [
    NavDestination('Dashboard', Icons.space_dashboard_rounded),
    NavDestination('Inventory', Icons.inventory_2_outlined),
    NavDestination('Sales', Icons.receipt_long_outlined),
    NavDestination('Purchases', Icons.shopping_bag_outlined),
  ];

  /// Bottom clearance reserved by the floating bar so scrollable pages can
  /// finish above it.
  static const double floatingClearance = 112;

  @override
  Widget build(BuildContext context) {
    final destinations = items ?? AppBottomNav.destinations;
    final badgeValues = badges;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(14, 0, 14, 4),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: AppColors.taupeSoft,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: AppColors.ink.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            for (var i = 0; i < destinations.length; i++)
              Expanded(
                child: _NavItem(
                  destination: destinations[i],
                  selected: i == selectedIndex,
                  badge: badgeValues != null && i < badgeValues.length
                      ? badgeValues[i]
                      : null,
                  onTap: () => onSelected(i),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.destination,
    required this.selected,
    required this.badge,
    required this.onTap,
  });

  final NavDestination destination;
  final bool selected;
  final int? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.ink;
    final count = badge ?? 0;

    return Material(
      color: selected ? AppColors.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 56,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Icon(destination.icon, size: 21, color: color),
                  if (count > 0)
                    Positioned(
                      right: -11,
                      top: -7,
                      child: Container(
                        constraints: const BoxConstraints(minWidth: 16),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.accentDeep,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.surface,
                            width: 1.5,
                          ),
                        ),
                        child: Text(
                          count > 99 ? '99+' : '$count',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: AppTextSizes.caption,
                            fontWeight: AppFontWeights.medium,
                            height: 1.1,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: AppTextSizes.caption,
                  fontWeight: selected
                      ? AppFontWeights.medium
                      : AppFontWeights.regular,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
