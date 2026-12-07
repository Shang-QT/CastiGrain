import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/product.dart';
import '../models/stock_movement.dart';
import '../services/inventory_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/inventory_widgets.dart';
import '../widgets/subpage_header.dart';
import 'edit_product_screen.dart';
import 'stock_adjustment_screen.dart';

enum ProductDetailsResult { restored, deleted }

class ProductDetailsScreen extends StatefulWidget {
  const ProductDetailsScreen({
    super.key,
    required this.repository,
    required this.productId,
    required this.initialProduct,
  });

  final InventoryRepository repository;
  final String productId;
  final Product initialProduct;

  @override
  State<ProductDetailsScreen> createState() => _ProductDetailsScreenState();
}

class _ProductDetailsScreenState extends State<ProductDetailsScreen> {
  late Stream<Product?> _productStream;
  late Stream<List<StockMovement>> _movementsStream;
  bool _isArchiving = false;

  @override
  void initState() {
    super.initState();
    _subscribe();
  }

  void _subscribe() {
    _productStream = widget.repository.watchProduct(widget.productId);
    _movementsStream = widget.repository.watchMovements(widget.productId);
  }

  void _retry() {
    setState(_subscribe);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openEdit(Product product) async {
    final updated = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            EditProductScreen(repository: widget.repository, product: product),
      ),
    );
    if (updated == true && mounted) {
      _showMessage('Product details updated.');
    }
  }

  Future<void> _openAdjustment(Product product) async {
    final recorded = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => StockAdjustmentScreen(
          repository: widget.repository,
          product: product,
        ),
      ),
    );
    if (recorded == true && mounted) {
      _showMessage('Stock movement recorded.');
    }
  }

  Future<void> _toggleArchive(Product product) async {
    if (_isArchiving) return;

    if (!product.isArchived) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          backgroundColor: AppColors.surface,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          title: const Text(
            'Archive product?',
            style: TextStyle(
              color: AppColors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          content: Text(
            '${product.name} will be hidden from the active inventory. '
            'Its stock and movement history are kept.',
            style: const TextStyle(
              color: AppColors.mist,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.danger),
              child: const Text('Archive'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _isArchiving = true);
    try {
      await widget.repository.setArchived(
        productId: product.id,
        archived: !product.isArchived,
      );
      if (!mounted) return;
      if (product.isArchived) {
        Navigator.of(context).pop(ProductDetailsResult.restored);
      } else {
        _showMessage('Product archived. History preserved.');
      }
    } on InventoryException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } on FirebaseException catch (error) {
      if (!mounted) return;
      _showMessage(
        error.code == 'permission-denied'
            ? 'Firestore denied this update. Publish the current Firestore Rules, then try again.'
            : 'Unable to update the product (${error.code}). Please try again.',
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to update product archive state: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Unable to update the product. Please try again.');
    } finally {
      if (mounted) setState(() => _isArchiving = false);
    }
  }

  Future<void> _deleteArchivedProduct(Product product) async {
    if (_isArchiving || !product.isArchived) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Delete archived product?',
          style: TextStyle(
            color: AppColors.white,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        content: Text(
          '${product.name} will be permanently removed from inventory. '
          'Stock movement history and completed sales will be retained.',
          style: const TextStyle(
            color: AppColors.mist,
            fontSize: 13,
            height: 1.5,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete permanently'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isArchiving = true);
    try {
      await widget.repository.deleteArchivedProduct(product.id);
      if (mounted) Navigator.of(context).pop(ProductDetailsResult.deleted);
    } on InventoryException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } on FirebaseException catch (error) {
      if (!mounted) return;
      _showMessage(
        error.code == 'permission-denied'
            ? 'Firestore denied this deletion. Publish the current Firestore Rules, then try again.'
            : 'Unable to delete the product (${error.code}). Please try again.',
      );
    } catch (error, stackTrace) {
      debugPrint('Unable to delete archived product: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Unable to delete the product. Please try again.');
    } finally {
      if (mounted) setState(() => _isArchiving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return InventoryPageScaffold(
      children: [
        SubpageHeader(
          title: 'Product Details',
          onBack: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(height: 20),
        StreamBuilder<Product?>(
          stream: _productStream,
          initialData: widget.initialProduct,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              debugPrint('Product details load failed: ${snapshot.error}');
              return InventoryErrorState(
                message: 'Check your connection and sign-in, then try again.',
                onRetry: _retry,
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return const InventoryLoadingState(
                message: 'Loading product details...',
              );
            }
            final product = snapshot.data;
            if (product == null) {
              return const InventoryEmptyState(
                title: 'Product not found.',
                message: 'This product may no longer be available.',
                icon: Icons.search_off_rounded,
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ProductHero(product: product),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InventorySecondaryButton(
                        label: 'Edit details',
                        icon: Icons.edit_outlined,
                        onPressed: _isArchiving
                            ? null
                            : () => _openEdit(product),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InventorySecondaryButton(
                        label: 'Adjust stock',
                        icon: Icons.tune_rounded,
                        onPressed: _isArchiving || product.isArchived
                            ? null
                            : () => _openAdjustment(product),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                InventorySecondaryButton(
                  key: const ValueKey('archive-product-button'),
                  label: product.isArchived
                      ? 'Restore Product'
                      : 'Archive Product',
                  icon: product.isArchived
                      ? Icons.unarchive_outlined
                      : Icons.archive_outlined,
                  danger: !product.isArchived,
                  onPressed: _isArchiving
                      ? null
                      : () => _toggleArchive(product),
                ),
                if (product.isArchived) ...[
                  const SizedBox(height: 10),
                  InventorySecondaryButton(
                    key: const ValueKey('delete-archived-product-button'),
                    label: 'Delete Product',
                    icon: Icons.delete_outline_rounded,
                    danger: true,
                    onPressed: _isArchiving
                        ? null
                        : () => _deleteArchivedProduct(product),
                  ),
                ],
                const SizedBox(height: 24),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Stock Movement History',
                        style: TextStyle(
                          color: AppColors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _retry,
                      tooltip: 'Refresh history',
                      style: IconButton.styleFrom(
                        foregroundColor: AppColors.mist,
                        fixedSize: const Size(34, 34),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                StreamBuilder<List<StockMovement>>(
                  stream: _movementsStream,
                  builder: (context, movementSnapshot) {
                    if (movementSnapshot.hasError) {
                      debugPrint(
                        'Movement history load failed: '
                        '${movementSnapshot.error}',
                      );
                      return InventoryErrorState(
                        message: 'Unable to load the movement history.',
                        onRetry: _retry,
                      );
                    }
                    if (movementSnapshot.connectionState ==
                            ConnectionState.waiting &&
                        !movementSnapshot.hasData) {
                      return const InventoryLoadingState(
                        message: 'Loading movement history...',
                      );
                    }
                    final movements =
                        movementSnapshot.data ?? const <StockMovement>[];
                    if (movements.isEmpty) {
                      return const InventoryEmptyState(
                        title: 'No stock movements yet.',
                        message:
                            'Opening stock or adjustments will appear here.',
                        icon: Icons.history_rounded,
                      );
                    }
                    return Column(
                      children: [
                        for (var i = 0; i < movements.length; i++) ...[
                          if (i > 0) const SizedBox(height: 9),
                          _MovementCard(
                            movement: movements[i],
                            stockCountSackSize: product.stockCountSackSize,
                          ),
                        ],
                      ],
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _ProductHero extends StatelessWidget {
  const _ProductHero({required this.product});

  final Product product;

  @override
  Widget build(BuildContext context) {
    final isLow = product.stockStatus == ProductStockStatus.lowStock;
    final isOut = product.stockStatus == ProductStockStatus.outOfStock;
    final borderColor = isOut
        ? AppColors.danger
        : isLow
        ? AppColors.accent
        : Colors.transparent;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: borderColor, width: isLow || isOut ? 1.5 : 0),
        boxShadow: [
          BoxShadow(
            color: isOut
                ? AppColors.danger.withValues(alpha: 0.12)
                : isLow
                ? AppColors.accent.withValues(alpha: 0.14)
                : AppColors.sage.withValues(alpha: 0.16),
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
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: AppColors.navy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.rice_bowl_rounded,
                  size: 23,
                  color: AppColors.navy.withValues(alpha: 0.85),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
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
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'STOCK ON HAND',
                      style: TextStyle(
                        color: AppColors.navy.withValues(alpha: 0.48),
                        fontSize: 8,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              product.stockCountSackSize == null
                                  ? 'No sack size'
                                  : formatSacks(product.stockSacks),
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.7,
                                height: 1,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'INVENTORY VALUE',
                    style: TextStyle(
                      color: AppColors.navy.withValues(alpha: 0.48),
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    product.sellingInventoryValue == null
                        ? 'Not set'
                        : formatPeso(product.sellingInventoryValue!),
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.3,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          _HeroPill(
            icon: Icons.payments_outlined,
            text: product.weightedAverageCostPerKg == null
                ? 'Cost not set'
                : 'Avg ${formatPesoPerKg(product.weightedAverageCostPerKg!)}',
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: AppColors.navy.withValues(alpha: 0.12)),
          const SizedBox(height: 7),
          _HeroDetailRow(
            label: 'Sack sizes',
            value: product.sackSizes.isEmpty
                ? 'None'
                : product.sackSizes.map((size) => size.label).join(' and '),
          ),
          for (final size in product.sackSizes) ...[
            const SizedBox(height: 7),
            _HeroDetailRow(
              label: '${size.label} selling price',
              value: switch (product.sellingPrice(size)) {
                null => 'Not set',
                final price => formatPeso(price),
              },
            ),
          ],
          const SizedBox(height: 7),
          _HeroDetailRow(
            label: 'Last updated',
            value: formatMovementDateTime(product.updatedAt),
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.navy.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: AppColors.navy.withValues(alpha: 0.55)),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: AppColors.navy.withValues(alpha: 0.75),
              fontSize: 9,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroDetailRow extends StatelessWidget {
  const _HeroDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: AppColors.navy.withValues(alpha: 0.55),
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AppColors.navy,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _MovementCard extends StatelessWidget {
  const _MovementCard({
    required this.movement,
    required this.stockCountSackSize,
  });

  final StockMovement movement;
  final SackSize? stockCountSackSize;

  @override
  Widget build(BuildContext context) {
    final isIncrease = movement.increasesStock;
    final isDamaged = movement.type == StockMovementType.damaged;
    final accent = isDamaged
        ? AppColors.danger
        : isIncrease
        ? AppColors.sage
        : AppColors.accent;
    final size = stockCountSackSize;
    final movementSacks = size == null
        ? null
        : movement.quantityKg.abs() / size.kilograms;
    final quantityLabel = movementSacks == null
        ? 'Sack count unavailable'
        : '${isIncrease ? '+' : '−'}${formatSacks(movementSacks)}';
    final balanceLabel = size == null
        ? 'Sack count unavailable'
        : 'Previous ${formatSacks(movement.previousStockKg / size.kilograms)}  →  '
              'New ${formatSacks(movement.newStockKg / size.kilograms)}';

    return InventorySurfaceCard(
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isDamaged
                      ? Icons.warning_amber_rounded
                      : isIncrease
                      ? Icons.north_east_rounded
                      : Icons.south_west_rounded,
                  size: 17,
                  color: accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      movement.type.label,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatMovementDateTime(movement.createdAt),
                      style: const TextStyle(
                        color: AppColors.mist,
                        fontSize: 9.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                quantityLabel,
                style: TextStyle(
                  color: accent,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: Text(
                  balanceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.mist,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if ((movement.reason?.trim().isNotEmpty ?? false) ||
              (movement.referenceId?.trim().isNotEmpty ?? false)) ...[
            const SizedBox(height: 6),
            Text(
              movement.reason?.trim().isNotEmpty == true
                  ? movement.reason!.trim()
                  : 'Reference: ${movement.referenceId}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: AppColors.white.withValues(alpha: 0.84),
                fontSize: 10.5,
                height: 1.35,
              ),
            ),
          ],
          if (movement.weightedAverageCostPerKg != null) ...[
            const SizedBox(height: 5),
            Text(
              'Average cost: '
              '${formatPesoPerKg(movement.weightedAverageCostPerKg!)}',
              style: TextStyle(
                color: AppColors.mist.withValues(alpha: 0.82),
                fontSize: 9.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
