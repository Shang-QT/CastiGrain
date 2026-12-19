import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/product.dart';
import '../../services/inventory_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/inventory_formatters.dart';
import '../../widgets/app_background.dart';
import '../../widgets/product_sack_thumb.dart';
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
    this.customerInitials,
    this.customerPhotoUrl,
    this.onOpenOrders,
  });

  final InventoryRepository inventoryRepository;
  final CustomerCartController cart;
  final VoidCallback onOpenCart;
  final String? customerName;
  final String? customerInitials;
  final String? customerPhotoUrl;

  /// Opens the customer's order history from the header notifications button.
  final VoidCallback? onOpenOrders;

  @override
  State<CustomerProductsScreen> createState() => _CustomerProductsScreenState();
}

class _CustomerProductsScreenState extends State<CustomerProductsScreen> {
  late Stream<List<Product>> _productsStream;
  final TextEditingController _searchController = TextEditingController();
  final Map<String, SackSize> _selectedSizes = {};

  String _query = '';
  String _selectedCategory = _allRiceCategory.label;
  _CatalogSort _sort = _CatalogSort.popular;

  @override
  void initState() {
    super.initState();
    _productsStream = widget.inventoryRepository.watchProducts();
    _searchController.addListener(_handleSearchChanged);
  }

  @override
  void dispose() {
    _searchController
      ..removeListener(_handleSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _handleSearchChanged() {
    final next = _searchController.text.trim();
    if (next == _query) return;
    setState(() => _query = next);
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

  SackSize _selectedSizeFor(Product product) {
    final saved = _selectedSizes[product.id];
    if (saved != null && product.sackSizes.contains(saved)) return saved;
    for (final size in product.sackSizes) {
      if (customerCanSellSackSize(product, size)) return size;
    }
    return product.sackSizes.isNotEmpty
        ? product.sackSizes.first
        : SackSize.kg25;
  }

  List<Product> _visibleProducts(
    List<Product> products,
    String effectiveCategory,
  ) {
    final category = _categoriesFor(products).firstWhere(
      (item) => item.label == effectiveCategory,
      orElse: () => _allRiceCategory,
    );
    final query = _query.toLowerCase();
    final visible = products.where((product) {
      if (!category.matches(product)) return false;
      if (query.isEmpty) return true;
      if (product.name.toLowerCase().contains(query)) return true;
      return product.sackSizes.any(
        (size) => size.label.toLowerCase().contains(query),
      );
    }).toList();

    switch (_sort) {
      case _CatalogSort.popular:
        break;
      case _CatalogSort.priceLow:
        visible.sort((a, b) => _lowestPrice(a).compareTo(_lowestPrice(b)));
      case _CatalogSort.priceHigh:
        visible.sort((a, b) => _lowestPrice(b).compareTo(_lowestPrice(a)));
      case _CatalogSort.name:
        visible.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
    }
    return visible;
  }

  Future<void> _openFilterSheet(List<Product> products) async {
    final categories = _categoriesFor(products);
    final activeCategory =
        categories.any((category) => category.label == _selectedCategory)
        ? _selectedCategory
        : _allRiceCategory.label;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) => _FilterSheet(
        categories: categories,
        selectedCategory: activeCategory,
        sort: _sort,
        onCategory: (label) {
          setState(() => _selectedCategory = label);
          Navigator.of(sheetContext).pop();
        },
        onSort: (sort) {
          setState(() => _sort = sort);
          Navigator.of(sheetContext).pop();
        },
        onReset: () {
          setState(() {
            _selectedCategory = _allRiceCategory.label;
            _sort = _CatalogSort.popular;
          });
          Navigator.of(sheetContext).pop();
        },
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
          backgroundColor: Colors.transparent,
          body: SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _CatalogHeader(
                  customerName: widget.customerName,
                  customerInitials: widget.customerInitials,
                  customerPhotoUrl: widget.customerPhotoUrl,
                  onOrders: widget.onOpenOrders,
                ),
                Expanded(
                  child: StreamBuilder<List<Product>>(
                    stream: _productsStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return Padding(
                          padding: const EdgeInsets.all(18),
                          child: SaleInlineState(
                            icon: Icons.error_outline_rounded,
                            message: 'Products could not be loaded.',
                            action: TextButton(
                              onPressed: _retry,
                              child: const Text('Try Again'),
                            ),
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
                        return const Padding(
                          padding: EdgeInsets.all(18),
                          child: SaleInlineState(
                            icon: Icons.inventory_2_outlined,
                            message:
                                'No rice products are available right now.',
                          ),
                        );
                      }

                      final categories = _categoriesFor(products);
                      final effectiveCategory =
                          categories.any(
                            (category) => category.label == _selectedCategory,
                          )
                          ? _selectedCategory
                          : _allRiceCategory.label;
                      final visible = _visibleProducts(
                        products,
                        effectiveCategory,
                      );

                      return ListenableBuilder(
                        listenable: widget.cart,
                        builder: (context, _) => Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(18, 2, 18, 14),
                              child: _SearchRow(
                                controller: _searchController,
                                activeFilters:
                                    _query.isNotEmpty ||
                                    _sort != _CatalogSort.popular ||
                                    effectiveCategory != _allRiceCategory.label,
                                onFilter: () => _openFilterSheet(products),
                              ),
                            ),
                            Expanded(
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  0,
                                  18,
                                  112,
                                ),
                                children: [
                                  if (visible.isEmpty)
                                    SaleInlineState(
                                      icon: Icons.search_off_rounded,
                                      message:
                                          'No rice varieties match this '
                                          'search.',
                                      action: TextButton(
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() {
                                            _selectedCategory =
                                                _allRiceCategory.label;
                                          });
                                        },
                                        child: const Text('Clear search'),
                                      ),
                                    )
                                  else
                                    LayoutBuilder(
                                      builder: (context, constraints) {
                                        const spacing = 12.0;
                                        final columns =
                                            constraints.maxWidth >= 330 ? 2 : 1;
                                        final cardWidth = columns == 1
                                            ? (constraints.maxWidth < 240
                                                  ? constraints.maxWidth
                                                  : 240.0)
                                            : (constraints.maxWidth - spacing) /
                                                  2;
                                        return Wrap(
                                          alignment: WrapAlignment.start,
                                          spacing: spacing,
                                          runSpacing: spacing,
                                          children: [
                                            for (final product in visible)
                                              SizedBox(
                                                width: cardWidth,
                                                child: _ProductCard(
                                                  key: ValueKey(
                                                    'customer-product-'
                                                    '${product.id}',
                                                  ),
                                                  product: product,
                                                  selectedSize:
                                                      _selectedSizeFor(product),
                                                  cart: widget.cart,
                                                  onSelectSize: (size) =>
                                                      setState(
                                                        () =>
                                                            _selectedSizes[product
                                                                    .id] =
                                                                size,
                                                      ),
                                                  onAdd: _addProduct,
                                                ),
                                              ),
                                          ],
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ),
                          ],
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
    required this.customerName,
    required this.customerInitials,
    required this.customerPhotoUrl,
    required this.onOrders,
  });

  final String? customerName;
  final String? customerInitials;
  final String? customerPhotoUrl;
  final VoidCallback? onOrders;

  @override
  Widget build(BuildContext context) {
    final fullName = (customerName ?? '').trim();
    final firstName = fullName.split(RegExp(r'\s+')).first;
    final initials = (customerInitials ?? '').trim();

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 10, 10, 8),
      child: Row(
        children: [
          _HeaderAvatar(initials: initials, photoUrl: customerPhotoUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        firstName.isEmpty
                            ? 'Choose Your Rice'
                            : 'Hi, $firstName!',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontSize: AppTextSizes.screenTitle,
                          fontWeight: AppFontWeights.bold,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                    if (firstName.isNotEmpty) ...[
                      const SizedBox(width: 5),
                      const Text(
                        '👋',
                        style: TextStyle(fontSize: AppTextSizes.screenTitle),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onOrders,
            tooltip: 'Order updates',
            style: IconButton.styleFrom(
              foregroundColor: AppColors.ink,
              fixedSize: const Size(42, 42),
            ),
            icon: const Icon(Icons.notifications_none_rounded, size: 24),
          ),
        ],
      ),
    );
  }
}

class _HeaderAvatar extends StatelessWidget {
  const _HeaderAvatar({required this.initials, required this.photoUrl});

  final String initials;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final fallback = Center(
      child: Text(
        initials.isEmpty ? 'CG' : initials,
        style: const TextStyle(
          color: AppColors.ink,
          fontSize: AppTextSizes.sectionHeader,
          fontWeight: AppFontWeights.bold,
          letterSpacing: -0.2,
        ),
      ),
    );

    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ClipOval(
              child: ColoredBox(
                color: AppColors.taupe,
                child: photoUrl == null || photoUrl!.isEmpty
                    ? fallback
                    : Image.network(
                        photoUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => fallback,
                      ),
              ),
            ),
          ),
          Positioned(
            right: 1,
            bottom: 1,
            child: Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.canvas, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchRow extends StatelessWidget {
  const _SearchRow({
    required this.controller,
    required this.activeFilters,
    required this.onFilter,
  });

  final TextEditingController controller;
  final bool activeFilters;
  final VoidCallback onFilter;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 54,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: TextField(
              key: const ValueKey('customer-search-field'),
              controller: controller,
              textInputAction: TextInputAction.search,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: AppTextSizes.body,
                fontWeight: AppFontWeights.medium,
              ),
              decoration: const InputDecoration(
                hintText: 'Search rice varieties, sack sizes...',
                hintStyle: TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: AppTextSizes.body,
                  fontWeight: AppFontWeights.medium,
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 21,
                  color: AppColors.inkSoft,
                ),
                prefixIconConstraints: BoxConstraints(minWidth: 44),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 17),
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Material(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: onFilter,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const Icon(
                    Icons.tune_rounded,
                    size: 22,
                    color: AppColors.ink,
                  ),
                  if (activeFilters)
                    Positioned(
                      right: 12,
                      top: 12,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppColors.accentDeep,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final _CatalogCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final foreground = AppColors.ink;
    return Material(
      color: selected ? AppColors.accent : AppColors.taupeSoft,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(category.icon, size: 15, color: foreground),
              const SizedBox(width: 6),
              Text(
                category.label,
                style: TextStyle(
                  color: foreground,
                  fontSize: AppTextSizes.caption,
                  fontWeight: selected
                      ? AppFontWeights.medium
                      : AppFontWeights.regular,
                  letterSpacing: -0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    super.key,
    required this.product,
    required this.selectedSize,
    required this.cart,
    required this.onSelectSize,
    required this.onAdd,
  });

  final Product product;
  final SackSize selectedSize;
  final CustomerCartController cart;
  final ValueChanged<SackSize> onSelectSize;
  final Future<void> Function(Product product, SackSize size) onAdd;

  @override
  Widget build(BuildContext context) {
    final hasSizes = product.sackSizes.isNotEmpty;
    final sellable = customerCanSellSackSize(product, selectedSize);
    final price = product.sellingPrice(selectedSize);
    final stock = product.stockSacksFor(selectedSize);
    final remaining = cart.availableToAdd(product, selectedSize);
    final canAdd = hasSizes && sellable && remaining > 0;

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final imageHeight = (constraints.maxWidth * 0.82).clamp(
                110.0,
                150.0,
              );
              return ProductSackThumb(
                productName: product.name,
                sackSize: selectedSize,
                width: constraints.maxWidth,
                height: imageHeight,
                borderRadius: 15,
                showSizeTag: false,
              );
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.inventory_2_outlined,
                size: 13,
                color: AppColors.inkSoft,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  formatSacks(stock),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.inkSoft,
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.medium,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            product.name,
            maxLines: 1,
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
          if (hasSizes)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final size in product.sackSizes)
                  _SizePill(
                    size: size,
                    selected: size == selectedSize,
                    available: customerCanSellSackSize(product, size),
                    onTap: () => onSelectSize(size),
                  ),
              ],
            )
          else
            const Text(
              'Unavailable',
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.caption,
                fontWeight: AppFontWeights.regular,
              ),
            ),
          const SizedBox(height: 8),
          _PriceLine(price: price),
          const SizedBox(height: 10),
          _AddButton(
            canAdd: canAdd,
            onPressed: () => onAdd(product, selectedSize),
          ),
        ],
      ),
    );
  }
}

class _SizePill extends StatelessWidget {
  const _SizePill({
    required this.size,
    required this.selected,
    required this.available,
    required this.onTap,
  });

