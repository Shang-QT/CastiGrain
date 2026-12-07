import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/product.dart';
import '../models/stock_movement.dart';
import '../services/inventory_calculations.dart';
import '../services/inventory_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/inventory_widgets.dart';
import '../widgets/subpage_header.dart';

class StockAdjustmentScreen extends StatefulWidget {
  const StockAdjustmentScreen({
    super.key,
    required this.repository,
    required this.product,
  });

  final InventoryRepository repository;
  final Product product;

  @override
  State<StockAdjustmentScreen> createState() => _StockAdjustmentScreenState();
}

class _StockAdjustmentScreenState extends State<StockAdjustmentScreen> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _reasonController = TextEditingController();

  StockMovementType _type = StockMovementType.received;
  SackSize? _sackSize;
  bool _isSubmitting = false;
  String? _sackSizeError;

  static const List<StockMovementType> _availableTypes = [
    StockMovementType.received,
    StockMovementType.deducted,
    StockMovementType.damaged,
  ];

  @override
  void initState() {
    super.initState();
    _sackSize = widget.product.sackSizes.isEmpty
        ? null
        : widget.product.sackSizes.first;
  }

  @override
  void dispose() {
    _quantityController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  bool get _increasesStock => _type == StockMovementType.received;

  double get _enteredQuantity =>
      double.tryParse(_quantityController.text.trim()) ?? 0;

  double get _quantityKg {
    final quantity = _enteredQuantity;
    final size = _sackSize;
    if (quantity <= 0 || size == null) return 0;
    return quantity * size.kilograms;
  }

  double get _signedQuantityKg => _increasesStock ? _quantityKg : -_quantityKg;

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();

    final sackSizeError = InventoryCalculator.validateSupportedSackSize(
      sackSize: _sackSize,
      supported: widget.product.sackSizes,
    );
    setState(() => _sackSizeError = sackSizeError);
    if (!_formKey.currentState!.validate() || sackSizeError != null) return;

    final quantityKg = _signedQuantityKg;
    if (!_increasesStock) {
      final decreaseError = InventoryCalculator.validateDecrease(
        currentStockKg: widget.product.stockKg,
        decreaseKg: quantityKg.abs(),
      );
      if (decreaseError != null) {
        _showMessage(decreaseError);
        return;
      }
    }

    setState(() => _isSubmitting = true);
    try {
      await widget.repository.recordStockMovement(
        productId: widget.product.id,
        type: _type,
        quantityKg: quantityKg,
        quantitySacks: _increasesStock ? _enteredQuantity : -_enteredQuantity,
        sackSize: _sackSize,
        reason: _reasonController.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on FirebaseException catch (error) {
      debugPrint(
        'Unable to record stock movement (${error.code}): ${error.message}',
      );
      if (!mounted) return;
      final message = error.code == 'permission-denied'
          ? 'Firestore denied this stock update. Publish the current Firestore Rules, then try again.'
          : 'Unable to record stock movement (${error.code}): '
                '${error.message ?? 'Check your connection and try again.'}';
      _showMessage(message);
    } on InventoryException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (error, stackTrace) {
      debugPrint('Unable to record stock movement: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Unable to record the stock movement. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.product.isArchived) {
      return InventoryPageScaffold(
        children: [
          InventorySubPageHeader(
            title: 'Adjust Stock',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(height: 26),
          const InventoryEmptyState(
            title: 'This product is archived.',
            message: 'Restore the product before recording a stock movement.',
            icon: Icons.archive_outlined,
          ),
        ],
      );
    }

    if (widget.product.sackSizes.isEmpty) {
      return InventoryPageScaffold(
        children: [
          InventorySubPageHeader(
            title: 'Adjust Stock',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(height: 26),
          const InventoryEmptyState(
            title: 'No sack size available.',
            message: 'A sack size is required before stock can be adjusted.',
            icon: Icons.inventory_2_outlined,
          ),
        ],
      );
    }

    final hasMultipleSackSizes = widget.product.sackSizes.length > 1;
    final previewStock = widget.product.stockKg + _signedQuantityKg;
    final stockWouldGoNegative = previewStock < -0.000001;

    return InventoryPageScaffold(
      children: [
        SubpageHeader(
          title: 'Adjust Stock',
          onBack: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(height: 20),
        _CurrentStockSummary(product: widget.product, sackSize: _sackSize!),
        const SizedBox(height: 12),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InventoryFormSection(
                title: 'Stock movement',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const InventoryFieldLabel('Movement type'),
                    Container(
                      height: 52,
                      padding: const EdgeInsets.symmetric(horizontal: 13),
                      decoration: BoxDecoration(
                        color: AppColors.sage,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.navy.withValues(alpha: 0.16),
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<StockMovementType>(
                          key: const ValueKey('movement-type-dropdown'),
                          value: _type,
                          isExpanded: true,
                          isDense: true,
                          borderRadius: BorderRadius.circular(12),
                          dropdownColor: AppColors.surfaceRaised,
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: AppColors.navy.withValues(alpha: 0.6),
                          ),
                          style: inventoryFieldTextStyle,
                          selectedItemBuilder: (context) => [
                            for (final type in _availableTypes)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  type.label,
                                  style: inventoryFieldTextStyle,
                                ),
                              ),
                          ],
                          items: [
                            for (final type in _availableTypes)
                              DropdownMenuItem<StockMovementType>(
                                value: type,
                                child: Text(
                                  type.label,
                                  style: const TextStyle(
                                    color: AppColors.white,
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                          onChanged: _isSubmitting
                              ? null
                              : (type) {
                                  if (type != null) {
                                    setState(() => _type = type);
                                  }
                                },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              InventoryFormSection(
                title: 'Quantity',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (hasMultipleSackSizes) ...[
                      const InventoryFieldLabel('Sack size'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final size in widget.product.sackSizes)
                            InventoryChoiceChip(
                              key: ValueKey(
                                'adjustment-sack-size-${size.kilograms}',
                              ),
                              label: '${size.label} sacks',
                              selected: _sackSize == size,
                              onTap: _isSubmitting
                                  ? null
                                  : () => setState(() {
                                      _sackSize = size;
                                      _sackSizeError = null;
                                    }),
                            ),
                        ],
                      ),
                      if (_sackSizeError != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _sackSizeError!,
                          style: const TextStyle(
                            color: AppColors.danger,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                    ],
                    InventoryFieldLabel(
                      'Quantity (${_sackSize!.label} sacks)',
                    ),
                    TextFormField(
                      key: const ValueKey('adjustment-quantity'),
                      controller: _quantityController,
                      enabled: !_isSubmitting,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      style: inventoryFieldTextStyle,
                      cursorColor: AppColors.navy,
                      onChanged: (_) => setState(() {}),
                      decoration: inventoryFieldDecoration(
                        hint: 'Enter the number of sacks',
                        enabled: !_isSubmitting,
                      ),
                      validator: (value) =>
                          InventoryValidation.positiveWholeNumber(
                            value,
                            label: 'Quantity',
                          ),
                    ),
                    const SizedBox(height: 12),
                    _QuantityPreview(
                      product: widget.product,
                      quantityKg: _quantityKg,
                      isIncrease: _increasesStock,
                      wouldGoNegative: stockWouldGoNegative,
                      sackSize: _sackSize!,
                      sacks: _enteredQuantity,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              InventoryFormSection(
                title: 'Movement note',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const InventoryFieldLabel('Reason or reference'),
                    TextFormField(
                      key: const ValueKey('adjustment-reason'),
                      controller: _reasonController,
                      enabled: !_isSubmitting,
                      textInputAction: TextInputAction.done,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 2,
                      style: inventoryFieldTextStyle,
                      cursorColor: AppColors.navy,
                      onFieldSubmitted: (_) => _submit(),
                      decoration: inventoryFieldDecoration(
                        hint: 'e.g. Supplier delivery or stock count correction',
                        enabled: !_isSubmitting,
                      ),
                      validator: (value) =>
                          InventoryValidation.requiredText(
                            value,
                            label: 'a reason or reference',
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              InventoryPrimaryButton(
                label: 'Record Movement',
                loadingLabel: 'Recording movement...',
                icon: Icons.check_rounded,
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
              const SizedBox(height: 8),
              Text(
                'Movements are permanent. Record another movement to correct one.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.mist.withValues(alpha: 0.86),
                  fontSize: 10.5,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CurrentStockSummary extends StatelessWidget {
  const _CurrentStockSummary({required this.product, required this.sackSize});

  final Product product;
  final SackSize sackSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.10)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: AppColors.sage.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.warehouse_rounded,
              size: 17,
              color: AppColors.sageLight.withValues(alpha: 0.9),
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
                    color: AppColors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${formatSacks(product.stockKg / sackSize.kilograms)} on hand',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.mist,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InventoryStatusPill(status: product.stockStatus),
        ],
      ),
    );
  }
}

class _QuantityPreview extends StatelessWidget {
  const _QuantityPreview({
    required this.product,
    required this.quantityKg,
    required this.isIncrease,
    required this.wouldGoNegative,
    required this.sackSize,
    required this.sacks,
  });

  final Product product;
  final double quantityKg;
  final bool isIncrease;
  final bool wouldGoNegative;
  final SackSize sackSize;
  final double sacks;

  @override
  Widget build(BuildContext context) {
    final signedKg = isIncrease ? quantityKg : -quantityKg;
    final newStock = product.stockKg + signedKg;
    final accent = wouldGoNegative
        ? AppColors.danger
        : (isIncrease ? AppColors.sageLight : AppColors.accent);
    final size = sackSize;
    final detail = formatSacks(sacks);
    final currentSacks = product.stockKg / size.kilograms;
    final newSacks = (newStock < 0 ? 0 : newStock) / size.kilograms;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          Icon(
            isIncrease ? Icons.north_east_rounded : Icons.south_west_rounded,
            size: 17,
            color: accent,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isIncrease ? 'STOCK WILL INCREASE' : 'STOCK WILL DECREASE',
                  style: TextStyle(
                    color: accent,
                    fontSize: 8,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  detail,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  wouldGoNegative
                      ? 'This would exceed the available stock.'
                      : '${formatSacks(currentSacks)} → '
                            '${formatSacks(newSacks)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: wouldGoNegative ? AppColors.danger : AppColors.mist,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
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
