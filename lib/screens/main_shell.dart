import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_bottom_nav.dart';
import 'accounting_screen.dart';
import 'dashboard_screen.dart';
import 'inventory_screen.dart';
import 'transactions_screen.dart';

/// Single parent navigation widget for the four main CastiGrain screens.
///
/// The selected tab lives in state and an [IndexedStack] keeps each screen
/// alive while switching, so scroll positions and form input are preserved.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialIndex = 0});

  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _selectedIndex = _isValidIndex(widget.initialIndex)
      ? widget.initialIndex
      : 0;

  static bool _isValidIndex(int index) =>
      index >= 0 && index < AppBottomNav.destinations.length;

  void _select(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.navy,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: AppBackground(
        child: Scaffold(
          extendBody: true,
          backgroundColor: Colors.transparent,
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              DashboardScreen(onOpenInventory: () => _select(1)),
              const InventoryScreen(),
              const TransactionsScreen(),
              const AccountingScreen(),
            ],
          ),
          floatingActionButton: _selectedIndex == 1
              ? FloatingActionButton.extended(
                  onPressed: () => _showMessage(
                    'Adding products is not part of this preview.',
                  ),
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.navy,
                  elevation: 0,
                  focusElevation: 0,
                  hoverElevation: 0,
                  highlightElevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  extendedPadding: const EdgeInsets.symmetric(horizontal: 20),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text(
                    'Add Product',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.1,
                    ),
                  ),
                )
              : null,
          bottomNavigationBar: AppBottomNav(
            selectedIndex: _selectedIndex,
            onSelected: _select,
          ),
        ),
      ),
    );
  }
}