  final SackSize size;
  final bool selected;
  final bool available;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final highlighted = available && selected;
    final foreground = highlighted ? AppColors.ink : AppColors.inkSoft;
    final background = available ? AppColors.canvas : AppColors.surfaceMuted;

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(20)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                size.label,
                style: TextStyle(
                  color: foreground,
                  fontSize: AppTextSizes.caption,
                  fontWeight: selected
                      ? AppFontWeights.medium
                      : AppFontWeights.regular,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriceLine extends StatelessWidget {
  const _PriceLine({required this.price});

  final double? price;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: Text(
            price == null ? 'Price unavailable' : formatPeso(price!),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: AppTextSizes.cardTitle,
              fontWeight: AppFontWeights.bold,
              letterSpacing: -0.2,
              height: 1.2,
            ),
          ),
        ),
        if (price != null)
          const Padding(
            padding: EdgeInsets.only(left: 3, bottom: 2),
            child: Text(
              '/ sack',
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.caption,
                fontWeight: AppFontWeights.medium,
              ),
            ),
          ),
      ],
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.canAdd, required this.onPressed});

  final bool canAdd;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: canAdd ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.ink,
        disabledBackgroundColor: AppColors.surfaceMuted,
        disabledForegroundColor: AppColors.inkSoft,
        minimumSize: const Size.fromHeight(44),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        textStyle: const TextStyle(
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.semiBold,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.add_rounded,
            size: 18,
            color: canAdd ? AppColors.ink : AppColors.inkSoft,
          ),
          const SizedBox(width: 5),
          const Text('Add'),
        ],
      ),
    );
  }
}

