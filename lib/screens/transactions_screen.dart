import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/product.dart';
import '../models/sale.dart';
import '../services/firestore_sales_repository.dart';
import '../services/inventory_repository.dart';
import '../services/sales_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_header.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({
    super.key,
    required this.inventoryRepository,
    required this.isActive,
    this.salesRepository,
  });

  final InventoryRepository inventoryRepository;
  final SalesRepository? salesRepository;
  final bool isActive;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  late final SalesRepository _salesRepository =
      widget.salesRepository ?? FirestoreSalesRepository();
  final _searchController = TextEditingController();
  Stream<List<SaleTransaction>>? _salesStream;

  int _tabIndex = 0;
  String _paymentFilter = 'All';
  String _dateFilter = 'All time';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _startSalesStream();
  }

  @override
  void didUpdateWidget(covariant TransactionsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      _startSalesStream();
    }
  }

  void _startSalesStream() {
    _salesStream = widget.isActive ? _salesRepository.watchSales() : null;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openNewSale() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NewSaleScreen(
          inventoryRepository: widget.inventoryRepository,
          salesRepository: _salesRepository,
        ),
      ),
    );
    if (created == true && mounted) {
      _showMessage('Sale completed and inventory updated.');
    }
  }

  Future<void> _openDetails(SaleTransaction sale) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) =>
            SaleDetailsScreen(sale: sale, salesRepository: _salesRepository),
      ),
    );
  }

  List<SaleTransaction> _filterSales(List<SaleTransaction> sales) {
    final now = DateTime.now();
    final search = _search.trim().toLowerCase();
    return sales.where((sale) {
      if (_paymentFilter == 'Paid' &&
          sale.paymentStatus != SalePaymentStatus.paid) {
        return false;
      }
      if (_paymentFilter == 'Unpaid' &&
          sale.paymentStatus != SalePaymentStatus.unpaid) {
        return false;
      }
      if (_dateFilter == 'Today' && !_sameDay(sale.transactionDate, now)) {
        return false;
      }
      if (_dateFilter == '7 days' &&
          sale.transactionDate.isBefore(
            now.subtract(const Duration(days: 7)),
          )) {
        return false;
      }
      if (_dateFilter == '30 days' &&
          sale.transactionDate.isBefore(
            now.subtract(const Duration(days: 30)),
          )) {
        return false;
      }
      if (search.isNotEmpty &&
          !sale.transactionNumber.toLowerCase().contains(search)) {
        return false;
      }
      return true;
    }).toList();
  }

  bool _sameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  Widget _salesContent(List<SaleTransaction> records) {
    final sales = _filterSales(records);
    if (sales.isEmpty) {
      return _InlineState(
        icon: Icons.receipt_long_rounded,
        message: records.isEmpty
            ? 'No sales recorded yet.'
            : 'No sales match these filters.',
      );
    }
    return Column(
      children: [
        for (final sale in sales) ...[
          _SaleHistoryCard(sale: sale, onTap: () => _openDetails(sale)),
          const SizedBox(height: 9),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) return const SizedBox.shrink();
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 126),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppHeader(
              onNotifications: () => _showMessage('No new notifications.'),
              onProfile: () =>
                  _showMessage('Profile settings are unavailable.'),
            ),
            const SizedBox(height: 24),
            const _PageHeading(),
            const SizedBox(height: 18),
            _SalesPurchaseTabs(
              selectedIndex: _tabIndex,
              onChanged: (value) => setState(() => _tabIndex = value),
            ),
            if (_tabIndex == 1) ...[
              const SizedBox(height: 18),
              const _PurchasesPlaceholder(),
            ] else ...[
              const SizedBox(height: 18),
              SizedBox(
                height: 48,
                child: FilledButton.icon(
                  onPressed: _openNewSale,
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 19),
                  label: const Text('New Sale'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.navy,
                    textStyle: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              _SearchInput(
                controller: _searchController,
                hintText: 'Search transaction number',
                onChanged: (value) => setState(() => _search = value),
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final payment = _FilterDropdown(
                    value: _paymentFilter,
                    values: const ['All', 'Paid', 'Unpaid'],
                    label: 'Payment',
                    onChanged: (value) =>
                        setState(() => _paymentFilter = value),
                  );
                  final date = _FilterDropdown(
                    value: _dateFilter,
                    values: const ['All time', 'Today', '7 days', '30 days'],
                    label: 'Date',
                    onChanged: (value) => setState(() => _dateFilter = value),
                  );
                  if (constraints.maxWidth < 340) {
                    return Column(
                      children: [payment, const SizedBox(height: 8), date],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: payment),
                      const SizedBox(width: 10),
                      Expanded(child: date),
                    ],
                  );
                },
              ),
              const SizedBox(height: 22),
              StreamBuilder<List<SaleTransaction>>(
                stream: _salesStream,
                builder: (context, snapshot) {
                  final content = snapshot.hasError
                      ? _InlineState(
                          icon: Icons.error_outline_rounded,
                          message: 'Sales could not be loaded.',
                          action: TextButton(
                            onPressed: () => setState(_startSalesStream),
                            child: const Text('Retry'),
                          ),
                        )
                      : !snapshot.hasData
                      ? const Padding(
                          padding: EdgeInsets.all(28),
                          child: Center(
                            child: CircularProgressIndicator(
                              color: AppColors.accent,
                            ),
                          ),
                        )
                      : _salesContent(snapshot.data!);
                  return Column(
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Sales history',
                              style: TextStyle(
                                color: AppColors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const Text(
                            'Latest',
                            style: TextStyle(
                              color: AppColors.mist,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      content,
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PageHeading extends StatelessWidget {
  const _PageHeading();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'TRANSACTIONS',
        style: TextStyle(
          color: AppColors.mist,
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 1.5,
        ),
      ),
      SizedBox(height: 6),
      Text(
        'Sales',
        style: TextStyle(
          color: AppColors.white,
          fontSize: 27,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.7,
        ),
      ),
      SizedBox(height: 5),
      Text(
        'Track sack sales, payments, and credit balances.',
        style: TextStyle(color: AppColors.mist, fontSize: 13),
      ),
    ],
  );
}

class _SalesPurchaseTabs extends StatelessWidget {
  const _SalesPurchaseTabs({
    required this.selectedIndex,
    required this.onChanged,
  });

  final int selectedIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          for (var index = 0; index < 2; index++)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: index == 0 ? 5 : 0),
                child: Material(
                  color: selectedIndex == index
                      ? AppColors.sage
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(11),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(11),
                    onTap: () => onChanged(index),
                    child: SizedBox(
                      height: 42,
                      child: Center(
                        child: Text(
                          index == 0 ? 'Sales' : 'Purchases',
                          style: TextStyle(
                            color: selectedIndex == index
                                ? AppColors.navy
                                : AppColors.mist,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PurchasesPlaceholder extends StatelessWidget {
  const _PurchasesPlaceholder();

  @override
  Widget build(BuildContext context) => const _InlineState(
    icon: Icons.inventory_2_outlined,
    message: 'Purchases are not available yet.',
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
    style: const TextStyle(color: AppColors.white, fontSize: 13),
    decoration: InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(color: AppColors.mistDim, fontSize: 12),
      prefixIcon: const Icon(
        Icons.search_rounded,
        color: AppColors.mist,
        size: 20,
      ),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: AppColors.sage.withValues(alpha: 0.12)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: BorderSide(color: AppColors.sage.withValues(alpha: 0.12)),
      ),
    ),
  );
}

class _FilterDropdown extends StatelessWidget {
  const _FilterDropdown({
    required this.value,
    required this.values,
    required this.label,
    required this.onChanged,
  });

  final String value;
  final List<String> values;
  final String label;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: value,
    dropdownColor: AppColors.surfaceRaised,
    style: const TextStyle(color: AppColors.white, fontSize: 12),
    decoration: InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: AppColors.mist, fontSize: 11),
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.sage.withValues(alpha: 0.12)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: AppColors.sage.withValues(alpha: 0.12)),
      ),
    ),
    items: [
      for (final option in values)
        DropdownMenuItem(value: option, child: Text(option)),
    ],
    onChanged: (next) {
      if (next != null) onChanged(next);
    },
  );
}

class _SaleHistoryCard extends StatelessWidget {
  const _SaleHistoryCard({required this.sale, required this.onTap});

  final SaleTransaction sale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final voided = sale.status == SaleStatus.voided;
    final itemLabel =
        '${sale.items.length} ${sale.items.length == 1 ? 'item' : 'items'}'
        ' · ${formatSacks(sale.totalSacks)}';
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        borderRadius: BorderRadius.circular(17),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: (voided ? AppColors.danger : AppColors.sage)
                      .withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.receipt_long_rounded,
                  size: 19,
                  color: voided ? AppColors.danger : AppColors.sage,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sale.transactionNumber,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      itemLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.mist,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatMovementDateTime(sale.transactionDate),
                      style: const TextStyle(
                        color: AppColors.mistDim,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatPeso(sale.grandTotal),
                    style: const TextStyle(
                      color: AppColors.accent,
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  _StatusChip(
                    label: voided
                        ? 'Voided'
                        : sale.paymentStatus == SalePaymentStatus.paid
                        ? 'Paid'
                        : 'Unpaid',
                    color: voided
                        ? AppColors.danger
                        : sale.paymentStatus == SalePaymentStatus.paid
                        ? AppColors.sage
                        : AppColors.accent,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    sale.paymentMethod == SalePaymentMethod.cash
                        ? 'Cash'
                        : 'Credit',
                    style: const TextStyle(
                      color: AppColors.mist,
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(7),
      border: Border.all(color: color.withValues(alpha: 0.25)),
    ),
    child: Text(
      label,
      style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w700),
    ),
  );
}

class _InlineState extends StatelessWidget {
  const _InlineState({required this.icon, required this.message, this.action});

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(17),
      border: Border.all(color: AppColors.sage.withValues(alpha: 0.1)),
    ),
    child: Column(
      children: [
        Icon(icon, size: 26, color: AppColors.mist),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.mist, fontSize: 12),
        ),
        ?action,
      ],
    ),
  );
}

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
      barrierColor: AppColors.navy.withValues(alpha: 0.72),
      builder: (dialogContext) {
        var quantity = 1;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isValid = quantity > 0 && quantity <= available;
            return AlertDialog(
              backgroundColor: AppColors.surface,
              surfaceTintColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: const Text(
                'Add to cart',
                style: TextStyle(
                  color: AppColors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    product.name,
                    style: const TextStyle(
                      color: AppColors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${size.label} · ${_priceLabel(product, size)}',
                    style: const TextStyle(color: AppColors.mist, fontSize: 12),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    key: const ValueKey('add-to-cart-quantity'),
                    initialValue: '1',
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: _saleInputDecoration(hint: 'Quantity in sacks')
                        .copyWith(
                          labelText: 'Quantity in sacks',
                          helperText: 'Available to add: $available sacks',
                          errorText: quantity <= 0 || quantity > available
                              ? 'Enter 1 to $available sacks'
                              : null,
                        ),
                    onChanged: (value) => setDialogState(
                      () => quantity = int.tryParse(value) ?? 0,
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isValid
                      ? () => Navigator.pop(dialogContext, quantity)
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    foregroundColor: AppColors.navy,
                  ),
                  child: const Text('Add to cart'),
                ),
              ],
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
      child: Scaffold(
        backgroundColor: AppColors.navy,
        appBar: AppBar(
          automaticallyImplyLeading: false,
          backgroundColor: AppColors.navy,
          leading: IconButton(
            onPressed: () {
              if (_stage == 0) {
                Navigator.of(context).pop();
              } else {
                _goToStage(_stage - 1);
              }
            },
            icon: const Icon(Icons.arrow_back_rounded, color: AppColors.white),
          ),
          title: Text(titles[_stage]),
          iconTheme: const IconThemeData(color: AppColors.white),
          titleTextStyle: const TextStyle(
            color: AppColors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        body: StreamBuilder<List<Product>>(
          stream: _productsStream,
          builder: (context, productSnapshot) {
            if (productSnapshot.hasError) {
              return _InlineState(
                icon: Icons.error_outline_rounded,
                message: 'Active products could not be loaded.',
                action: TextButton(
                  onPressed: () => setState(() {}),
                  child: const Text('Retry'),
                ),
              );
            }
            if (!productSnapshot.hasData) {
              return const Center(
                child: CircularProgressIndicator(color: AppColors.accent),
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
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            color: AppColors.navy,
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
            child: _buildStageAction(),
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
        Expanded(
          child: options.isEmpty
              ? _InlineState(
                  icon: Icons.inventory_2_outlined,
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
                    return _SectionCard(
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
                                    color: AppColors.sageLight,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  _stockLabel(product, size),
                                  style: const TextStyle(
                                    color: AppColors.mist,
                                    fontSize: 11,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _priceLabel(product, size),
                                  style: const TextStyle(
                                    color: AppColors.accent,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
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
                                      fontSize: 10,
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
      color: _sizeFilter == size ? AppColors.navy : AppColors.mist,
      fontSize: 11,
      fontWeight: FontWeight.w600,
    ),
    side: BorderSide(color: AppColors.sage.withValues(alpha: 0.18)),
  );

  Widget _buildCart(List<Product> products) {
    if (_cart.isEmpty) {
      return _InlineState(
        icon: Icons.shopping_cart_outlined,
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
        _SectionCard(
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
        _SectionCard(
          title: 'Order total',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _DetailRow(
                'Total sacks',
                formatSacks(SalesCalculator.totalSacks(_cart)),
              ),
              _DetailRow(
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
      _SectionCard(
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
                              color: AppColors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${item.sackSize.label} · ${item.quantitySacks} sacks × ${formatPeso(item.pricePerSack)}',
                            style: const TextStyle(
                              color: AppColors.mist,
                              fontSize: 10.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatPeso(item.subtotal),
                      style: const TextStyle(
                        color: AppColors.sage,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(color: AppColors.mistDim),
            _DetailRow(
              'Grand total',
              formatPeso(SalesCalculator.grandTotal(_cart)),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      _SectionCard(
        title: 'Payment method',
        child: Column(
          children: [
            _PaymentOption(
              title: 'Cash',
              subtitle: 'Paid in full at checkout',
              selected: _paymentMethod == SalePaymentMethod.cash,
              onTap: () =>
                  setState(() => _paymentMethod = SalePaymentMethod.cash),
            ),
            _PaymentOption(
              title: 'Credit',
              subtitle: 'Record full amount as receivable',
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
        foregroundColor: AppColors.navy,
        minimumSize: const Size.fromHeight(50),
      ),
      child: _submitting
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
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
      color: AppColors.surfaceRaised,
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
                      color: AppColors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${item.sackSize.label} · ${formatPeso(item.pricePerSack)} / sack',
                    style: const TextStyle(
                      color: AppColors.mist,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onRemove,
              icon: const Icon(Icons.delete_outline_rounded),
              color: AppColors.danger,
              tooltip: 'Remove product',
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            SizedBox(
              width: 104,
              child: TextFormField(
                initialValue: '${item.quantitySacks}',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: _saleInputDecoration(hint: 'Sacks').copyWith(
                  labelText: 'Quantity',
                  errorText: invalid ? 'Check stock' : null,
                ),
                onChanged: onQuantityChanged,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Available: ${stock == null ? 'unavailable' : '$stock sacks'}',
                style: const TextStyle(color: AppColors.mist, fontSize: 10.5),
              ),
            ),
            Text(
              formatPeso(item.subtotal),
              style: const TextStyle(
                color: AppColors.accent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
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
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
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
              color: selected ? AppColors.accent : AppColors.mist,
              size: 21,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 13)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: AppColors.mist,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(15),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.sage.withValues(alpha: 0.1)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: AppColors.white,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    ),
  );
}

InputDecoration _saleInputDecoration({String? hint}) => InputDecoration(
  hintText: hint,
  hintStyle: TextStyle(color: AppColors.navy.withValues(alpha: 0.55)),
  filled: true,
  fillColor: AppColors.sage,
  contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide.none,
  ),
);

class SaleDetailsScreen extends StatefulWidget {
  const SaleDetailsScreen({
    super.key,
    required this.sale,
    required this.salesRepository,
  });

  final SaleTransaction sale;
  final SalesRepository salesRepository;

  @override
  State<SaleDetailsScreen> createState() => _SaleDetailsScreenState();
}

class _SaleDetailsScreenState extends State<SaleDetailsScreen> {
  final _voidReasonController = TextEditingController();
  bool _voiding = false;

  @override
  void dispose() {
    _voidReasonController.dispose();
    super.dispose();
  }

  Future<void> _voidSale() async {
    _voidReasonController.clear();
    final reason = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surfaceRaised,
        title: const Text('Void this sale?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Inventory will be restored and the receivable reversed. This cannot be undone.',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _voidReasonController,
              maxLines: 3,
              decoration: _saleInputDecoration(hint: 'Required reason'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (_voidReasonController.text.trim().isEmpty) return;
              Navigator.pop(context, _voidReasonController.text.trim());
            },
            child: const Text('Void sale'),
          ),
        ],
      ),
    );
    if (reason == null || !mounted) return;

    setState(() => _voiding = true);
    try {
      await widget.salesRepository.voidSale(
        saleId: widget.sale.id,
        reason: reason,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sale voided and stock restored.')),
        );
        Navigator.of(context).pop();
      }
    } on SalesException catch (error) {
      _showError(error.message);
    } on FirebaseException catch (error) {
      _showError(error.message ?? 'Sale could not be voided.');
    } finally {
      if (mounted) setState(() => _voiding = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    final isVoided = sale.status == SaleStatus.voided;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: AppColors.navy,
        title: const Text('Sale details'),
        iconTheme: const IconThemeData(color: AppColors.white),
        titleTextStyle: const TextStyle(
          color: AppColors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
        children: [
          _SectionCard(
            title: sale.transactionNumber,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailRow(
                  'Date',
                  formatMovementDateTime(sale.transactionDate),
                ),
                _DetailRow(
                  'Payment',
                  '${sale.paymentMethod == SalePaymentMethod.cash ? 'Cash' : 'Credit'} · '
                      '${sale.paymentStatus == SalePaymentStatus.paid ? 'Paid' : 'Unpaid'}',
                ),
                _DetailRow('Status', isVoided ? 'Voided' : 'Completed'),
                if (isVoided && sale.voidReason != null)
                  _DetailRow('Void reason', sale.voidReason!),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _SectionCard(
            title: 'Items · ${formatSacks(sale.totalSacks)}',
            child: Column(
              children: [
                for (final item in sale.items)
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
                                  color: AppColors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${item.sackSize.label} · ${item.quantitySacks} sacks × '
                                '${formatPeso(item.pricePerSack)}',
                                style: const TextStyle(
                                  color: AppColors.mist,
                                  fontSize: 10.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          formatPeso(item.subtotal),
                          style: const TextStyle(
                            color: AppColors.sage,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                const Divider(color: AppColors.mistDim),
                _DetailRow('Grand total', formatPeso(sale.grandTotal)),
                if (sale.paymentStatus == SalePaymentStatus.unpaid)
                  _DetailRow(
                    'Receivable',
                    isVoided
                        ? formatPeso(0)
                        : formatPeso(sale.receivableAmount),
                  ),
              ],
            ),
          ),
          if (!isVoided) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _voiding ? null : _voidSale,
              icon: _voiding
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.block_rounded),
              label: const Text('Void sale'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                minimumSize: const Size.fromHeight(48),
                side: BorderSide(
                  color: AppColors.danger.withValues(alpha: 0.45),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 88,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.mist, fontSize: 11),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}
