import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/product.dart';
import '../../services/inventory_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/inventory_formatters.dart';
import '../../widgets/app_background.dart';
import '../../widgets/sale_widgets.dart';
import 'customer_add_product_dialog.dart';
import 'customer_cart_controller.dart';
import 'customer_product_helpers.dart';

/// Product catalog for signed-in customers.
///
/// This screen is a tab inside [CustomerShell]; the cart is owned by the shell
/// so switching tabs never loses an in-progress order.
class CustomerProductsScreen extends StatefulWidget {
  const CustomerProductsScreen({
    super.key,
    required this.inventoryRepository,
    required this.cart,
    required this.onOpenCart,
    this.customerName,
  });

  final InventoryRepository inventoryRepository;
  final CustomerCartController cart;
  final VoidCallback onOpenCart;
  final String? customerName;

  @override
  State<CustomerProductsScreen> createState() => _CustomerProductsScreenState();
}

class _CustomerProductsScreenState extends State<CustomerProductsScreen> {
  late Stream<List<Product>> _productsStream;

  @override
  void initState() {
    super.initState();
    _productsStream = widget.inventoryRepository.watchProducts();
  }

  void _retry() {
    setState(() {
      _productsStream = widget.inventoryRepository.watchProducts();
    });
  }

  Future<void> _addProduct(Product product, SackSize size) async {
    await showCustomerAddProductDialog(
      context: context,
      product: product,
      initialSize: size,
      cart: widget.cart,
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
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CatalogHeader(
                  cart: widget.cart,
                  customerName: widget.customerName,
                  onCart: widget.onOpenCart,
                ),
                Expanded(
                  child: StreamBuilder<List<Product>>(
                    stream: _productsStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return SaleInlineState(
                          icon: Icons.error_outline_rounded,
                          message: 'Products could not be loaded.',
                          action: TextButton(
                            onPressed: _retry,
                            child: const Text('Try Again'),
                          ),
                        );
                      }
                      if (!snapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.inkSoft,
                          ),
                        );
                      }
                      final products = snapshot.data!
                          .where((product) => !product.isArchived)
                          .toList();
                      if (products.isEmpty) {
                        return const SaleInlineState(
                          icon: Icons.inventory_2_outlined,
                          message: 'No rice products are available right now.',
                        );
                      }
                      return ListenableBuilder(
                        listenable: widget.cart,
                        builder: (context, _) => ListView.separated(
                          padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                          itemCount: products.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) => _ProductCard(
                            product: products[index],
                            cart: widget.cart,
                            onSelect: _addProduct,
                          ),
                        ),
                      );
                    },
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

class _CatalogHeader extends StatelessWidget {
  const _CatalogHeader({
    required this.cart,
    required this.customerName,
    required this.onCart,
  });

  final CustomerCartController cart;
  final String? customerName;
  final VoidCallback onCart;

  @override
  Widget build(BuildContext context) {
    final firstName = (customerName ?? '').trim().split(RegExp(r'\s+')).first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 12, 14, 8),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.taupeSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.rice_bowl_rounded,
              color: AppColors.ink,
              size: 23,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  firstName.isEmpty ? 'Choose Your Rice' : 'Hi, $firstName!',
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Tap a sack size to add it to your order',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                ),
              ],
            ),
          ),
          ListenableBuilder(
            listenable: cart,
            builder: (context, _) => Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  onPressed: onCart,
                  tooltip: 'View cart',
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.ink,
                    side: const BorderSide(color: AppColors.border),
                    fixedSize: const Size(52, 52),
                  ),
                  icon: const Icon(Icons.shopping_cart_rounded),
                ),
                if (!cart.isEmpty)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.accentDeep,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${cart.totalSacks}',
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.cart,
    required this.onSelect,
  });

  final Product product;
  final CustomerCartController cart;
  final Future<void> Function(Product product, SackSize size) onSelect;

  @override
  Widget build(BuildContext context) {
    final rows = [
      for (final size in product.sackSizes)
        _ProductSizeRow(
          product: product,
          size: size,
          cart: cart,
          onSelect: () => onSelect(product, size),
        ),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 14, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.taupeSoft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.rice_bowl_rounded,
                  color: AppColors.ink,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  product.name,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (rows.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Currently unavailable. Please ask store staff.',
                style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
              ),
            )
          else
            ...rows,
        ],
      ),
    );
  }
}

class _ProductSizeRow extends StatelessWidget {
  const _ProductSizeRow({
    required this.product,
    required this.size,
    required this.cart,
    required this.onSelect,
  });

  final Product product;
  final SackSize size;
  final CustomerCartController cart;
  final Future<void> Function() onSelect;

  @override
  Widget build(BuildContext context) {
    final sellable = customerCanSellSackSize(product, size);
    final price = product.sellingPrice(size);
    final stock = product.stockSacksFor(size);
    final remaining = cart.availableToAdd(product, size);
    final canAdd = sellable && remaining > 0;
    final status = !sellable
        ? 'Out of stock'
        : remaining <= 0
        ? 'All available sacks are in your cart'
        : '${formatSacks(stock)} available';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 2,
                  children: [
                    Text(
                      size.label,
                      style: TextStyle(
                        color: sellable ? AppColors.ink : AppColors.inkSoft,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      price == null ? 'Price unavailable' : formatPeso(price),
                      style: TextStyle(
                        color: price == null
                            ? AppColors.inkSoft
                            : AppColors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  status,
                  style: const TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          FilledButton(
            onPressed: canAdd ? onSelect : null,
            style: FilledButton.styleFrom(
              backgroundColor: canAdd
                  ? AppColors.accent
                  : AppColors.surfaceMuted,
              foregroundColor: canAdd ? AppColors.ink : AppColors.inkSoft,
              disabledBackgroundColor: AppColors.surfaceMuted,
              disabledForegroundColor: AppColors.inkSoft,
              minimumSize: const Size(82, 46),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            child: Text(canAdd ? 'Add' : 'Unavailable'),
          ),
        ],
      ),
    );
  }
}
