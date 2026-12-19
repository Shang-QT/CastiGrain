import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/product.dart';
import '../../theme/app_theme.dart';
import '../../utils/inventory_formatters.dart';
import '../../widgets/product_sack_thumb.dart';
import 'customer_cart_controller.dart';
import 'customer_product_helpers.dart';

/// Product details sheet for the signed-in customer catalog.
///
/// Customers pick a sack size on the catalog card, so the sheet only confirms
/// that choice. The layout mirrors a product card: illustrated hero, name,
/// price, stock, quantity, then a fixed subtotal + add-to-cart footer.
Future<void> showCustomerAddProductDialog({
  required BuildContext context,
  required Product product,
  required SackSize initialSize,
  required CustomerCartController cart,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: AppColors.ink.withValues(alpha: 0.82),
    builder: (_) => _CustomerAddProductDialog(
      product: product,
      initialSize: initialSize,
      cart: cart,
    ),
  );
}

class _CustomerAddProductDialog extends StatefulWidget {
  const _CustomerAddProductDialog({
    required this.product,
    required this.initialSize,
    required this.cart,
  });

  final Product product;
  final SackSize initialSize;
  final CustomerCartController cart;

  @override
  State<_CustomerAddProductDialog> createState() =>
      _CustomerAddProductDialogState();
}

class _CustomerAddProductDialogState extends State<_CustomerAddProductDialog> {
  late final SackSize _size;
  late final TextEditingController _quantityController;
  int _quantity = 1;
  String? _error;

  @override
  void initState() {
    super.initState();
    final sizes = widget.product.sackSizes
        .where((size) => customerCanSellSackSize(widget.product, size))
        .toList();
    _size = sizes.contains(widget.initialSize)
        ? widget.initialSize
        : sizes.isEmpty
        ? widget.initialSize
        : sizes.first;
    _quantityController = TextEditingController(text: '1');
  }

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  int get _available => widget.cart.availableToAdd(widget.product, _size);

  double get _price => widget.product.sellingPrice(_size) ?? 0;

  double get _pricePerKg => _price / _size.kilograms;

  double get _subtotal => _quantity * _price;

  bool get _isValid => _quantity > 0 && _quantity <= _available;

  void _setQuantity(int value) {
    setState(() {
      _quantity = value;
      _quantityController.text = '$value';
      _quantityController.selection = TextSelection.collapsed(
        offset: _quantityController.text.length,
      );
      _error = null;
    });
  }

