import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/app_user.dart';
import '../services/account_security_service.dart';
import '../services/business_info_repository.dart';
import '../services/dashboard_repository.dart';
import '../services/firestore_business_info_repository.dart';
import '../services/firestore_customer_order_repository.dart';
import '../services/firestore_dashboard_repository.dart';
import '../services/firestore_inventory_repository.dart';
import '../services/firestore_purchase_repository.dart';
import '../services/firestore_sales_repository.dart';
import '../services/firestore_supplier_repository.dart';
import '../services/firestore_user_repository.dart';
import '../services/customer_order_repository.dart';
import '../services/inventory_repository.dart';
import '../services/purchase_repository.dart';
import '../services/sales_repository.dart';
import '../services/supplier_repository.dart';
import '../services/user_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/app_background.dart';
import '../widgets/app_bottom_nav.dart';
import 'add_product_screen.dart';
import 'admin_settings_screen.dart';
import 'dashboard_screen.dart';
import 'inventory_screen.dart';
import 'purchases_screen.dart';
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
    this.customerOrderRepository,
    this.dashboardRepository,
    this.purchaseRepository,
    this.supplierRepository,
    this.userRepository,
    this.businessInfoRepository,
    this.accountSecurityService,
    this.user,
    this.now,
  });

  final int initialIndex;

  /// Optional injected storage used by widget tests. Production falls back to
  /// the Firestore repositories.
  final InventoryRepository? inventoryRepository;
  final SalesRepository? salesRepository;
  final CustomerOrderRepository? customerOrderRepository;
  final DashboardRepository? dashboardRepository;
  final PurchaseRepository? purchaseRepository;
  final SupplierRepository? supplierRepository;
  final UserRepository? userRepository;
  final BusinessInfoRepository? businessInfoRepository;
  final AccountSecurityService? accountSecurityService;

  /// Signed-in administrator profile, passed from the login route.
  final AppUser? user;

  /// Fixed date used by golden tests. Production uses the real clock.
  final DateTime? now;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _selectedIndex = _isValidIndex(widget.initialIndex)
      ? widget.initialIndex
      : 0;
  late final InventoryRepository _inventoryRepository =
      widget.inventoryRepository ?? FirestoreInventoryRepository();
  late final SalesRepository _salesRepository =
      widget.salesRepository ?? FirestoreSalesRepository();
  late final CustomerOrderRepository _customerOrderRepository =
      widget.customerOrderRepository ?? FirestoreCustomerOrderRepository();
  late final DashboardRepository _dashboardRepository =
      widget.dashboardRepository ?? FirestoreDashboardRepository();
  late final PurchaseRepository _purchaseRepository =
      widget.purchaseRepository ?? FirestorePurchaseRepository();
  late final SupplierRepository _supplierRepository =
      widget.supplierRepository ?? FirestoreSupplierRepository();
  late final UserRepository _userRepository =
      widget.userRepository ?? FirestoreUserRepository();
  late final BusinessInfoRepository _businessInfoRepository =
      widget.businessInfoRepository ?? FirestoreBusinessInfoRepository();
  late final AccountSecurityService _accountSecurityService =
      widget.accountSecurityService ?? FirebaseAccountSecurityService();
  int _unpaidPurchasesRequest = 0;

  static bool _isValidIndex(int index) =>
      index >= 0 && index < AppBottomNav.destinations.length;

  void _select(int index) {
    if (index == _selectedIndex) return;
    setState(() {
      _selectedIndex = index;
    });
  }

  void _openUnpaidPurchases() {
    setState(() {
      _selectedIndex = 3;
      _unpaidPurchasesRequest++;
    });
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

  Future<void> _openAdminSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => AdminSettingsScreen(
          supplierRepository: _supplierRepository,
          userRepository: _userRepository,
          businessInfoRepository: _businessInfoRepository,
          accountSecurityService: _accountSecurityService,
          user: widget.user,
        ),
      ),
    );
  }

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
          extendBody: true,
          backgroundColor: Colors.transparent,
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              DashboardScreen(
                inventoryRepository: _inventoryRepository,
                dashboardRepository: _dashboardRepository,
                salesRepository: _salesRepository,
                purchaseRepository: _purchaseRepository,
                onOpenInventory: () => _select(1),
                onOpenSales: () => _select(2),
                onOpenPurchases: () => _select(3),
                onOpenUnpaidPurchases: _openUnpaidPurchases,
                onOpenSettings: _openAdminSettings,
                isActive: _selectedIndex == 0,
                now: widget.now,
              ),
              InventoryScreen(
                repository: _inventoryRepository,
                onAddProduct: _openAddProduct,
                onOpenSettings: _openAdminSettings,
              ),
              TransactionsScreen(
                inventoryRepository: _inventoryRepository,
                salesRepository: _salesRepository,
                customerOrderRepository: _customerOrderRepository,
                onOpenSettings: _openAdminSettings,
                isActive: _selectedIndex == 2,
              ),
              PurchasesScreen(
                inventoryRepository: _inventoryRepository,
                purchaseRepository: _purchaseRepository,
                supplierRepository: _supplierRepository,
                onOpenSettings: _openAdminSettings,
                isActive: _selectedIndex == 3,
                unpaidRequest: _unpaidPurchasesRequest,
              ),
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
