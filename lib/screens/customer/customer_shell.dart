import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/app_user.dart';
import '../../services/customer_order_repository.dart';
import '../../services/inventory_repository.dart';
import '../../services/profile_photo_repository.dart';
import '../../services/user_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_background.dart';
import '../../widgets/app_bottom_nav.dart';
import 'customer_cart_controller.dart';
import 'customer_cart_screen.dart';
import 'customer_orders_screen.dart';
import 'customer_products_screen.dart';
import 'customer_profile_screen.dart';

/// Signed-in customer navigation: Home / Cart / My Orders / Profile.
///
/// The cart lives here so moving between tabs does not lose an order.
class CustomerShell extends StatefulWidget {
  const CustomerShell({
    super.key,
    required this.user,
    required this.inventoryRepository,
    required this.customerOrderRepository,
    required this.userRepository,
    this.initialIndex = 0,
    this.onLogout,
    this.photoRepository,
    this.pickImage,
  });

  final AppUser user;
  final InventoryRepository inventoryRepository;
  final CustomerOrderRepository customerOrderRepository;
  final UserRepository userRepository;
  final int initialIndex;

  /// Test override. Production signs out of Firebase and returns to Login.
  final Future<void> Function()? onLogout;

  /// Test overrides for the profile photo uploader and picker.
  final ProfilePhotoRepository? photoRepository;
  final ProfileImagePicker? pickImage;

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  static const _destinations = [
    NavDestination('Home', Icons.storefront_outlined),
    NavDestination('Cart', Icons.shopping_cart_outlined),
    NavDestination('My Orders', Icons.receipt_long_outlined),
    NavDestination('Profile', Icons.person_outline_rounded),
  ];

  late AppUser _user = widget.user;
  late int _selectedIndex =
      widget.initialIndex >= 0 && widget.initialIndex < _destinations.length
      ? widget.initialIndex
      : 0;
  final CustomerCartController _cart = CustomerCartController();

  @override
  void dispose() {
    _cart.dispose();
    super.dispose();
  }

  void _select(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
  }

  Future<void> _logout() async {
    final override = widget.onLogout;
    if (override != null) {
      await override();
      return;
    }
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      // Navigation still returns the user to Login even if sign-out failed.
    }
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
  }

  void _newOrder() {
    _cart.reset();
    _select(0);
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
              CustomerProductsScreen(
                inventoryRepository: widget.inventoryRepository,
                cart: _cart,
                customerName: _user.fullName,
                customerInitials: _user.initials,
                customerPhotoUrl: _user.photoUrl,
                onOpenCart: () => _select(1),
                onOpenOrders: () => _select(2),
              ),
              CustomerCartScreen(
                cart: _cart,
                customerId: _user.uid,
                inventoryRepository: widget.inventoryRepository,
                customerOrderRepository: widget.customerOrderRepository,
                embedded: true,
                onBrowseProducts: () => _select(0),
                onNewOrder: _newOrder,
              ),
              CustomerOrdersScreen(
                user: _user,
                repository: widget.customerOrderRepository,
              ),
              CustomerProfileScreen(
                user: _user,
                repository: widget.userRepository,
                onLogout: _logout,
                onUserUpdated: (updated) {
                  setState(() => _user = updated);
                },
                photoRepository: widget.photoRepository,
                pickImage: widget.pickImage,
              ),
            ],
          ),
          bottomNavigationBar: ListenableBuilder(
            listenable: _cart,
            builder: (context, _) => AppBottomNav(
              selectedIndex: _selectedIndex,
              onSelected: _select,
              items: _destinations,
              badges: [
                null,
                _cart.isEmpty ? null : _cart.totalSacks,
                null,
                null,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
