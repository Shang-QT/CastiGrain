import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/inventory_calculations.dart';
import '../services/inventory_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/inventory_widgets.dart';

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key, required this.repository});

  final InventoryRepository repository;

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _price25Controller = TextEditingController();
  final _price50Controller = TextEditingController();
  final _sacks25Controller = TextEditingController();
  final _sacks50Controller = TextEditingController();

  SackSize? _sackSize;

  bool _isSubmitting = false;
  String? _sackSizeError;

  @override
  void dispose() {
    _nameController.dispose();
    _price25Controller.dispose();
    _price50Controller.dispose();
    _sacks25Controller.dispose();
    _sacks50Controller.dispose();
    super.dispose();
  }

  double _parse(TextEditingController controller) {
    return double.tryParse(controller.text.trim()) ?? 0;
  }

  double get _openingStockKg {
    final size = _sackSize;
    if (size == null) return 0;
    final controller = size == SackSize.kg25
        ? _sacks25Controller
        : _sacks50Controller;
    return _parse(controller) * size.kilograms;
  }

  void _selectSackSize(SackSize size) {
    setState(() {
      if (_sackSize != size) {
        if (_sackSize == SackSize.kg25) {
          _price25Controller.clear();
          _sacks25Controller.clear();
        } else if (_sackSize == SackSize.kg50) {
          _price50Controller.clear();
          _sacks50Controller.clear();
        }
      }
      _sackSize = size;
      _sackSizeError = null;
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _sackSizeError = _sackSize == null ? 'Select a sack size.' : null;
    });
    final selectedSackSize = _sackSize;
    if (!_formKey.currentState!.validate() || selectedSackSize == null) return;

    setState(() => _isSubmitting = true);
    try {
      final draft = ProductDraft(
        name: _nameController.text.trim(),
        sackSizes: [selectedSackSize],
        opening25KgSacks: selectedSackSize == SackSize.kg25
            ? _parse(_sacks25Controller)
            : 0,
        opening50KgSacks: selectedSackSize == SackSize.kg50
            ? _parse(_sacks50Controller)
            : 0,
        sellingPrice25Kg: selectedSackSize == SackSize.kg25
            ? _parse(_price25Controller)
            : null,
        sellingPrice50Kg: selectedSackSize == SackSize.kg50
            ? _parse(_price50Controller)
            : null,
      );
      await widget.repository.addProduct(draft);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on InventoryException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (error, stackTrace) {
      debugPrint('Unable to add product: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Unable to add the product right now. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return InventoryPageScaffold(
      children: [
        const InventoryPageTitle('Add Product'),
        const SizedBox(height: 26),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const InventoryFormHeading('Product information'),
              const SizedBox(height: 12),
              const InventoryFieldLabel('Product name'),
              TextFormField(
                key: const ValueKey('add-product-name'),
                controller: _nameController,
                enabled: !_isSubmitting,
                textInputAction: TextInputAction.next,
                textCapitalization: TextCapitalization.words,
                style: inventoryFieldTextStyle,
                cursorColor: AppColors.navy,
                decoration: inventoryFieldDecoration(
                  hint: 'Enter rice product name',
                  enabled: !_isSubmitting,
                  prefixIcon: Icons.rice_bowl_outlined,
                ),
                validator: (value) => InventoryValidation.requiredText(
                  value,
                  label: 'the product name',
                ),
              ),
              const SizedBox(height: 28),
              const InventoryFormHeading('Available sack size'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  InventoryChoiceChip(
                    key: const ValueKey('add-sack-size-25'),
                    label: '25 kg sacks',
                    selected: _sackSize == SackSize.kg25,
                    onTap: _isSubmitting
                        ? null
                        : () => _selectSackSize(SackSize.kg25),
                    icon: Icons.inventory_2_outlined,
                  ),
                  InventoryChoiceChip(
                    key: const ValueKey('add-sack-size-50'),
                    label: '50 kg sacks',
                    selected: _sackSize == SackSize.kg50,
                    onTap: _isSubmitting
                        ? null
                        : () => _selectSackSize(SackSize.kg50),
                    icon: Icons.inventory_2_outlined,
                  ),
                ],
              ),
              if (_sackSizeError != null) ...[
                const SizedBox(height: 7),
                Text(
                  _sackSizeError!,
                  style: const TextStyle(
                    color: AppColors.danger,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              if (_sackSize != null) ...[
                const SizedBox(height: 28),
                const InventoryFormHeading('Selling price'),
                const SizedBox(height: 12),
                if (_sackSize == SackSize.kg25) ...[
                  const InventoryFieldLabel('Price per 25 kg sack (₱)'),
                  TextFormField(
                    key: const ValueKey('add-price-25'),
                    controller: _price25Controller,
                    enabled: !_isSubmitting,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    style: inventoryFieldTextStyle,
                    cursorColor: AppColors.navy,
                    decoration: inventoryFieldDecoration(
                      hint: 'Enter 25 kg sack price',
                      enabled: !_isSubmitting,
                      prefixIcon: Icons.payments_outlined,
                    ),
                    validator: (value) => InventoryValidation.nonNegativeNumber(
                      value,
                      label: 'the 25 kg sack selling price',
                    ),
                  ),
                ],
                if (_sackSize == SackSize.kg50) ...[
                  const InventoryFieldLabel('Price per 50 kg sack (₱)'),
                  TextFormField(
                    key: const ValueKey('add-price-50'),
                    controller: _price50Controller,
                    enabled: !_isSubmitting,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    style: inventoryFieldTextStyle,
                    cursorColor: AppColors.navy,
                    decoration: inventoryFieldDecoration(
                      hint: 'Enter 50 kg sack price',
                      enabled: !_isSubmitting,
                      prefixIcon: Icons.payments_outlined,
                    ),
                    validator: (value) => InventoryValidation.nonNegativeNumber(
                      value,
                      label: 'the 50 kg sack selling price',
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 28),
              const InventoryFormHeading('Opening stock'),
              const SizedBox(height: 12),
              if (_sackSize == null)
                Text(
                  'Select a sack size to enter opening stock.',
                  style: TextStyle(
                    color: AppColors.mist.withValues(alpha: 0.9),
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                )
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked = constraints.maxWidth < 330;
                    final fields = <Widget>[
                      if (_sackSize == SackSize.kg25)
                        _SackQuantityField(
                          fieldKey: const ValueKey('add-sacks-25'),
                          label: '25 kg sacks',
                          hint: '25 kg sacks quantity',
                          controller: _sacks25Controller,
                          enabled: !_isSubmitting,
                          onChanged: (_) => setState(() {}),
                        ),
                      if (_sackSize == SackSize.kg50)
                        _SackQuantityField(
                          fieldKey: const ValueKey('add-sacks-50'),
                          label: '50 kg sacks',
                          hint: '50 kg sacks quantity',
                          controller: _sacks50Controller,
                          enabled: !_isSubmitting,
                          onChanged: (_) => setState(() {}),
                        ),
                    ];
                    if (stacked) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < fields.length; i++) ...[
                            if (i > 0) const SizedBox(height: 14),
                            fields[i],
                          ],
                        ],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < fields.length; i++) ...[
                          if (i > 0) const SizedBox(width: 10),
                          Expanded(child: fields[i]),
                        ],
                      ],
                    );
                  },
                ),
              const SizedBox(height: 14),
              _OpeningStockPreview(
                stockKg: _openingStockKg,
                  sackSize: _sackSize,
                  sacks: switch (_sackSize) {
                    SackSize.kg25 => _parse(_sacks25Controller),
                    SackSize.kg50 => _parse(_sacks50Controller),
                    null => 0,
                  },
              ),
              const SizedBox(height: 30),
              InventoryPrimaryButton(
                label: 'Save Product',
                loadingLabel: 'Saving product...',
                icon: Icons.check_rounded,
                isLoading: _isSubmitting,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SackQuantityField extends StatelessWidget {
  const _SackQuantityField({
    required this.fieldKey,
    required this.label,
    required this.hint,
    required this.controller,
    required this.enabled,
    required this.onChanged,
  });

  final Key fieldKey;
  final String label;
  final String hint;
  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InventoryFieldLabel(label),
        TextFormField(
          key: fieldKey,
          controller: controller,
          enabled: enabled,
          keyboardType: const TextInputType.numberWithOptions(decimal: false),
          textInputAction: TextInputAction.next,
          style: inventoryFieldTextStyle,
          cursorColor: AppColors.navy,
          onChanged: onChanged,
          decoration: inventoryFieldDecoration(hint: hint, enabled: enabled),
          validator: (value) => InventoryValidation.nonNegativeWholeNumber(
            value,
            label: label,
            required: false,
          ),
        ),
      ],
    );
  }
}

class _OpeningStockPreview extends StatelessWidget {
  const _OpeningStockPreview({
    required this.stockKg,
    required this.sackSize,
    required this.sacks,
  });

  final double stockKg;
  final SackSize? sackSize;
  final double sacks;

  @override
  Widget build(BuildContext context) {
    final hasQuantity = sackSize != null && sacks > 0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 2),
          child: Icon(Icons.scale_outlined, size: 16, color: AppColors.accent),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Calculated opening stock',
                style: TextStyle(
                  color: AppColors.mist,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (hasQuantity) ...[
                const SizedBox(height: 2),
                Text(
                  '${formatNumber(sacks)} × ${sackSize!.kilograms} kg',
                  style: TextStyle(
                    color: AppColors.sage.withValues(alpha: 0.9),
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 10),
        Text(
          formatKilograms(stockKg),
          style: const TextStyle(
            color: AppColors.white,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}