class _FilterSheet extends StatelessWidget {
  const _FilterSheet({
    required this.categories,
    required this.selectedCategory,
    required this.sort,
    required this.onCategory,
    required this.onSort,
    required this.onReset,
  });

  final List<_CatalogCategory> categories;
  final String selectedCategory;
  final _CatalogSort sort;
  final ValueChanged<String> onCategory;
  final ValueChanged<_CatalogSort> onSort;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.canvas,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.taupe,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Filter & sort',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: AppTextSizes.screenTitle,
                        fontWeight: AppFontWeights.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                  ),
                  TextButton(onPressed: onReset, child: const Text('Reset')),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Rice type',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: AppTextSizes.sectionHeader,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final category in categories)
                    _CategoryChip(
                      category: category,
                      selected: category.label == selectedCategory,
                      onTap: () => onCategory(category.label),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Sort by',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: AppTextSizes.sectionHeader,
                  fontWeight: AppFontWeights.semiBold,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in _CatalogSort.values)
                    _SortPill(
                      label: option.label,
                      selected: option == sort,
                      onTap: () => onSort(option),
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

class _SortPill extends StatelessWidget {
  const _SortPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.accent : AppColors.taupeSoft,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(22)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(Icons.check_rounded, size: 14, color: AppColors.ink),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.ink : AppColors.inkSoft,
                  fontSize: AppTextSizes.caption,
                  fontWeight: selected
                      ? AppFontWeights.medium
                      : AppFontWeights.regular,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogCategory {
  const _CatalogCategory(this.label, this.keywords, this.icon);

  final String label;
  final List<String> keywords;
  final IconData icon;

  bool matches(Product product) {
    if (keywords.isEmpty) return true;
    final name = product.name.toLowerCase();
    return keywords.any(name.contains);
  }
}

enum _CatalogSort {
  popular('Popularity'),
  priceLow('Price: Low to High'),
  priceHigh('Price: High to Low'),
  name('Name A–Z');

  const _CatalogSort(this.label);

  final String label;
}

const _allRiceCategory = _CatalogCategory(
  'All Rice',
  <String>[],
  Icons.grain_rounded,
);

const _knownCategories = <_CatalogCategory>[
  _CatalogCategory('Dinorado', <String>['dinorado'], Icons.rice_bowl_rounded),
  _CatalogCategory('Sinandomeng', <String>['sinandomeng'], Icons.grass_rounded),
  _CatalogCategory('Jasmine', <String>['jasmine'], Icons.local_florist_rounded),
  _CatalogCategory('Well-Milled', <String>[
    'well-milled',
    'well milled',
  ], Icons.water_drop_outlined),
  _CatalogCategory('Premium', <String>[
    'premium',
  ], Icons.workspace_premium_rounded),
  _CatalogCategory('Brown & Red', <String>[
    'brown',
    'red',
  ], Icons.circle_rounded),
  _CatalogCategory('Glutinous', <String>[
    'glutinous',
    'malagkit',
  ], Icons.auto_awesome_rounded),
  _CatalogCategory('Kohaku', <String>['kohaku'], Icons.rice_bowl_rounded),
];

List<_CatalogCategory> _categoriesFor(List<Product> products) {
  return [
    _allRiceCategory,
    for (final category in _knownCategories)
      if (products.any(category.matches)) category,
  ];
}

double _lowestPrice(Product product) {
  double? lowest;
  for (final size in product.sackSizes) {
    final price = product.sellingPrice(size);
    if (price == null || !price.isFinite) continue;
    if (lowest == null || price < lowest) lowest = price;
  }
  return lowest ?? double.infinity;
}
