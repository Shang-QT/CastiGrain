import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/firestore_inventory_repository.dart';
import '../services/inventory_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_bottom_nav.dart';
import '../services/sales_repository.dart';
import 'accounting_screen.dart';
import 'add_product_screen.dart';
import 'dashboard_screen.dart';
import 'inventory_screen.dart';
import 'transactions_screen.dart';

/// Single parent navigation widget for the four main CastiGrain screens.
///
/// The selected tab lives in state and an [IndexedStack] keeps each screen
/// alive while switching, so scroll positions and form input are preserved.
class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    this.initialIndex = 0,
    this.inventoryRepository,
    this.salesRepository,
  });

  final int initialIndex;

  /// Optional injected storage used by widget tests. Production falls back to
  /// the Firestore repository.
  final InventoryRepository? inventoryRepository;
  final SalesRepository? salesRepository;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _selectedIndex = _isValidIndex(widget.initialIndex)
      ? widget.initialIndex
      : 0;
  late final InventoryRepository _inventoryRepository =
      widget.inventoryRepository ?? FirestoreInventoryRepository();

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

  Future<void> _openAddProduct() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddProductScreen(repository: _inventoryRepository),
      ),
    );
    if (added == true && mounted) {
      _showMessage('Product added to inventory.');
    }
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
              InventoryScreen(
                repository: _inventoryRepository,
                onAddProduct: _openAddProduct,
              ),
              TransactionsScreen(
                inventoryRepository: _inventoryRepository,
                salesRepository: widget.salesRepository,
                isActive: _selectedIndex == 2,
              ),
              const AccountingScreen(),
            ],
          ),
          bottomNavigationBar: AppBottomNav(
            selectedIndex: _selectedIndex,
            onSelected: _select,
          ),
        ),
      ),
    );
  }
}
