import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/firestore_inventory_repository.dart';
import '../services/inventory_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_header.dart';
import '../widgets/inventory_widgets.dart';
import 'product_details_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key, this.repository, this.onAddProduct});

  /// Optional injected storage. Production falls back to Firestore.
  final InventoryRepository? repository;
  final VoidCallback? onAddProduct;

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

enum _InventoryFilter { active, archived, lowStock, outOfStock }

String _filterOptionLabel(
  _InventoryFilter filter, {
  required int activeCount,
  required int archivedCount,
  required int lowStockCount,
  required int outOfStockCount,
}) {
  return switch (filter) {
    _InventoryFilter.active => 'Active ($activeCount)',
    _InventoryFilter.archived => 'Archived ($archivedCount)',
    _InventoryFilter.lowStock => 'Low Stock ($lowStockCount)',
    _InventoryFilter.outOfStock => 'Out of Stock ($outOfStockCount)',
  };
}

class _InventoryScreenState extends State<InventoryScreen> {
  static const int _pageSize = 10;

  final _searchController = TextEditingController();

  late InventoryRepository _repository;
  late Stream<List<Product>> _productsStream;

  String _query = '';
  _InventoryFilter _selectedFilter = _InventoryFilter.active;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? FirestoreInventoryRepository();
    _productsStream = _repository.watchProducts(includeArchived: true);
  }

  @override
  void didUpdateWidget(covariant InventoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.repository != widget.repository) {
      _repository = widget.repository ?? FirestoreInventoryRepository();
      _productsStream = _repository.watchProducts(includeArchived: true);
    }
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

  void _retry() {
    setState(() {
      _productsStream = _repository.watchProducts(includeArchived: true);
    });
  }

  List<Product> _filter(List<Product> products) {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return products;
    return products
        .where((product) => product.name.toLowerCase().contains(query))
        .toList();
  }

  Future<void> _openProduct(Product product) async {
    final result = await Navigator.of(context).push<ProductDetailsResult>(
      MaterialPageRoute<ProductDetailsResult>(
        builder: (_) => ProductDetailsScreen(
          repository: _repository,
          productId: product.id,
          initialProduct: product,
        ),
      ),
    );
    if (!mounted || result == null) return;
    if (result == ProductDetailsResult.restored) {
      setState(() {
        _selectedFilter = _InventoryFilter.active;
        _currentPage = 0;
      });
      _showMessage('Product restored to active inventory.');
    } else if (result == ProductDetailsResult.deleted) {
      _showMessage('Archived product deleted.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: StreamBuilder<List<Product>>(
        stream: _productsStream,
        builder: (context, snapshot) {
          final allProducts = snapshot.data ?? const <Product>[];
          final activeProducts = allProducts
              .where((product) => !product.isArchived)
              .toList();
          final archivedProducts = allProducts
              .where((product) => product.isArchived)
              .toList();
          final lowStockProducts = activeProducts
              .where(
                (product) => product.stockStatus == ProductStockStatus.lowStock,
              )
              .toList();
          final outOfStockProducts = activeProducts
              .where(
                (product) =>
                    product.stockStatus == ProductStockStatus.outOfStock,
              )
              .toList();
          final productsForFilter = switch (_selectedFilter) {
            _InventoryFilter.active => activeProducts,
            _InventoryFilter.archived => archivedProducts,
            _InventoryFilter.lowStock => lowStockProducts,
            _InventoryFilter.outOfStock => outOfStockProducts,
          };
          final visibleProducts = _filter(productsForFilter);
          final pageCount = (visibleProducts.length / _pageSize).ceil();
          final currentPage = pageCount == 0
              ? 0
              : (_currentPage >= pageCount ? pageCount - 1 : _currentPage);
          final pageProducts = visibleProducts
              .skip(currentPage * _pageSize)
              .take(_pageSize)
              .toList();

          final hasError = snapshot.hasError;
          if (hasError) {
            debugPrint('Inventory load failed: ${snapshot.error}');
          }
          final isLoading =
              snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData;

          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 96),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppHeader(
                  onNotifications: () => _showMessage(
                    'Notifications are not part of this module.',
                  ),
                  onProfile: () => _showMessage(
                    'Profile settings are not part of this module.',
                  ),
                ),
                const SizedBox(height: 24),
                _PageTitle(onAddProduct: widget.onAddProduct),
                const SizedBox(height: 20),
                if (hasError)
                  InventoryErrorState(
                    message:
                        'Check your connection and sign-in, then try again.',
                    onRetry: _retry,
                  )
                else if (isLoading)
                  const InventoryLoadingState()
                else ...[
                  _SummaryGrid(products: activeProducts),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _SearchField(
                          controller: _searchController,
                          onChanged: (value) => setState(() {
                            _query = value;
                            _currentPage = 0;
                          }),
                        ),
                      ),
                      const SizedBox(width: 10),
                      PopupMenuButton<_InventoryFilter>(
                        key: const ValueKey('inventory-filter-button'),
                        tooltip: 'Filter products',
                        color: AppColors.surfaceRaised,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        onSelected: (filter) {
                          setState(() {
                            _selectedFilter = filter;
                            _currentPage = 0;
                          });
                        },
                        itemBuilder: (context) => [
                          for (final filter in _InventoryFilter.values)
                            PopupMenuItem<_InventoryFilter>(
                              value: filter,
                              child: Text(
                                _filterOptionLabel(
                                  filter,
                                  activeCount: activeProducts.length,
                                  archivedCount: archivedProducts.length,
                                  lowStockCount: lowStockProducts.length,
                                  outOfStockCount: outOfStockProducts.length,
                                ),
                                style: const TextStyle(
                                  color: AppColors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                        child: Container(
                          width: 52,
                          height: 50,
                          decoration: BoxDecoration(
                            color: AppColors.sage,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Icon(
                                Icons.filter_list_rounded,
                                color: AppColors.navy.withValues(alpha: 0.8),
                              ),
                              if (_selectedFilter != _InventoryFilter.active)
                                Positioned(
                                  top: 9,
                                  right: 9,
                                  child: Container(
                                    width: 7,
                                    height: 7,
                                    decoration: const BoxDecoration(
                                      color: AppColors.accent,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  _SectionHeader(
                    title: switch (_selectedFilter) {
                      _InventoryFilter.active => 'Rice Products',
                      _InventoryFilter.archived => 'Archived Products',
                      _InventoryFilter.lowStock => 'Low Stock Products',
                      _InventoryFilter.outOfStock => 'Out of Stock Products',
                    },
                    count: visibleProducts.length,
                  ),
                  const SizedBox(height: 10),
                  if (visibleProducts.isEmpty)
                    _EmptyState(
                      filter: _selectedFilter,
                      hasQuery: _query.trim().isNotEmpty,
                    )
                  else
                    Column(
                      children: [
                        for (var i = 0; i < pageProducts.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _ProductCard(
                            key: ValueKey(
                              'inventory-product-${pageProducts[i].id}',
                            ),
                            product: pageProducts[i],
                            onTap: () => _openProduct(pageProducts[i]),
                          ),
                        ],
                      ],
                    ),
                  if (pageCount > 1) ...[
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        IconButton(
                          key: const ValueKey('inventory-previous-page'),
                          tooltip: 'Previous page',
                          onPressed: currentPage == 0
                              ? null
                              : () => setState(
                                  () => _currentPage = currentPage - 1,
                                ),
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: Text(
                            'Page ${currentPage + 1} of $pageCount',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.mist,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('inventory-next-page'),
                          tooltip: 'Next page',
                          onPressed: currentPage >= pageCount - 1
                              ? null
                              : () => setState(
                                  () => _currentPage = currentPage + 1,
                                ),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PageTitle extends StatelessWidget {
  const _PageTitle({required this.onAddProduct});

  final VoidCallback? onAddProduct;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Inventory',
              style: TextStyle(
                color: AppColors.white,
                fontSize: 27,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.7,
                height: 1.15,
              ),
            ),
          ),
          const SizedBox(width: 10),
          FilledButton.icon(
            onPressed: onAddProduct,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add Product'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.navy,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              minimumSize: const Size(0, 44),
              textStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryGrid extends StatelessWidget {
  const _SummaryGrid({required this.products});

  final List<Product> products;

  @override
  Widget build(BuildContext context) {
    final totalSacks = products.fold<double>(
      0,
      (sum, product) => sum + product.stockSacks,
    );
    final lowStock = products
        .where((product) => product.stockStatus == ProductStockStatus.lowStock)
        .length;
    final outOfStock = products
        .where(
          (product) => product.stockStatus == ProductStockStatus.outOfStock,
        )
        .length;

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _SummaryTile(
                label: 'ACTIVE PRODUCTS',
                value: '${products.length}',
                unit: products.length == 1 ? 'item' : 'items',
                caption: 'rice products',
                icon: Icons.inventory_2_rounded,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SummaryTile(
                label: 'TOTAL STOCK',
                value: formatNumber(totalSacks),
                unit: 'sacks',
                caption: 'on hand',
                icon: Icons.warehouse_rounded,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _SummaryTile(
                label: 'LOW STOCK',
                value: '$lowStock',
                unit: lowStock == 1 ? 'item' : 'items',
                caption: 'at or below 250 kg',
                icon: Icons.warning_amber_rounded,
                tone: _SummaryTone.warning,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SummaryTile(
                label: 'OUT OF STOCK',
                value: '$outOfStock',
                unit: outOfStock == 1 ? 'item' : 'items',
                caption: 'needs restocking',
                icon: Icons.remove_shopping_cart_rounded,
                tone: _SummaryTone.danger,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

enum _SummaryTone { sage, warning, danger }

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.caption,
    required this.icon,
    this.tone = _SummaryTone.sage,
  });

  final String label;
  final String value;
  final String unit;
  final String caption;
  final IconData icon;
  final _SummaryTone tone;

  @override
  Widget build(BuildContext context) {
    final isSage = tone == _SummaryTone.sage;
    final isDanger = tone == _SummaryTone.danger;

    final background = switch (tone) {
      _SummaryTone.sage => AppColors.sage,
      _SummaryTone.warning => AppColors.surfaceRaised,
      _SummaryTone.danger => AppColors.surfaceRaised,
    };
    final foreground = switch (tone) {
      _SummaryTone.sage => AppColors.navy,
      _SummaryTone.warning => AppColors.accent,
      _SummaryTone.danger => AppColors.danger,
    };
    final labelColor = isSage
        ? AppColors.navy.withValues(alpha: 0.72)
        : AppColors.mist;
    final captionColor = isSage
        ? AppColors.navy.withValues(alpha: 0.62)
        : AppColors.mist;
    final iconColor = isSage
        ? AppColors.navy.withValues(alpha: 0.55)
        : (isDanger ? AppColors.danger : AppColors.accent);

    return Container(
      height: 82,
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: isSage
            ? null
            : Border.all(
                color: (isDanger ? AppColors.danger : AppColors.sage)
                    .withValues(alpha: isDanger ? 0.24 : 0.16),
              ),
        boxShadow: [
          BoxShadow(
            color: (isSage ? background : Colors.black).withValues(
              alpha: isSage ? 0.16 : 0.28,
            ),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: labelColor,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Icon(icon, size: 16, color: iconColor),
            ],
          ),
          const Spacer(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      color: foreground,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.6,
                      height: 1,
                    ),
                  ),
                ),
              ),
              Text(
                ' $unit',
                style: TextStyle(
                  color: captionColor,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: captionColor,
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.sage.withValues(alpha: 0.10),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: TextField(
        key: const ValueKey('inventory-search-field'),
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        cursorColor: AppColors.navy,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: 'Search rice products...',
          hintStyle: TextStyle(
            color: AppColors.navy.withValues(alpha: 0.50),
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
          ),
          prefixIcon: Icon(
            Icons.search_rounded,
            size: 20,
            color: AppColors.navy.withValues(alpha: 0.55),
          ),
          prefixIconConstraints: const BoxConstraints(minWidth: 44),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.count});

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppColors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ),
        Container(
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.sage.withValues(alpha: 0.12)),
          ),
          child: Center(
            child: Text(
              '$count ${count == 1 ? 'item' : 'items'}',
              style: const TextStyle(
                color: AppColors.sage,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({super.key, required this.product, required this.onTap});

  final Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLow = product.stockStatus == ProductStockStatus.lowStock;
    final isOut = product.stockStatus == ProductStockStatus.outOfStock;
    final borderColor = isOut
        ? AppColors.danger
        : isLow
        ? AppColors.accent
        : AppColors.navy.withValues(alpha: 0.06);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: AppColors.sage,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: borderColor,
              width: isLow || isOut ? 1.4 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: isOut
                    ? AppColors.danger.withValues(alpha: 0.10)
                    : isLow
                    ? AppColors.accent.withValues(alpha: 0.12)
                    : Colors.black.withValues(alpha: 0.16),
                blurRadius: 14,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: isLow || isOut
                          ? AppColors.accent.withValues(alpha: 0.24)
                          : AppColors.navy.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      Icons.rice_bowl_rounded,
                      size: 18,
                      color: AppColors.navy.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.navy,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          product.sackSizes.isEmpty
                              ? 'No sack sizes'
                              : '${product.sackSizes.map((size) => size.label).join(' · ')} sacks',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.navy.withValues(alpha: 0.58),
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            height: 1.2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  InventoryStatusPill(
                    status: product.stockStatus,
                    archived: product.isArchived,
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Text(
                    formatSacks(product.stockSacks),
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      height: 1,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _priceLabel(product),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: AppColors.navy.withValues(alpha: 0.62),
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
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

String _priceLabel(Product product) {
  final size = product.stockCountSackSize;
  if (size == null) return 'Price not set';
  final price = product.sellingPrice(size);
  if (price == null) return 'Price not set';
  return '${formatPeso(price)} / 1 sack (${size.label})';
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.filter, required this.hasQuery});

  final _InventoryFilter filter;
  final bool hasQuery;

  @override
  Widget build(BuildContext context) {
    if (hasQuery) {
      return const InventoryEmptyState(
        title: 'No rice products match your search.',
        message: 'Try a different product name.',
        icon: Icons.search_off_rounded,
      );
    }
    return switch (filter) {
      _InventoryFilter.archived => const InventoryEmptyState(
        title: 'No archived products.',
        message: 'Products you archive will appear here with their history.',
        icon: Icons.archive_outlined,
      ),
      _InventoryFilter.lowStock => const InventoryEmptyState(
        title: 'No low-stock products.',
        message: 'Products at or below 250 kg will appear here.',
        icon: Icons.warning_amber_rounded,
      ),
      _InventoryFilter.outOfStock => const InventoryEmptyState(
        title: 'No out-of-stock products.',
        message: 'Products with zero stock will appear here.',
        icon: Icons.remove_shopping_cart_rounded,
      ),
      _InventoryFilter.active => const InventoryEmptyState(
        title: 'No active rice products yet.',
        message: 'Tap Add Product to create your first inventory item.',
      ),
    };
  }
}
