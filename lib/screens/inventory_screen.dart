import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/app_header.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  static const _products = [
    _Product(
      name: 'Dinorado Rice',
      variety: 'Premium aromatic',
      stockKg: 250,
      isLowStock: false,
    ),
    _Product(
      name: 'Sinandomeng Rice',
      variety: 'Long-grain variety',
      stockKg: 180,
      isLowStock: false,
    ),
    _Product(
      name: 'Jasmine Rice',
      variety: 'Fragrant long-grain',
      stockKg: 45,
      isLowStock: true,
    ),
    _Product(
      name: 'Well-Milled Rice',
      variety: 'Regular milled',
      stockKg: 320,
      isLowStock: false,
    ),
    _Product(
      name: 'Premium Rice',
      variety: 'Special grade',
      stockKg: 30,
      isLowStock: true,
    ),
  ];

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

  List<_Product> get _filteredProducts {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _products;
    return _products
        .where(
          (product) =>
              product.name.toLowerCase().contains(query) ||
              product.variety.toLowerCase().contains(query),
        )
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final products = _filteredProducts;

    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 126),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppHeader(
              onNotifications: () =>
                  _showMessage('Notifications are not part of this preview.'),
              onProfile: () => _showMessage(
                'Profile settings are not part of this preview.',
              ),
            ),
            const SizedBox(height: 24),
            const _PageTitle(),
            const SizedBox(height: 20),
            const _SummaryRow(),
            const SizedBox(height: 16),
            _SearchField(
              controller: _searchController,
              onChanged: (value) => setState(() => _query = value),
            ),
            const SizedBox(height: 20),
            _SectionHeader(count: products.length),
            const SizedBox(height: 10),
            if (products.isEmpty)
              const _EmptyState()
            else
              Column(
                children: [
                  for (var i = 0; i < products.length; i++) ...[
                    if (i > 0) const SizedBox(height: 10),
                    _ProductCard(
                      product: products[i],
                      onTap: () => _showMessage(
                        '${products[i].name} details are not part of this preview.',
                      ),
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Product {
  const _Product({
    required this.name,
    required this.variety,
    required this.stockKg,
    required this.isLowStock,
  });

  final String name;
  final String variety;
  final int stockKg;
  final bool isLowStock;
}

class _PageTitle extends StatelessWidget {
  const _PageTitle();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'STOCK MANAGEMENT',
          style: TextStyle(
            color: AppColors.mist.withValues(alpha: 0.9),
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Inventory',
          style: TextStyle(
            color: AppColors.white,
            fontSize: 27,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.7,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Manage your rice products and stock levels.',
          style: TextStyle(color: AppColors.mist, fontSize: 13, height: 1.4),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        Expanded(
          child: _SummaryTile(
            label: 'PRODUCTS',
            value: '5',
            unit: 'items',
            caption: 'rice varieties',
            icon: Icons.inventory_2_rounded,
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: _SummaryTile(
            label: 'TOTAL STOCK',
            value: '825',
            unit: 'kg',
            caption: 'on hand',
            icon: Icons.warehouse_rounded,
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: _SummaryTile(
            label: 'LOW STOCK',
            value: '2',
            unit: 'items',
            caption: 'need restocking',
            icon: Icons.warning_amber_rounded,
            isAlert: true,
          ),
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.caption,
    required this.icon,
    this.isAlert = false,
  });

  final String label;
  final String value;
  final String unit;
  final String caption;
  final IconData icon;
  final bool isAlert;

  @override
  Widget build(BuildContext context) {
    final background = isAlert ? AppColors.surfaceRaised : AppColors.sage;
    final foreground = isAlert ? AppColors.accent : AppColors.navy;
    final labelColor = isAlert
        ? AppColors.mist
        : AppColors.navy.withValues(alpha: 0.72);
    final captionColor = isAlert
        ? AppColors.mist
        : AppColors.navy.withValues(alpha: 0.62);
    final iconColor = isAlert
        ? AppColors.accent
        : AppColors.navy.withValues(alpha: 0.55);

    return Container(
      height: 96,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: isAlert
            ? Border.all(color: AppColors.sage.withValues(alpha: 0.16))
            : null,
        boxShadow: [
          BoxShadow(
            color: (isAlert ? Colors.black : background).withValues(
              alpha: isAlert ? 0.28 : 0.16,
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
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                    height: 1,
                  ),
                ),
              ),
              Text(
                ' $unit',
                style: TextStyle(
                  color: captionColor,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0,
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
  const _SectionHeader({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Rice Products',
            style: TextStyle(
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
  const _ProductCard({required this.product, required this.onTap});

  final _Product product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLow = product.isLowStock;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Ink(
          height: 78,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.sage,
            borderRadius: BorderRadius.circular(20),
            border: isLow
                ? Border.all(color: AppColors.accent, width: 1.5)
                : Border.all(color: AppColors.navy.withValues(alpha: 0.06)),
            boxShadow: [
              BoxShadow(
                color: isLow
                    ? AppColors.accent.withValues(alpha: 0.14)
                    : Colors.black.withValues(alpha: 0.18),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isLow
                      ? AppColors.accent.withValues(alpha: 0.24)
                      : AppColors.navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.rice_bowl_rounded,
                  size: 22,
                  color: AppColors.navy.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      product.variety,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppColors.navy.withValues(alpha: 0.60),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        '${product.stockKg}',
                        style: const TextStyle(
                          color: AppColors.navy,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.4,
                          height: 1,
                        ),
                      ),
                      Text(
                        ' kg',
                        style: TextStyle(
                          color: AppColors.navy.withValues(alpha: 0.62),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  _StatusPill(isLowStock: isLow),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.isLowStock});

  final bool isLowStock;

  @override
  Widget build(BuildContext context) {
    final background = isLowStock
        ? AppColors.accent
        : AppColors.navy.withValues(alpha: 0.08);
    final foreground = isLowStock
        ? AppColors.navy
        : AppColors.navy.withValues(alpha: 0.72);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: foreground.withValues(alpha: 0.65),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            isLowStock ? 'Low Stock' : 'In Stock',
            style: TextStyle(
              color: foreground,
              fontSize: 8.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.10)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.search_off_rounded, size: 26, color: AppColors.mist),
          const SizedBox(height: 8),
          const Text(
            'No rice products match your search.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.white,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          const Text(
            'Try a different name or variety.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.mist, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