  void _addToCart() {
    if (!_isValid) {
      setState(() => _error = 'Enter 1 to $_available sacks.');
      return;
    }
    try {
      widget.cart.addProduct(
        product: widget.product,
        sackSize: _size,
        quantitySacks: _quantity,
      );
      Navigator.of(context).pop();
    } on ArgumentError catch (error) {
      setState(() => _error = error.message.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final stock = widget.product.stockSacksFor(_size);
    final lowStock = widget.product.isLowStockFor(_size);

    return Dialog(
      key: const ValueKey('customer-add-product-dialog'),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Container(
            color: AppColors.canvas,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.taupeSoft,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 8, 4),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Product details',
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: AppTextSizes.screenTitle,
                            fontWeight: AppFontWeights.bold,
                            letterSpacing: -0.5,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded, size: 26),
                        style: IconButton.styleFrom(
                          foregroundColor: AppColors.ink,
                          fixedSize: const Size(44, 44),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _ProductCard(
                          productName: widget.product.name,
                          size: _size,
                          price: _price,
                          pricePerKg: _pricePerKg,
                          stock: stock,
                          lowStock: lowStock,
                        ),
                        const SizedBox(height: 18),
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Quantity',
                                style: TextStyle(
                                  color: AppColors.ink,
                                  fontSize: AppTextSizes.sectionHeader,
                                  fontWeight: AppFontWeights.semiBold,
                                ),
                              ),
                            ),
                            _QuantityStepper(
                              controller: _quantityController,
                              onDecrement: _quantity > 1
                                  ? () => _setQuantity(_quantity - 1)
                                  : null,
                              onIncrement: _quantity < _available
                                  ? () => _setQuantity(_quantity + 1)
                                  : null,
                              onChanged: (value) => setState(() {
                                _quantity = int.tryParse(value) ?? 0;
                                _error = null;
                              }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            formatSacks(stock),
                            style: const TextStyle(
                              color: AppColors.inkSoft,
                              fontSize: AppTextSizes.caption,
                              fontWeight: AppFontWeights.medium,
                            ),
                          ),
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            _error!,
                            style: const TextStyle(
                              color: AppColors.danger,
                              fontSize: AppTextSizes.caption,
                              fontWeight: AppFontWeights.medium,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                _Footer(
                  subtotal: _subtotal,
                  canAdd: _isValid,
                  onAdd: _addToCart,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// White product card with the illustrated sack, price, and stock badge.
class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.productName,
    required this.size,
    required this.price,
    required this.pricePerKg,
    required this.stock,
    required this.lowStock,
  });

  final String productName;
  final SackSize size;
  final double price;
  final double pricePerKg;
  final double stock;
  final bool lowStock;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: _ProductMark(productName: productName, size: size),
          ),
          const SizedBox(height: 20),
          Text(
            productName,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.cardTitle,
              fontWeight: AppFontWeights.bold,
              letterSpacing: -0.2,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${formatPeso(price)} / sack',
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.cardTitle,
              fontWeight: AppFontWeights.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${formatPeso(pricePerKg)} / kg',
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: AppTextSizes.caption,
              fontWeight: AppFontWeights.medium,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: lowStock
                  ? AppColors.accent.withValues(alpha: 0.35)
                  : AppColors.taupeWash,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              '${formatSacks(stock)} left',
              style: const TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.caption,
                fontWeight: AppFontWeights.medium,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Centred sack tile with the reference's offset mustard panel behind it.
class _ProductMark extends StatelessWidget {
  const _ProductMark({required this.productName, required this.size});

  final String productName;
  final SackSize size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 158,
      height: 148,
      child: Stack(
        children: [
          Positioned(
            left: 18,
            top: 18,
            child: Container(
              width: 128,
              height: 128,
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(26),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            child: ProductSackThumb(
              productName: productName,
              sackSize: size,
              width: 128,
              height: 128,
              borderRadius: 26,
              showSizeTag: false,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuantityStepper extends StatelessWidget {
  const _QuantityStepper({
    required this.controller,
    required this.onDecrement,
    required this.onIncrement,
    required this.onChanged,
  });

  final TextEditingController controller;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _StepButton(icon: Icons.remove_rounded, onPressed: onDecrement),
        SizedBox(
          width: 56,
          child: TextField(
            key: const ValueKey('customer-quantity-field'),
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.body,
              fontWeight: AppFontWeights.semiBold,
            ),
            decoration: const InputDecoration(
              isDense: true,
              filled: false,
              fillColor: Colors.transparent,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(vertical: 10),
            ),
            onChanged: onChanged,
          ),
        ),
        _StepButton(icon: Icons.add_rounded, onPressed: onIncrement),
      ],
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.ink,
        disabledBackgroundColor: AppColors.surface,
        disabledForegroundColor: AppColors.inkSoft,
        side: const BorderSide(color: AppColors.border),
        fixedSize: const Size(46, 44),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
      ),
    );
  }
}

/// Fixed subtotal + add-to-cart footer.
class _Footer extends StatelessWidget {
  const _Footer({
    required this.subtotal,
    required this.canAdd,
    required this.onAdd,
  });

  final double subtotal;
  final bool canAdd;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(color: AppColors.canvas),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Subtotal',
                    style: TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: AppTextSizes.body,
                      fontWeight: AppFontWeights.medium,
                    ),
                  ),
                ),
                Text(
                  formatPeso(subtotal),
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.cardTitle,
                    fontWeight: AppFontWeights.bold,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('customer-add-to-cart'),
              onPressed: canAdd ? onAdd : null,
              icon: const Icon(Icons.shopping_cart_outlined, size: 20),
              label: const Text('Add to Cart'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.accent,
                foregroundColor: AppColors.ink,
                disabledBackgroundColor: AppColors.accent.withValues(
                  alpha: 0.32,
                ),
                disabledForegroundColor: AppColors.ink,
                minimumSize: const Size.fromHeight(54),
                textStyle: const TextStyle(
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.semiBold,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
