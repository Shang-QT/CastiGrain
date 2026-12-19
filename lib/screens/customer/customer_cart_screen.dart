import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/product.dart';
import '../../models/sale.dart';
import '../../services/customer_order_repository.dart';
import '../../services/inventory_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/inventory_formatters.dart';
import '../../widgets/app_background.dart';
import '../../widgets/product_sack_thumb.dart';
import '../../widgets/sale_widgets.dart';
import 'customer_cart_controller.dart';
import 'customer_order_confirmation_screen.dart';
import 'customer_product_helpers.dart';

/// Review, edit, and submit the customer's order.
class CustomerCartScreen extends StatefulWidget {
  const CustomerCartScreen({
    super.key,
    required this.cart,
    required this.customerId,
    required this.inventoryRepository,
    required this.customerOrderRepository,
    this.embedded = false,
    this.onBrowseProducts,
    this.onNewOrder,
  });

  final CustomerCartController cart;
  final String customerId;
  final InventoryRepository inventoryRepository;
  final CustomerOrderRepository customerOrderRepository;

  /// Embedded in the customer shell below the customer bottom navigation.
  final bool embedded;

  /// Used by the embedded cart tab's empty state to switch to Home.
  final VoidCallback? onBrowseProducts;

  /// Called after a successful order when New Order is tapped.
  final VoidCallback? onNewOrder;

  @override
  State<CustomerCartScreen> createState() => _CustomerCartScreenState();
}

class _CustomerCartScreenState extends State<CustomerCartScreen> {
  late Stream<List<Product>> _productsStream;
  List<Product>? _latestProducts;
  bool _submitting = false;
  bool _submitted = false;

