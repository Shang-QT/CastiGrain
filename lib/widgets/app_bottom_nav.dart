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
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Optional destination set. Admin screens use [destinations]; the customer
  /// shell supplies Home / Cart / My Orders / Profile.
  final List<NavDestination>? items;

  static const destinations = [
    NavDestination('Dashboard', Icons.space_dashboard_rounded),
    NavDestination('Inventory', Icons.inventory_2_outlined),
    NavDestination('Sales', Icons.receipt_long_outlined),
    NavDestination('Purchases', Icons.shopping_bag_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final destinations = items ?? AppBottomNav.destinations;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            for (var i = 0; i < destinations.length; i++)
              Expanded(
                child: _NavItem(
                  destination: destinations[i],
                  selected: i == selectedIndex,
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
    required this.onTap,
  });

  final NavDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.ink : AppColors.inkSoft;

    return Material(
      color: selected ? AppColors.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(13),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 50,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(destination.icon, size: 20, color: color),
              const SizedBox(height: 4),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
