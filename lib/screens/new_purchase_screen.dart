import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/product.dart';
import '../models/purchase.dart';
import '../models/supplier.dart';
import '../services/inventory_repository.dart';
import '../services/purchase_repository.dart';
import '../services/supplier_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_background.dart';
import '../widgets/inventory_widgets.dart';
import '../widgets/purchase_widgets.dart';
import '../widgets/subpage_header.dart';

/// Supplier selection, cart building, and saving for a new purchase.
///
/// Inventory is not touched here. The purchase is saved with Pending Receipt
/// status and only the explicit receiving action changes stock.
class NewPurchaseScreen extends StatefulWidget {
  const NewPurchaseScreen({
    super.key,
    required this.inventoryRepository,
    required this.supplierRepository,
    required this.purchaseRepository,
  });

  final InventoryRepository inventoryRepository;
  final SupplierRepository supplierRepository;
  final PurchaseRepository purchaseRepository;

  @override
  State<NewPurchaseScreen> createState() => _NewPurchaseScreenState();
}

class _NewPurchaseScreenState extends State<NewPurchaseScreen> {
  final List<PurchaseCartItem> _cart = [];
  final Set<String> _invalidQuantityKeys = {};
  final Set<String> _invalidCostKeys = {};

  late final Stream<List<Product>> _productsStream;
  late final Stream<List<Supplier>> _suppliersStream;

  String? _selectedSupplierId;
  PurchasePaymentStatus _paymentStatus = PurchasePaymentStatus.unpaid;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _productsStream = widget.inventoryRepository.watchProducts();
    _suppliersStream = widget.supplierRepository.watchSuppliers();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openAddProduct(List<Product> products) async {
    final available = products.where((product) => !product.isArchived).toList();
    final item = await showDialog<PurchaseCartItem>(
      context: context,
      barrierColor: AppColors.ink.withValues(alpha: 0.72),
      builder: (_) => _AddPurchaseProductDialog(products: available),
    );
    if (item == null || !mounted) return;
    try {
      final List<PurchaseCartItem> updated;
      if (item.isNewProduct) {
        updated = PurchaseCalculator.addNewItem(
          cart: _cart,
          productName: item.productName,
          sackSize: item.sackSize,
          quantitySacks: item.quantitySacks,
          purchaseCostPerSack: item.purchaseCostPerSack,
        );
      } else {
        final product = available.firstWhere(
          (value) => value.id == item.productId,
        );
        updated = PurchaseCalculator.addItem(
          cart: _cart,
          product: product,
          sackSize: item.sackSize,
          quantitySacks: item.quantitySacks,
          purchaseCostPerSack: item.purchaseCostPerSack,
        );
      }
      setState(() {
        _cart
          ..clear()
          ..addAll(updated);
      });
    } on ArgumentError catch (error) {
      _message(error.message.toString());
    }
  }

  void _editQuantity(int index, String rawValue) {
    final item = _cart[index];
    final key = PurchaseCalculator.itemKey(item);
    final quantity = int.tryParse(rawValue);
    if (quantity == null || quantity <= 0) {
      setState(() => _invalidQuantityKeys.add(key));
      return;
    }
    final updated = PurchaseCalculator.updateQuantity(
      cart: _cart,
      index: index,
      quantitySacks: quantity,
    );
    setState(() {
      _invalidQuantityKeys.remove(key);
      _cart
        ..clear()
        ..addAll(updated);
    });
  }

  void _editCost(int index, String rawValue) {
    final item = _cart[index];
    final key = PurchaseCalculator.itemKey(item);
    final cost = double.tryParse(rawValue.replaceAll(',', '').trim());
    if (cost == null || !PurchaseCalculator.isPositiveCost(cost)) {
      setState(() => _invalidCostKeys.add(key));
      return;
    }
    final updated = PurchaseCalculator.updateCost(
      cart: _cart,
      index: index,
      purchaseCostPerSack: cost,
    );
    setState(() {
      _invalidCostKeys.remove(key);
      _cart
        ..clear()
        ..addAll(updated);
    });
  }