  @override
  void initState() {
    super.initState();
    _productsStream = widget.inventoryRepository.watchProducts();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<List<Product>> _currentProducts() async {
    final cached = _latestProducts;
    if (cached != null) return cached;
    final products = await _productsStream.first;
    _latestProducts = products;
    return products;
  }

  Future<void> _submitOrder() async {
    if (_submitting || _submitted || widget.cart.isEmpty) return;

    setState(() => _submitting = true);
    try {
      final products = await _currentProducts();
      final byId = {for (final product in products) product.id: product};
      final invalid = _firstStockProblem(byId);
      if (invalid != null) {
        _message(invalid);
        return;
      }
      if (widget.cart.refreshPrices(products)) {
        _message(
          'Prices were updated in Inventory. Please review your new total '
          'and submit again.',
        );
        return;
      }

      final order = await widget.customerOrderRepository.submitOrder(
        submissionKey: widget.cart.submissionKey,
        customerId: widget.customerId,
        items: widget.cart.items,
      );
      if (!mounted) return;
      _submitted = true;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => CustomerOrderConfirmationScreen(
            order: order,
            onNewOrder: widget.onNewOrder ?? widget.cart.reset,
          ),
        ),
      );
      if (mounted) {
        setState(() {
          _submitted = false;
          _submitting = false;
        });
      }
    } on CustomerOrderException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Your order could not be submitted.');
    } catch (_) {
      _message('Your order could not be submitted. Please try again.');
    } finally {
      if (mounted && !_submitted) setState(() => _submitting = false);
    }
  }

  String? _firstStockProblem(Map<String, Product> products) {
    for (final item in widget.cart.items) {
      final product = products[item.productId];
      if (product == null || product.isArchived) {
        return '${item.productName} is no longer available. Remove it to continue.';
      }
      if (!customerCanSellSackSize(product, item.sackSize)) {
        return '${item.sackSize.label} ${item.productName} is out of stock.';
      }
      final available = product.stockSacksFor(item.sackSize);
      if (item.quantitySacks > available + 0.000001) {
        return 'Only ${available.floor()} ${item.sackSize.label} sacks of '
            '${product.name} are available. Update the quantity or remove it.';
      }
    }
    return null;
  }

  Product? _productFor(String productId) {
    for (final product in _latestProducts ?? const <Product>[]) {
      if (product.id == productId) return product;
    }
    return null;
  }

  void _changeQuantity(int index, int delta) {
    final item = widget.cart.items[index];
    final product = _productFor(item.productId);
    if (product == null) {
      _message('This product is no longer available.');
      return;
    }
    final next = item.quantitySacks + delta;
    if (next < 1) return;
    try {
      widget.cart.updateQuantity(
        index: index,
        quantitySacks: next,
        product: product,
      );
    } on ArgumentError catch (error) {
      _message(error.message.toString());
    }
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
                _CartHeader(cart: widget.cart, embedded: widget.embedded),
                Expanded(
                  child: StreamBuilder<List<Product>>(
                    stream: _productsStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasData) {
                        _latestProducts = snapshot.data;
                      }
                      return ListenableBuilder(
                        listenable: widget.cart,
                        builder: (context, _) {
                          if (widget.cart.isEmpty) {
                            return SaleInlineState(
                              icon: Icons.shopping_cart_outlined,
                              message: 'Your cart is empty.',
                              action: TextButton(
                                onPressed:
                                    widget.onBrowseProducts ??
                                    () => Navigator.of(context).pop(),
                                child: const Text('Browse Products'),
                              ),
                            );
                          }
                          return ListView.separated(
                            padding: const EdgeInsets.fromLTRB(18, 8, 18, 24),
                            itemCount: widget.cart.items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final item = widget.cart.items[index];
                              final product = _productFor(item.productId);
                              return _CartItemCard(
                                key: ValueKey(
                                  '${item.productId}-${item.sackSize.kilograms}',
                                ),
                                item: item,
                                available: product
                                    ?.stockSacksFor(item.sackSize)
                                    .floor(),
                                onDecrease: () => _changeQuantity(index, -1),
                                onIncrease: () => _changeQuantity(index, 1),
                                onRemove: () => widget.cart.removeAt(index),
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: ListenableBuilder(
            listenable: widget.cart,
            builder: (context, _) => SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                decoration: const BoxDecoration(
                  color: AppColors.taupeWash,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Order total',
                            style: TextStyle(
                              color: AppColors.inkSoft,
                              fontSize: AppTextSizes.body,
                              fontWeight: AppFontWeights.medium,
                            ),
                          ),
                        ),
                        Text(
                          formatPeso(widget.cart.totalAmount),
                          key: const ValueKey('customer-cart-total'),
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: AppTextSizes.cardTitle,
                            fontWeight: AppFontWeights.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          key: const ValueKey('customer-clear-cart'),
                          onPressed:
                              widget.cart.isEmpty || _submitting || _submitted
                              ? null
                              : widget.cart.reset,
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            foregroundColor: AppColors.inkSoft,
                            disabledForegroundColor: AppColors.inkSoft
                                .withValues(alpha: 0.4),
                            minimumSize: const Size(0, 58),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            textStyle: const TextStyle(
                              fontSize: AppTextSizes.body,
                              fontWeight: AppFontWeights.semiBold,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(17),
                            ),
                          ),
                          child: const Text('Clear'),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: FilledButton(
                            key: const ValueKey('customer-submit-order'),
                            onPressed:
                                widget.cart.isEmpty || _submitting || _submitted
                                ? null
                                : _submitOrder,
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.accent,
                              foregroundColor: AppColors.ink,
                              disabledBackgroundColor: AppColors.accent
                                  .withValues(alpha: 0.35),
                              minimumSize: const Size(0, 58),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                              ),
                              textStyle: const TextStyle(
                                fontSize: AppTextSizes.body,
                                fontWeight: AppFontWeights.semiBold,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(17),
                              ),
                            ),
                            child: _submitting
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Text('Place Order'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CartHeader extends StatelessWidget {
  const _CartHeader({required this.cart, required this.embedded});

  final CustomerCartController cart;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
      child: Row(
        children: [
          if (!embedded)
            IconButton(
              onPressed: () => Navigator.of(context).pop(),
              tooltip: 'Back to products',
              style: IconButton.styleFrom(
                backgroundColor: AppColors.surfaceMuted,
                foregroundColor: AppColors.ink,
                fixedSize: const Size(46, 46),
              ),
              icon: const Icon(Icons.arrow_back_rounded),
            )
          else
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: AppColors.taupe,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.shopping_cart_rounded,
                color: AppColors.ink,
                size: 22,
              ),
            ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Shopping Cart',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.screenTitle,
                    fontWeight: AppFontWeights.bold,
                    letterSpacing: -0.5,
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

class _CartItemCard extends StatelessWidget {
  const _CartItemCard({
    super.key,
    required this.item,
    required this.available,
    required this.onDecrease,
    required this.onIncrease,
    required this.onRemove,
  });

  final SaleCartItem item;
  final int? available;
  final VoidCallback onDecrease;
  final VoidCallback onIncrease;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final canIncrease = available == null || item.quantitySacks < available!;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 13, 10, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.taupe.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductSackThumb(
                productName: item.productName,
                sackSize: item.sackSize,
                width: 58,
                height: 68,
                borderRadius: 12,
                showSizeTag: false,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.productName,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.cardTitle,
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${item.sackSize.label} · '
                      '${formatPeso(item.pricePerSack)} per sack',
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.regular,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onRemove,
                tooltip: 'Remove item',
                icon: const Icon(Icons.delete_outline_rounded),
                color: AppColors.danger,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton(
                onPressed: item.quantitySacks > 1 ? onDecrease : null,
                tooltip: 'Decrease quantity',
                icon: const Icon(Icons.remove_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.taupeSoft,
                  foregroundColor: AppColors.ink,
                  disabledForegroundColor: AppColors.inkSoft,
                  fixedSize: const Size(48, 44),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                key: ValueKey('cart-quantity-${item.productId}'),
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: AppColors.taupe.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  '${item.quantitySacks}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: canIncrease ? onIncrease : null,
                tooltip: 'Increase quantity',
                icon: const Icon(Icons.add_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.taupeSoft,
                  foregroundColor: AppColors.ink,
                  disabledForegroundColor: AppColors.inkSoft,
                  fixedSize: const Size(48, 44),
                ),
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatPeso(item.subtotal),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: AppTextSizes.cardTitle,
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    available == null
                        ? 'Stock unavailable'
                        : '$available available',
                    style: const TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: AppTextSizes.caption,
                      fontWeight: AppFontWeights.regular,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
