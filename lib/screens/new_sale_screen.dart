import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/product.dart';
import '../models/sale.dart';
import '../services/inventory_repository.dart';
import '../services/sales_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_background.dart';
import '../widgets/inventory_widgets.dart';
import '../widgets/sale_widgets.dart';
import '../widgets/subpage_header.dart';

class NewSaleScreen extends StatefulWidget {
  const NewSaleScreen({
    super.key,
    required this.inventoryRepository,
    required this.salesRepository,
  });

  final InventoryRepository inventoryRepository;
  final SalesRepository salesRepository;

  @override
  State<NewSaleScreen> createState() => _NewSaleScreenState();
}

class _NewSaleScreenState extends State<NewSaleScreen> {
  final _catalogSearchController = TextEditingController();
  final List<SaleCartItem> _cart = [];
  final Set<String> _invalidCartItems = {};
  late final Stream<List<Product>> _productsStream;
  String _catalogSearch = '';
  SackSize? _sizeFilter;
  SalePaymentMethod _paymentMethod = SalePaymentMethod.cash;
  int _stage = 0;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _productsStream = widget.inventoryRepository.watchProducts();
  }

  @override
  void dispose() {
    _catalogSearchController.dispose();
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _cartItemKey(SaleCartItem item) =>
      '${item.productId}_${item.sackSize.kilograms}';

  int _availableToAdd(Product product, SackSize size) {
    final inCart = _cart
        .where((item) => item.productId == product.id && item.sackSize == size)
        .fold<int>(0, (total, item) => total + item.quantitySacks);
    final remaining = product.stockSacksFor(size).floor() - inCart;
    return remaining > 0 ? remaining : 0;
  }

  Future<void> _promptAddToCart(Product product, SackSize size) async {
    final available = _availableToAdd(product, size);
    if (available < 1) {
      _message('No more ${size.label} sacks are available to add.');
      return;
    }

    final quantity = await showDialog<int>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (dialogContext) {
        var quantity = 1;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isValid = quantity > 0 && quantity <= available;
            return Dialog(
              key: const ValueKey('add-to-cart-dialog'),
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 24,
              ),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 420),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.ink.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.add_shopping_cart_rounded,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Add to cart',
                                style: TextStyle(
                                  color: AppColors.ink,
                                  fontSize: AppTextSizes.screenTitle,
                                  fontWeight: AppFontWeights.bold,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Choose a quantity to add',
                                style: TextStyle(
                                  color: AppColors.inkSoft,
                                  fontSize: AppTextSizes.body,
                                  fontWeight: AppFontWeights.medium,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(dialogContext),
                          icon: const Icon(Icons.close_rounded),
                          color: AppColors.ink,
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.ink.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.grain_rounded,
                              color: AppColors.ink,
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.ink,
                                    fontSize: AppTextSizes.cardTitle,
                                    fontWeight: AppFontWeights.bold,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${size.label} | ${_priceLabel(product, size)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppColors.inkSoft,
                                    fontSize: AppTextSizes.caption,
                                    fontWeight: AppFontWeights.regular,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Quantity',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.body,
                        fontWeight: AppFontWeights.semiBold,
                      ),
                    ),
                    const SizedBox(height: 7),
                    TextFormField(
                      key: const ValueKey('add-to-cart-quantity'),
                      initialValue: '1',
                      autofocus: true,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.body,
                        fontWeight: AppFontWeights.semiBold,
                      ),
                      decoration: saleInputDecoration(hint: 'Enter quantity')
                          .copyWith(
                            errorText: isValid
                                ? null
                                : 'Enter 1 to $available sacks',
                          ),
                      onChanged: (value) => setDialogState(
                        () => quantity = int.tryParse(value) ?? 0,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.inventory_2_outlined,
                            color: AppColors.ink,
                            size: 17,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '$available sacks available',
                            style: const TextStyle(
                              color: AppColors.inkSoft,
                              fontSize: AppTextSizes.caption,
                              fontWeight: AppFontWeights.medium,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialogContext),
                          child: const Text('Cancel'),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: isValid
                                ? () => Navigator.pop(dialogContext, quantity)
                                : null,
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Add to cart'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.accent,
                              foregroundColor: AppColors.ink,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    if (quantity != null && mounted) _addItem(product, size, quantity);
  }

  void _addItem(Product product, SackSize size, int quantity) {
    try {
      final updated = SalesCalculator.addItem(
        cart: _cart,
        product: product,
        sackSize: size,
        quantitySacks: quantity,
      );
      setState(() {
        _cart
          ..clear()
          ..addAll(updated);
        _invalidCartItems.remove('${product.id}_${size.kilograms}');
      });
    } on ArgumentError catch (error) {
      _message(error.message.toString());
    }
  }

  void _editCartQuantity(int index, String rawValue, Product? product) {
    final item = _cart[index];
    final key = _cartItemKey(item);
    final quantity = int.tryParse(rawValue);
    final maxQuantity = product?.stockSacksFor(item.sackSize).floor() ?? 0;
    if (quantity == null ||
        quantity < 1 ||
        quantity > maxQuantity ||
        product == null) {
      setState(() => _invalidCartItems.add(key));
      return;
    }
    try {
      final updated = SalesCalculator.updateQuantity(
        cart: _cart,
        index: index,
        quantitySacks: quantity,
        product: product,
      );
      setState(() {
        _invalidCartItems.remove(key);
        _cart
          ..clear()
          ..addAll(updated);
      });
    } on ArgumentError catch (error) {
      setState(() => _invalidCartItems.add(key));
      _message(error.message.toString());
    }
  }

  void _removeCartItem(int index) {
    setState(() {
      _invalidCartItems.remove(_cartItemKey(_cart[index]));
      _cart.removeAt(index);
    });
  }

  void _goToStage(int stage) {
    FocusScope.of(context).unfocus();
    setState(() => _stage = stage);
  }

  Future<void> _completeSale() async {
    if (_submitting || _cart.isEmpty || _invalidCartItems.isNotEmpty) return;
    setState(() => _submitting = true);
    try {
      await widget.salesRepository.completeSale(
        items: List.unmodifiable(_cart),
        paymentMethod: _paymentMethod,
        customer: null,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on SalesException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Sale could not be completed.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final titles = ['New Sale', 'Shopping Cart', 'Payment'];
    return PopScope(
      canPop: _stage == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _stage > 0) _goToStage(_stage - 1);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: AppColors.surface,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: AppBackground(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            appBar: AppBar(
              automaticallyImplyLeading: false,
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                onPressed: () {
                  if (_stage == 0) {
                    Navigator.of(context).pop();
                  } else {
                    _goToStage(_stage - 1);
                  }
                },
                icon: const Icon(
                  Icons.arrow_back_rounded,
                  color: AppColors.ink,
                ),
              ),
              iconTheme: const IconThemeData(color: AppColors.ink),
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                  child: SubpageHeader(title: titles[_stage]),
                ),
                Expanded(
                  child: StreamBuilder<List<Product>>(
                    stream: _productsStream,
                    builder: (context, productSnapshot) {
                      if (productSnapshot.hasError) {
                        return SaleInlineState(
                          icon: Icons.error_outline_rounded,
                          iconColor: AppColors.ink,
                          message: 'Active products could not be loaded.',
                          action: TextButton(
                            onPressed: () => setState(() {}),
                            child: const Text('Retry'),
                          ),
                        );
                      }
                      if (!productSnapshot.hasData) {
                        return const Center(
                          child: CircularProgressIndicator(
                            color: AppColors.inkSoft,
                          ),
                        );
                      }
                      final products = productSnapshot.data!
                          .where((product) => !product.isArchived)
                          .toList();
                      return switch (_stage) {
                        0 => _buildCatalog(products),
                        1 => _buildCart(products),
                        _ => _buildPayment(),
                      };
                    },
                  ),
                ),
              ],
            ),
            bottomNavigationBar: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
                decoration: const BoxDecoration(
                  color: AppColors.taupeWash,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: _buildStageAction(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCatalog(List<Product> products) {
    final query = _catalogSearch.trim().toLowerCase();
    final options = <({Product product, SackSize size})>[];
    for (final product in products) {
      if (query.isNotEmpty && !product.name.toLowerCase().contains(query)) {
        continue;
      }
      for (final size in product.sackSizes) {
        if (_sizeFilter == null || _sizeFilter == size) {
          options.add((product: product, size: size));
        }
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
          child: _SearchInput(
            controller: _catalogSearchController,
            hintText: 'Search products',
            onChanged: (value) => setState(() => _catalogSearch = value),
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 10),
          child: Row(
            children: [
              _sizeFilterChip('All sizes', null),
              const SizedBox(width: 8),
              _sizeFilterChip('25 kg', SackSize.kg25),
              const SizedBox(width: 8),
              _sizeFilterChip('50 kg', SackSize.kg50),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 8),
          child: Row(
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                color: AppColors.ink,
                size: 17,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Available Products',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.sectionHeader,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
              ),
              Text(
                '${options.length} options',
                style: const TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: AppTextSizes.caption,
                  fontWeight: AppFontWeights.medium,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: options.isEmpty
              ? SaleInlineState(
                  icon: Icons.inventory_2_outlined,
                  iconColor: AppColors.ink,
                  message: products.isEmpty
                      ? 'Add active products in Inventory first.'
                      : 'No products match your search and sack-size filter.',
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 16),
                  itemCount: options.length,
                  itemBuilder: (context, index) {
                    final option = options[index];
                    final product = option.product;
                    final size = option.size;
                    final price = product.sellingPrice(size);
                    final canAdd =
                        SalesCalculator.hasUsableSackStock(product) &&
                        _availableToAdd(product, size) > 0 &&
                        price != null;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: SaleSectionCard(
                        title: product.name,
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    size.label,
                                    style: const TextStyle(
                                      color: AppColors.inkSoft,
                                      fontSize: AppTextSizes.body,
                                      fontWeight: AppFontWeights.semiBold,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    _stockLabel(product, size),
                                    style: const TextStyle(
                                      color: AppColors.inkSoft,
                                      fontSize: AppTextSizes.caption,
                                      fontWeight: AppFontWeights.regular,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _priceLabel(product, size),
                                    style: const TextStyle(
                                      color: AppColors.ink,
                                      fontSize: AppTextSizes.cardTitle,
                                      fontWeight: AppFontWeights.bold,
                                    ),
                                  ),
                                  if (!SalesCalculator.hasUsableSackStock(
                                    product,
                                  )) ...[
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Record stock separately for each supported size in Inventory.',
                                      style: TextStyle(
                                        color: AppColors.danger,
                                        fontSize: AppTextSizes.caption,
                                        fontWeight: AppFontWeights.medium,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton.icon(
                              onPressed: canAdd
                                  ? () => _promptAddToCart(product, size)
                                  : null,
                              icon: const Icon(Icons.add_rounded, size: 18),
                              label: const Text('Add product'),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _sizeFilterChip(String label, SackSize? size) => ChoiceChip(
    label: Text(label),
    selected: _sizeFilter == size,
    onSelected: (_) => setState(() => _sizeFilter = size),
    selectedColor: AppColors.accent,
    backgroundColor: AppColors.surface,
    labelStyle: TextStyle(
      color: _sizeFilter == size ? AppColors.ink : AppColors.inkSoft,
      fontSize: AppTextSizes.body,
      fontWeight: AppFontWeights.medium,
    ),
  );

  Widget _buildCart(List<Product> products) {
    if (_cart.isEmpty) {
      return SaleInlineState(
        icon: Icons.shopping_cart_outlined,
        iconColor: AppColors.ink,
        message: 'Your cart is empty.',
        action: TextButton(
          onPressed: () => _goToStage(0),
          child: const Text('Browse products'),
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
      children: [
        SaleSectionCard(
          title: 'Items · ${formatSacks(SalesCalculator.totalSacks(_cart))}',
          child: Column(
            children: [
              for (var index = 0; index < _cart.length; index++)
                _CartLineEditor(
                  key: ValueKey(_cartItemKey(_cart[index])),
                  item: _cart[index],
                  stock: products
                      .where((product) => product.id == _cart[index].productId)
                      .firstOrNull
                      ?.stockSacksFor(_cart[index].sackSize)
                      .floor(),
                  invalid: _invalidCartItems.contains(
                    _cartItemKey(_cart[index]),
                  ),
                  onQuantityChanged: (value) => _editCartQuantity(
                    index,
                    value,
                    products
                        .where(
                          (product) => product.id == _cart[index].productId,
                        )
                        .firstOrNull,
                  ),
                  onRemove: () => _removeCartItem(index),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SaleSectionCard(
          title: 'Order total',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SaleDetailRow(
                'Total sacks',
                formatSacks(SalesCalculator.totalSacks(_cart)),
              ),
              SaleDetailRow(
                'Grand total',
                formatPeso(SalesCalculator.grandTotal(_cart)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPayment() => ListView(
    padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
    children: [
      SaleSectionCard(
        title:
            'Sale summary · ${formatSacks(SalesCalculator.totalSacks(_cart))}',
        child: Column(
          children: [
            for (final item in _cart)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                          const SizedBox(height: 3),
                          Text(
                            '${item.sackSize.label} · ${item.quantitySacks} sacks × ${formatPeso(item.pricePerSack)}',
                            style: const TextStyle(
                              color: AppColors.inkSoft,
                              fontSize: AppTextSizes.caption,
                              fontWeight: AppFontWeights.regular,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatPeso(item.subtotal),
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.cardTitle,
                        fontWeight: AppFontWeights.bold,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(color: AppColors.taupe),
            SaleDetailRow(
              'Grand total',
              formatPeso(SalesCalculator.grandTotal(_cart)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      SaleSectionCard(
        title: 'Payment method',
        child: Column(
          children: [
            _PaymentOption(
              title: 'Cash',
              selected: _paymentMethod == SalePaymentMethod.cash,
              onTap: () =>
                  setState(() => _paymentMethod = SalePaymentMethod.cash),
            ),
            _PaymentOption(
              title: 'Credit',
              selected: _paymentMethod == SalePaymentMethod.credit,
              onTap: () =>
                  setState(() => _paymentMethod = SalePaymentMethod.credit),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _buildStageAction() {
    final totalSacks = SalesCalculator.totalSacks(_cart);
    final disabled =
        _submitting || _cart.isEmpty || _invalidCartItems.isNotEmpty;
    final label = switch (_stage) {
      0 => 'Go to Cart · ${formatSacks(totalSacks)}',
      1 => 'Checkout · ${formatPeso(SalesCalculator.grandTotal(_cart))}',
      _ => 'Complete Sale · ${formatPeso(SalesCalculator.grandTotal(_cart))}',
    };
    return FilledButton(
      onPressed: disabled
          ? null
          : () {
              if (_stage < 2) {
                _goToStage(_stage + 1);
              } else {
                _completeSale();
              }
            },
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.ink,
        disabledBackgroundColor: AppColors.accent.withValues(alpha: 0.45),
        minimumSize: const Size.fromHeight(50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: _submitting
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(
              label,
              style: const TextStyle(
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.semiBold,
              ),
            ),
    );
  }
}

class _CartLineEditor extends StatelessWidget {
  const _CartLineEditor({
    super.key,
    required this.item,
    required this.stock,
    required this.invalid,
    required this.onQuantityChanged,
    required this.onRemove,
  });

  final SaleCartItem item;
  final int? stock;
  final bool invalid;
  final ValueChanged<String> onQuantityChanged;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 9),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(13),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.productName,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: AppTextSizes.body,
                      fontWeight: AppFontWeights.semiBold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.sackSize.label} · ${formatPeso(item.pricePerSack)} / sack',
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
              icon: const Icon(Icons.delete_outline_rounded),
              color: AppColors.ink,
              tooltip: 'Remove product',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            SizedBox(
              width: 104,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const InventoryFieldLabel('Quantity'),
                  TextFormField(
                    initialValue: '${item.quantitySacks}',
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: saleInputDecoration(hint: 'Sacks')
                        .copyWith(errorText: invalid ? 'Check stock' : null),
                    onChanged: onQuantityChanged,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Available: ${stock == null ? 'unavailable' : '$stock sacks'}',
                style: const TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: AppTextSizes.caption,
                  fontWeight: AppFontWeights.regular,
                ),
              ),
            ),
            Text(
              formatPeso(item.subtotal),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: AppTextSizes.cardTitle,
                fontWeight: AppFontWeights.bold,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

String _stockLabel(Product product, SackSize size) {
  if (!_hasExplicitSackStock(product, size) && product.sackSizes.length > 1) {
    return 'Stock not set for this size';
  }
  final stock = product.stockSacksFor(size);
  final status = stock <= 0
      ? ' · Out of stock'
      : product.isLowStockFor(size)
      ? ' · Low stock'
      : '';
  return 'Stock: ${formatSacks(stock)}$status';
}

String _priceLabel(Product product, SackSize size) {
  final price = product.sellingPrice(size);
  return price == null ? 'Price not set' : '${formatPeso(price)} / sack';
}

bool _hasExplicitSackStock(Product product, SackSize size) =>
    size == SackSize.kg25
    ? product.stock25KgSacks != null
    : product.stock50KgSacks != null;

class _PaymentOption extends StatelessWidget {
  const _PaymentOption({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: AppColors.ink,
              size: 21,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Text(
                title,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SearchInput extends StatelessWidget {
  const _SearchInput({
    required this.controller,
    required this.onChanged,
    this.hintText = 'Search transactions',
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String hintText;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    onChanged: onChanged,
    style: const TextStyle(
      color: AppColors.ink,
      fontSize: AppTextSizes.body,
      fontWeight: AppFontWeights.medium,
    ),
    decoration: InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        color: AppColors.inkSoft,
        fontSize: AppTextSizes.body,
        fontWeight: AppFontWeights.medium,
      ),
      prefixIcon: const Icon(
        Icons.search_rounded,
        color: AppColors.ink,
        size: 20,
      ),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
    ),
  );
}
