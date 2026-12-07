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
      barrierColor: AppColors.navy.withValues(alpha: 0.72),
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
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: AppColors.navy,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: AppBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              tooltip: 'Back',
              icon: const Icon(Icons.arrow_back_rounded),
            ),
            iconTheme: const IconThemeData(color: AppColors.white),
          ),
          body: StreamBuilder<List<Supplier>>(
            stream: _suppliersStream,
            builder: (context, supplierSnapshot) {
              return StreamBuilder<List<Product>>(
                stream: _productsStream,
                builder: (context, productSnapshot) {
                  if (productSnapshot.hasError) {
                    return _InlinePurchaseState(
                      icon: Icons.error_outline_rounded,
                      message: 'Active products could not be loaded.',
                    );
                  }
                  if (!productSnapshot.hasData) {
                    return const Center(
                      child: CircularProgressIndicator(color: AppColors.accent),
                    );
                  }
                  final products = productSnapshot.data!;
                  return _buildBody(supplierSnapshot, products);
                },
              );
            },
          ),
          bottomNavigationBar: SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
              decoration: BoxDecoration(
                color: AppColors.navy.withValues(alpha: 0.96),
                border: Border(
                  top: BorderSide(
                    color: AppColors.sage.withValues(alpha: 0.08),
                  ),
                ),
              ),
              child: FilledButton(
                onPressed:
                    _submitting ||
                        _selectedSupplierId == null ||
                        _cart.isEmpty ||
                        _hasInvalidCart
                    ? null
                    : _savePurchase,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accent,
                  foregroundColor: AppColors.navy,
                  disabledBackgroundColor: AppColors.accent.withValues(
                    alpha: 0.45,
                  ),
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(
                        'Save Purchase · ${formatPeso(PurchaseCalculator.total(_cart))}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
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

    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SubpageHeader(title: 'New Purchase'),
          const SizedBox(height: 18),
          PurchaseSectionCard(
            title: 'Supplier',
            child: supplierSnapshot.hasError
                ? const Text(
                    'Suppliers could not be loaded.',
                    style: TextStyle(color: AppColors.danger, fontSize: 12),
                  )
                : !supplierSnapshot.hasData
                ? const LinearProgressIndicator(
                    color: AppColors.accent,
                    backgroundColor: AppColors.surfaceRaised,
                  )
                : suppliers.isEmpty
                ? const Text(
                    'No suppliers are available. Ask an admin to add suppliers '
                    'in Admin Settings.',
                    style: TextStyle(
                      color: AppColors.mist,
                      fontSize: 12,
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
                        dropdownColor: AppColors.surfaceRaised,
                        iconEnabledColor: AppColors.navy,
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
                                  color: AppColors.white,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                        ],
                        onChanged: (value) =>
                            setState(() => _selectedSupplierId = value),
                      ),
                      if (selectedSupplier != null) ...[
                        const SizedBox(height: 12),
                        _SupplierSnapshot(supplier: selectedSupplier),
                      ],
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
                    children: [
                      for (var index = 0; index < _cart.length; index++)
                        _PurchaseCartLineEditor(
                          key: ValueKey(
                            PurchaseCalculator.itemKey(_cart[index]),
                          ),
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
                  ),
          ),
          const SizedBox(height: 12),
          PurchaseSectionCard(
            title: 'Purchase total',
            child: Column(
              children: [
                PurchaseDetailRow(
                  'Total sacks',
                  formatSacks(PurchaseCalculator.totalSacks(_cart)),
                ),
                PurchaseDetailRow(
                  'Total purchase cost',
                  formatPeso(PurchaseCalculator.total(_cart)),
                  valueColor: AppColors.accent,
                ),
                const Divider(color: AppColors.mistDim, height: 20),
                const PurchaseDetailRow(
                  'Status',
                  'Pending',
                  valueColor: AppColors.accent,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PurchaseSectionCard(
            title: 'Payment status',
            child: Column(
              children: [
                _PaymentStatusOption(
                  title: 'Paid',
                  selected: _paymentStatus == PurchasePaymentStatus.paid,
                  onTap: () => setState(
                    () => _paymentStatus = PurchasePaymentStatus.paid,
                  ),
                ),
                _PaymentStatusOption(
                  title: 'Unpaid',
                  selected: _paymentStatus == PurchasePaymentStatus.unpaid,
                  onTap: () => setState(
                    () => _paymentStatus = PurchasePaymentStatus.unpaid,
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

class _AddPurchaseProductDialog extends StatefulWidget {
  const _AddPurchaseProductDialog({required this.products});

  final List<Product> products;

  @override
  State<_AddPurchaseProductDialog> createState() =>
      _AddPurchaseProductDialogState();
}

enum _PurchaseProductMode { existing, newProduct }

const _purchaseDialogLabelStyle = TextStyle(
  color: AppColors.mist,
  fontSize: 11,
  fontWeight: FontWeight.w600,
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

    final fields = Container(
      key: const ValueKey('purchase-product-fields'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.12)),
      ),
      child: Column(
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
              dropdownColor: AppColors.surfaceRaised,
              iconEnabledColor: AppColors.navy,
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
                        color: AppColors.white,
                        fontSize: 13,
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
                  icon: Icons.inventory_2_outlined,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: InventoryChoiceChip(
                  key: const ValueKey('purchase-sack-size-50'),
                  label: '50 kg sacks',
                  selected: _sackSize == SackSize.kg50,
                  onTap: () => setState(() => _sackSize = SackSize.kg50),
                  icon: Icons.inventory_2_outlined,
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
          const Text(
            'Purchase cost per sack',
            style: _purchaseDialogLabelStyle,
          ),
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
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: AppColors.sage.withValues(alpha: 0.12)),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Subtotal',
                    style: TextStyle(color: AppColors.mist, fontSize: 11),
                  ),
                ),
                Text(
                  formatPeso(_subtotal),
                  style: const TextStyle(
                    color: AppColors.accent,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Dialog(
      key: const ValueKey('purchase-add-product-dialog'),
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.sage.withValues(alpha: 0.18)),
          boxShadow: [
            BoxShadow(
              color: AppColors.navyDeep.withValues(alpha: 0.65),
              blurRadius: 28,
              offset: const Offset(0, 14),
            ),
          ],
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
                    color: AppColors.accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.add_box_outlined,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Add Product',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'Add stock to this purchase',
                        style: TextStyle(color: AppColors.mist, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded),
                  color: AppColors.mist,
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 18),
            Flexible(child: SingleChildScrollView(child: fields)),
            const SizedBox(height: 18),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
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
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add to Cart'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accent,
                      foregroundColor: AppColors.navy,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),
              ],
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
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(13),
      ),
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
                        color: AppColors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${widget.item.sackSize.label} · '
                      '${formatPeso(widget.item.purchaseCostPerSack)} / sack',
                      style: const TextStyle(
                        color: AppColors.mist,
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: widget.onRemove,
                icon: const Icon(Icons.delete_outline_rounded),
                color: AppColors.danger,
                tooltip: 'Remove product',
              ),
            ],
          ),
          const SizedBox(height: 8),
          LayoutBuilder(
            builder: (context, constraints) {
              final quantityField = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const InventoryFieldLabel('Sacks'),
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
                  const InventoryFieldLabel('Cost / sack'),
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
              if (constraints.maxWidth < 320) {
                return Column(
                  children: [
                    quantityField,
                    const SizedBox(height: 8),
                    costField,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: quantityField),
                  const SizedBox(width: 8),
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
                  style: TextStyle(color: AppColors.mist, fontSize: 10.5),
                ),
              ),
              Text(
                formatPeso(widget.item.subtotal),
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SupplierSnapshot extends StatelessWidget {
  const _SupplierSnapshot({required this.supplier});

  final Supplier supplier;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            supplier.name,
            style: const TextStyle(
              color: AppColors.sageLight,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
          if (supplier.contactPerson != null) ...[
            const SizedBox(height: 3),
            Text(
              'Contact: ${supplier.contactPerson}',
              style: const TextStyle(color: AppColors.mist, fontSize: 10.5),
            ),
          ],
          if (supplier.phone != null) ...[
            const SizedBox(height: 2),
            Text(
              'Phone: ${supplier.phone}',
              style: const TextStyle(color: AppColors.mist, fontSize: 10.5),
            ),
          ],
          if (supplier.address != null) ...[
            const SizedBox(height: 2),
            Text(
              supplier.address!,
              style: const TextStyle(color: AppColors.mist, fontSize: 10.5),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(13),
      ),
      child: const Column(
        children: [
          Icon(
            Icons.add_shopping_cart_rounded,
            color: AppColors.mist,
            size: 24,
          ),
          SizedBox(height: 7),
          Text(
            'No products added yet.',
            style: TextStyle(
              color: AppColors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: 3),
          Text(
            'Tap Add Product to record what was purchased from this supplier.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.mist, fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}

class _PaymentStatusOption extends StatelessWidget {
  const _PaymentStatusOption({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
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
                color: selected ? AppColors.accent : AppColors.mist,
                size: 21,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: AppColors.sage.withValues(alpha: 0.1)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 26, color: AppColors.mist),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.mist, fontSize: 12),
              ),
            ],
          ),
        ),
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