  void _removeItem(int index) {
    final item = _cart[index];
    final key = PurchaseCalculator.itemKey(item);
    setState(() {
      _invalidQuantityKeys.remove(key);
      _invalidCostKeys.remove(key);
      _cart.removeAt(index);
    });
  }

  bool get _hasInvalidCart =>
      _invalidQuantityKeys.isNotEmpty || _invalidCostKeys.isNotEmpty;

  Future<void> _savePurchase() async {
    if (_submitting) return;
    if (_selectedSupplierId == null) {
      _message('Select a supplier before saving the purchase.');
      return;
    }
    if (_cart.isEmpty) {
      _message('Add at least one product to the cart.');
      return;
    }
    if (_hasInvalidCart) {
      _message('Fix the highlighted cart quantities or costs first.');
      return;
    }

    setState(() => _submitting = true);
    try {
      await widget.purchaseRepository.createPurchase(
        supplierId: _selectedSupplierId!,
        items: List.unmodifiable(_cart),
        paymentStatus: _paymentStatus,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on PurchaseException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Purchase could not be saved.');
    } finally {
      if (mounted) setState(() => _submitting = false);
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
            child: StreamBuilder<List<Supplier>>(
              stream: _suppliersStream,
              builder: (context, supplierSnapshot) {
                return StreamBuilder<List<Product>>(
                  stream: _productsStream,
                  builder: (context, productSnapshot) {
                    final Widget content;
                    if (productSnapshot.hasError) {
                      content = const _InlinePurchaseState(
                        icon: Icons.error_outline_rounded,
                        message: 'Active products could not be loaded.',
                      );
                    } else if (!productSnapshot.hasData) {
                      content = const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.accent,
                          ),
                        ),
                      );
                    } else {
                      content = _buildBody(
                        supplierSnapshot,
                        productSnapshot.data!,
                      );
                    }
                    return SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SubpageHeader(
                            title: 'New Purchase',
                            onBack: () => Navigator.of(context).pop(),
                          ),
                          const SizedBox(height: 18),
                          content,
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: InventoryPrimaryButton(
                label:
                    'Save Purchase · '
                    '${formatPeso(PurchaseCalculator.total(_cart))}',
                loadingLabel: 'Saving purchase...',
                isLoading: _submitting,
                onPressed:
                    _selectedSupplierId == null ||
                        _cart.isEmpty ||
                        _hasInvalidCart
                    ? null
                    : _savePurchase,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    AsyncSnapshot<List<Supplier>> supplierSnapshot,
    List<Product> products,
  ) {
    final allSuppliers = supplierSnapshot.data ?? const <Supplier>[];
    final suppliers = allSuppliers
        .where((supplier) => !supplier.isArchived && supplier.name.isNotEmpty)
        .toList();
    Supplier? selectedSupplier;
    for (final supplier in suppliers) {
      if (supplier.id == _selectedSupplierId) selectedSupplier = supplier;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PurchaseSectionCard(
          title: 'Supplier',
          child: supplierSnapshot.hasError
              ? const Text(
                  'Suppliers could not be loaded.',
                  style: TextStyle(
                    color: AppColors.danger,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                  ),
                )
              : !supplierSnapshot.hasData
              ? const LinearProgressIndicator(
                  color: AppColors.inkSoft,
                  backgroundColor: AppColors.surfaceMuted,
                )
              : suppliers.isEmpty
              ? const Text(
                  'No suppliers are available. Ask an admin to add suppliers '
                  'in Admin Settings.',
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.medium,
                    height: 1.4,
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const InventoryFieldLabel('Select supplier'),
                    DropdownButtonFormField<String>(
                      key: ValueKey(selectedSupplier?.id ?? 'supplier-empty'),
                      initialValue: selectedSupplier?.id,
                      isExpanded: true,
                      dropdownColor: AppColors.surfaceMuted,
                      iconEnabledColor: AppColors.ink,
                      style: purchaseFieldTextStyle,
                      decoration: purchaseFieldDecoration(
                        hint: 'Choose a supplier',
                      ),
                      selectedItemBuilder: (context) => [
                        for (final supplier in suppliers)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              supplier.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: purchaseFieldTextStyle,
                            ),
                          ),
                      ],
                      items: [
                        for (final supplier in suppliers)
                          DropdownMenuItem(
                            value: supplier.id,
                            child: Text(
                              supplier.name,
                              style: const TextStyle(
                                color: AppColors.ink,
                                fontSize: AppTextSizes.body,
                                fontWeight: AppFontWeights.medium,
                              ),
                            ),
                          ),
                      ],
                      onChanged: (value) =>
                          setState(() => _selectedSupplierId = value),
                    ),
                    if (selectedSupplier != null)
                      _SupplierDetails(supplier: selectedSupplier),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        PurchaseSectionCard(
          title: 'Products',
          trailing: TextButton.icon(
            onPressed: () => _openAddProduct(products),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: const Text('Add Product'),
          ),
          child: _cart.isEmpty
              ? const _EmptyCartMessage()
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var index = 0; index < _cart.length; index++) ...[
                      if (index > 0)
                        const Divider(color: AppColors.border, height: 1),
                      _PurchaseCartLineEditor(
                        key: ValueKey(PurchaseCalculator.itemKey(_cart[index])),
                        item: _cart[index],
                        quantityInvalid: _invalidQuantityKeys.contains(
                          PurchaseCalculator.itemKey(_cart[index]),
                        ),
                        costInvalid: _invalidCostKeys.contains(
                          PurchaseCalculator.itemKey(_cart[index]),
                        ),
                        onQuantityChanged: (value) =>
                            _editQuantity(index, value),
                        onCostChanged: (value) => _editCost(index, value),
                        onRemove: () => _removeItem(index),
                      ),
                    ],
                    const Divider(color: AppColors.border, height: 1),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Total sacks',
                            style: TextStyle(
                              color: AppColors.inkSoft,
                              fontSize: AppTextSizes.body,
                              fontWeight: AppFontWeights.medium,
                            ),
                          ),
                        ),
                        Text(
                          formatSacks(PurchaseCalculator.totalSacks(_cart)),
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: AppTextSizes.body,
                            fontWeight: AppFontWeights.semiBold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 12),
        PurchaseSectionCard(
          title: 'Payment status',
          child: Row(
            children: [
              Expanded(
                child: InventoryChoiceChip(
                  key: const ValueKey('purchase-payment-paid'),
                  label: 'Paid',
                  selected: _paymentStatus == PurchasePaymentStatus.paid,
                  onTap: () => setState(
                    () => _paymentStatus = PurchasePaymentStatus.paid,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InventoryChoiceChip(
                  key: const ValueKey('purchase-payment-unpaid'),
                  label: 'Unpaid',
                  selected: _paymentStatus == PurchasePaymentStatus.unpaid,
                  onTap: () => setState(
                    () => _paymentStatus = PurchasePaymentStatus.unpaid,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AddPurchaseProductDialog extends StatefulWidget {
  const _AddPurchaseProductDialog({required this.products});

  final List<Product> products;

  @override
  State<_AddPurchaseProductDialog> createState() =>
      _AddPurchaseProductDialogState();
}

enum _PurchaseProductMode { existing, newProduct }

const _purchaseDialogLabelStyle = TextStyle(
  color: AppColors.inkSoft,
  fontSize: AppTextSizes.body,
  fontWeight: AppFontWeights.semiBold,
);

class _AddPurchaseProductDialogState extends State<_AddPurchaseProductDialog> {
  final _quantityController = TextEditingController(text: '1');
  final _costController = TextEditingController();
  final _nameController = TextEditingController();

  late _PurchaseProductMode _mode = widget.products.isEmpty
      ? _PurchaseProductMode.newProduct
      : _PurchaseProductMode.existing;
  Product? _product;
  SackSize? _sackSize;

  @override
  void initState() {
    super.initState();
    _product = widget.products.isEmpty ? null : widget.products.first;
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _costController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  int get _quantity => int.tryParse(_quantityController.text.trim()) ?? 0;

  double? get _cost {
    final raw = _costController.text.replaceAll(',', '').trim();
    final value = double.tryParse(raw);
    if (value == null || !value.isFinite) return null;
    return value;
  }

  double get _subtotal {
    final cost = _cost;
    if (cost == null || _quantity <= 0) return 0;
    return _quantity * cost;
  }

  bool get _hasProduct => _mode == _PurchaseProductMode.existing
      ? _product != null
      : _nameController.text.trim().isNotEmpty;

  bool get _newNameTaken =>
      _mode == _PurchaseProductMode.newProduct &&
      widget.products.any(
        (product) =>
            product.name.trim().toLowerCase() ==
            _nameController.text.trim().toLowerCase(),
      );

  bool get _valid =>
      _hasProduct &&
      !_newNameTaken &&
      _sackSize != null &&
      _quantity > 0 &&
      PurchaseCalculator.isPositiveCost(_cost);

  @override
  Widget build(BuildContext context) {
    final hasExisting = widget.products.isNotEmpty;

    final fields = Column(
      key: const ValueKey('purchase-product-fields'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasExisting) ...[
          Row(
            children: [
              Expanded(
                child: InventoryChoiceChip(
                  key: const ValueKey('purchase-product-mode-existing'),
                  label: 'Existing',
                  selected: _mode == _PurchaseProductMode.existing,
                  onTap: () => setState(() {
                    _mode = _PurchaseProductMode.existing;
                    _product ??= widget.products.first;
                  }),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InventoryChoiceChip(
                  key: const ValueKey('purchase-product-mode-new'),
                  label: 'New product',
                  selected: _mode == _PurchaseProductMode.newProduct,
                  onTap: () => setState(() {
                    _mode = _PurchaseProductMode.newProduct;
                    _product = null;
                  }),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        Text(
          _mode == _PurchaseProductMode.existing
              ? 'Rice product'
              : 'New rice product name',
          style: _purchaseDialogLabelStyle,
        ),
        const SizedBox(height: 6),
        if (_mode == _PurchaseProductMode.existing)
          DropdownButtonFormField<String>(
            key: const ValueKey('purchase-product-dropdown'),
            initialValue: _product?.id,
            isExpanded: true,
            dropdownColor: AppColors.surfaceMuted,
            iconEnabledColor: AppColors.ink,
            style: purchaseFieldTextStyle,
            decoration: purchaseFieldDecoration(),
            selectedItemBuilder: (context) => [
              for (final value in widget.products)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: purchaseFieldTextStyle,
                  ),
                ),
            ],
            items: [
              for (final value in widget.products)
                DropdownMenuItem(
                  value: value.id,
                  child: Text(
                    value.name,
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: AppTextSizes.body,
                      fontWeight: AppFontWeights.medium,
                    ),
                  ),
                ),
            ],
            onChanged: (value) {
              final selected = widget.products
                  .where((product) => product.id == value)
                  .firstOrNull;
              setState(() => _product = selected);
            },
          )
        else
          TextFormField(
            key: const ValueKey('purchase-new-product-name'),
            controller: _nameController,
            style: purchaseFieldTextStyle,
            decoration: purchaseFieldDecoration(hint: 'e.g. Sinandomeng')
                .copyWith(
                  errorText: _newNameTaken
                      ? 'This product already exists. Pick Existing instead.'
                      : null,
                ),
            onChanged: (_) => setState(() {}),
          ),
        const SizedBox(height: 12),
        const Text('Sack size', style: _purchaseDialogLabelStyle),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: InventoryChoiceChip(
                key: const ValueKey('purchase-sack-size-25'),
                label: '25 kg sacks',
                selected: _sackSize == SackSize.kg25,
                onTap: () => setState(() => _sackSize = SackSize.kg25),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InventoryChoiceChip(
                key: const ValueKey('purchase-sack-size-50'),
                label: '50 kg sacks',
                selected: _sackSize == SackSize.kg50,
                onTap: () => setState(() => _sackSize = SackSize.kg50),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        const Text('Number of sacks', style: _purchaseDialogLabelStyle),
        const SizedBox(height: 6),
        TextFormField(
          key: const ValueKey('purchase-quantity'),
          controller: _quantityController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          style: purchaseFieldTextStyle,
          decoration: purchaseFieldDecoration().copyWith(
            errorText: _quantityController.text.isNotEmpty && _quantity <= 0
                ? 'Enter at least one sack'
                : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        const Text('Purchase cost per sack', style: _purchaseDialogLabelStyle),
        const SizedBox(height: 6),
        TextFormField(
          key: const ValueKey('purchase-cost-per-sack'),
          controller: _costController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
          ],
          style: purchaseFieldTextStyle,
          decoration: purchaseFieldDecoration(hint: 'Enter supplier cost')
              .copyWith(
                errorText:
                    _costController.text.isNotEmpty &&
                        !PurchaseCalculator.isPositiveCost(_cost)
                    ? 'Enter a cost greater than zero'
                    : null,
              ),
          onChanged: (_) => setState(() {}),
        ),
        const Divider(color: AppColors.border, height: 22),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Subtotal',
                style: TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
            ),
            Text(
              formatPeso(_subtotal),
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: AppTextSizes.cardTitle,
                fontWeight: AppFontWeights.bold,
              ),
            ),
          ],
        ),
      ],
    );

    return Dialog(
      key: const ValueKey('purchase-add-product-dialog'),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 440),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 8, 0),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Add Product',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.screenTitle,
                        fontWeight: AppFontWeights.bold,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    color: AppColors.ink,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                child: fields,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: _valid
                          ? () {
                              final isNew =
                                  _mode == _PurchaseProductMode.newProduct;
                              Navigator.of(context).pop(
                                PurchaseCartItem(
                                  productId: isNew ? '' : _product!.id,
                                  productName: isNew
                                      ? _nameController.text.trim()
                                      : _product!.name,
                                  sackSize: _sackSize!,
                                  quantitySacks: _quantity,
                                  purchaseCostPerSack: _cost!,
                                  isNewProduct: isNew,
                                ),
                              );
                            }
                          : null,
                      child: const Text('Add to Cart'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PurchaseCartLineEditor extends StatefulWidget {
  const _PurchaseCartLineEditor({
    super.key,
    required this.item,
    required this.quantityInvalid,
    required this.costInvalid,
    required this.onQuantityChanged,
    required this.onCostChanged,
    required this.onRemove,
  });

  final PurchaseCartItem item;
  final bool quantityInvalid;
  final bool costInvalid;
  final ValueChanged<String> onQuantityChanged;
  final ValueChanged<String> onCostChanged;
  final VoidCallback onRemove;

  @override
  State<_PurchaseCartLineEditor> createState() =>
      _PurchaseCartLineEditorState();
}

class _PurchaseCartLineEditorState extends State<_PurchaseCartLineEditor> {
  late final TextEditingController _quantityController;
  late final TextEditingController _costController;
  final _quantityFocus = FocusNode();
  final _costFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _quantityController = TextEditingController(
      text: '${widget.item.quantitySacks}',
    );
    _costController = TextEditingController(
      text: _moneyInput(widget.item.purchaseCostPerSack),
    );
  }

  @override
  void didUpdateWidget(covariant _PurchaseCartLineEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    final quantityText = '${widget.item.quantitySacks}';
    if (!_quantityFocus.hasFocus && _quantityController.text != quantityText) {
      _quantityController.text = quantityText;
    }
    final costText = _moneyInput(widget.item.purchaseCostPerSack);
    if (!_costFocus.hasFocus && _costController.text != costText) {
      _costController.text = costText;
    }
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _costController.dispose();
    _quantityFocus.dispose();
    _costFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.item.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.sectionHeader,
                        fontWeight: AppFontWeights.semiBold,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${widget.item.sackSize.label} · '
                      '${formatPeso(widget.item.purchaseCostPerSack)} / sack',
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.regular,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: widget.onRemove,
                tooltip: 'Remove product',
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                color: AppColors.inkSoft,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints.tightFor(
                  width: 36,
                  height: 36,
                ),
                style: IconButton.styleFrom(
                  minimumSize: const Size(36, 36),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, constraints) {
              final quantityField = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _CartFieldLabel('Sacks'),
                  TextFormField(
                    key: const ValueKey('purchase-cart-quantity'),
                    controller: _quantityController,
                    focusNode: _quantityFocus,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: purchaseFieldTextStyle,
                    decoration: purchaseFieldDecoration().copyWith(
                      errorText: widget.quantityInvalid ? 'Min 1' : null,
                    ),
                    onChanged: widget.onQuantityChanged,
                  ),
                ],
              );
              final costField = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _CartFieldLabel('Cost / sack'),
                  TextFormField(
                    key: const ValueKey('purchase-cart-cost'),
                    controller: _costController,
                    focusNode: _costFocus,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                    ],
                    style: purchaseFieldTextStyle,
                    decoration: purchaseFieldDecoration().copyWith(
                      errorText: widget.costInvalid ? 'Invalid cost' : null,
                    ),
                    onChanged: widget.onCostChanged,
                  ),
                ],
              );
              if (constraints.maxWidth < 230) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    quantityField,
                    const SizedBox(height: 10),
                    costField,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: quantityField),
                  const SizedBox(width: 10),
                  Expanded(child: costField),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Subtotal',
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.regular,
                  ),
                ),
              ),
              Text(
                formatPeso(widget.item.subtotal),
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: AppTextSizes.sectionHeader,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CartFieldLabel extends StatelessWidget {
  const _CartFieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.inkSoft,
          fontSize: AppTextSizes.caption,
          fontWeight: AppFontWeights.medium,
        ),
      ),
    );
  }
}

class _SupplierDetails extends StatelessWidget {
  const _SupplierDetails({required this.supplier});

  final Supplier supplier;

  @override
  Widget build(BuildContext context) {
    final details = <String>[
      if (supplier.contactPerson != null) 'Contact: ${supplier.contactPerson}',
      if (supplier.phone != null) 'Phone: ${supplier.phone}',
      if (supplier.address != null) supplier.address!,
    ];
    if (details.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var index = 0; index < details.length; index++) ...[
            if (index > 0) const SizedBox(height: 2),
            Text(
              details[index],
              style: const TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.caption,
                fontWeight: AppFontWeights.regular,
                height: 1.35,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyCartMessage extends StatelessWidget {
  const _EmptyCartMessage();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.add_shopping_cart_rounded,
              color: AppColors.inkSoft,
              size: 18,
            ),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No products added yet.',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Tap Add Product to record what was purchased from this '
                  'supplier.',
                  style: TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.regular,
                    height: 1.35,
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

class _InlinePurchaseState extends StatelessWidget {
  const _InlinePurchaseState({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 26, color: AppColors.ink),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.inkSoft,
              fontSize: AppTextSizes.body,
              fontWeight: AppFontWeights.medium,
            ),
          ),
        ],
      ),
    );
  }
}

String _moneyInput(double value) {
  if ((value - value.roundToDouble()).abs() < 0.000001) {
    return value.toStringAsFixed(0);
  }
  return value.toStringAsFixed(2);
}
