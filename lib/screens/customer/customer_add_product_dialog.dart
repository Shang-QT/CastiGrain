import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/product.dart';
import '../../theme/app_theme.dart';
import '../../utils/inventory_formatters.dart';
import '../../widgets/sale_widgets.dart';
import 'customer_cart_controller.dart';
import 'customer_product_helpers.dart';

/// Product details sheet for the signed-in customer catalog.
///
/// The layout follows the store's profile-card reference: a large rounded hero
/// with a centred product mark, then a detail sheet with icon rows. Brand colors
/// are CastiGrain navy, sage, and gold rather than the reference palette.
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
  late SackSize _size;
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

  double get _subtotal => _quantity * _price;

  bool get _isValid => _quantity > 0 && _quantity <= _available;

  void _changeSize(SackSize size) {
    if (!customerCanSellSackSize(widget.product, size)) return;
    setState(() {
      _size = size;
      final available = widget.cart.availableToAdd(widget.product, size);
      _quantity = available > 0 ? 1 : 0;
      _quantityController.text = '$_quantity';
      _error = null;
    });
  }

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
    final sizes = widget.product.sackSizes
        .where((size) => customerCanSellSackSize(widget.product, size))
        .toList();
    final stock = widget.product.stockSacksFor(_size);

    return Dialog(
      key: const ValueKey('customer-add-product-dialog'),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ProductHero(
                  product: widget.product,
                  size: _size,
                  price: _price,
                  onClose: () => Navigator.of(context).pop(),
                ),
                Flexible(
                  child: Container(
                    width: double.infinity,
                    decoration: const BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(18),
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Center(child: _SheetHandle()),
                          const SizedBox(height: 14),
                          _DetailRow(
                            icon: Icons.sell_outlined,
                            label: 'Selling price',
                            value: '${formatPeso(_price)} / sack',
                            valueColor: AppColors.ink,
                          ),
                          _DetailRow(
                            icon: Icons.inventory_2_outlined,
                            label: 'Available stock',
                            value: '${formatSacks(stock)} available',
                          ),
                          _DetailRow(
                            icon: Icons.straighten_rounded,
                            label: 'Sack size',
                            value: _size.label,
                          ),
                          const SizedBox(height: 12),
                          const _FieldLabel('Choose a sack size'),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 9,
                            runSpacing: 9,
                            children: [
                              for (final size in widget.product.sackSizes)
                                _SizeChoice(
                                  size: size,
                                  selected: size == _size,
                                  enabled: sizes.contains(size),
                                  onTap: () => _changeSize(size),
                                ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          const _FieldLabel('Quantity'),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              _QuantityButton(
                                icon: Icons.remove_rounded,
                                tooltip: 'Decrease quantity',
                                onPressed: _quantity > 1
                                    ? () => _setQuantity(_quantity - 1)
                                    : null,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  key: const ValueKey(
                                    'customer-quantity-field',
                                  ),
                                  controller: _quantityController,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                  ],
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.ink,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                  decoration: saleInputDecoration(
                                    hint: 'Sacks',
                                  ),
                                  onChanged: (value) => setState(() {
                                    _quantity = int.tryParse(value) ?? 0;
                                    _error = null;
                                  }),
                                ),
                              ),
                              const SizedBox(width: 10),
                              _QuantityButton(
                                icon: Icons.add_rounded,
                                tooltip: 'Increase quantity',
                                onPressed: _quantity < _available
                                    ? () => _setQuantity(_quantity + 1)
                                    : null,
                              ),
                            ],
                          ),
                          if (_error != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _error!,
                              style: const TextStyle(
                                color: AppColors.danger,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 15,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Subtotal',
                                    style: TextStyle(
                                      color: AppColors.inkSoft,
                                      fontSize: 13,
                                    ),
                                  ),
                                ),
                                Text(
                                  formatPeso(_subtotal),
                                  style: const TextStyle(
                                    color: AppColors.ink,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            key: const ValueKey('customer-add-to-cart'),
                            onPressed: _isValid ? _addToCart : null,
                            icon: const Icon(
                              Icons.add_shopping_cart_rounded,
                              size: 20,
                            ),
                            label: const Text('Add to Cart'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.accent,
                              foregroundColor: AppColors.ink,
                              disabledBackgroundColor: AppColors.accent
                                  .withValues(alpha: 0.32),
                              disabledForegroundColor: AppColors.ink,
                              minimumSize: const Size.fromHeight(56),
                              textStyle: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(18),
                              ),
                            ),
                          ),
                        ],
                      ),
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

class _ProductHero extends StatelessWidget {
  const _ProductHero({
    required this.product,
    required this.size,
    required this.price,
    required this.onClose,
  });

  final Product product;
  final SackSize size;
  final double price;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
      decoration: const BoxDecoration(color: AppColors.canvas),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Product details',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.ink,
                  fixedSize: const Size(42, 42),
                  side: const BorderSide(color: AppColors.border),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const _ProductMark(),
          const SizedBox(height: 16),
          Text(
            product.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.7,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${size.label} · ${formatPeso(price)} per sack',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Centred product tile with the reference's offset-shadow treatment, using
/// sage and gold instead of the reference's photo colors.
class _ProductMark extends StatelessWidget {
  const _ProductMark();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 168,
      height: 158,
      child: Stack(
        children: [
          Positioned(
            left: 16,
            top: 14,
            child: Container(
              width: 138,
              height: 138,
              decoration: BoxDecoration(
                color: AppColors.accent,
                borderRadius: BorderRadius.circular(30),
              ),
            ),
          ),
          Positioned(
            left: 0,
            top: 0,
            child: Container(
              width: 138,
              height: 138,
              decoration: BoxDecoration(
                color: AppColors.taupeSoft,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: AppColors.border, width: 1.5),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned(
                    right: -18,
                    bottom: -18,
                    child: Container(
                      width: 74,
                      height: 74,
                      decoration: BoxDecoration(
                        color: AppColors.ink.withValues(alpha: 0.06),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.rice_bowl_rounded,
                    size: 70,
                    color: AppColors.ink,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 5,
      decoration: BoxDecoration(
        color: AppColors.inkSoft,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.ink,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.taupeSoft,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.border),
            ),
            child: Icon(icon, color: AppColors.inkSoft, size: 20),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: valueColor ?? AppColors.ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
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

class _SizeChoice extends StatelessWidget {
  const _SizeChoice({
    required this.size,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final SackSize size;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = !enabled
        ? AppColors.inkSoft
        : selected
        ? AppColors.ink
        : AppColors.inkSoft;
    return Material(
      color: selected
          ? AppColors.accent
          : enabled
          ? AppColors.surfaceMuted
          : AppColors.surfaceMuted.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? AppColors.accentDeep : AppColors.border,
            ),
          ),
          child: Text(
            size.label,
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }
}

class _QuantityButton extends StatelessWidget {
  const _QuantityButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: AppColors.surfaceMuted,
        foregroundColor: AppColors.ink,
        disabledBackgroundColor: AppColors.surfaceMuted,
        disabledForegroundColor: AppColors.inkSoft,
        side: const BorderSide(color: AppColors.border),
        fixedSize: const Size(54, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
