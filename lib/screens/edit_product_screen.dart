import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/inventory_calculations.dart';
import '../services/inventory_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/inventory_widgets.dart';
import '../widgets/subpage_header.dart';

class EditProductScreen extends StatefulWidget {
  const EditProductScreen({
    super.key,
    required this.repository,
    required this.product,
  });

  final InventoryRepository repository;
  final Product product;

  @override
  State<EditProductScreen> createState() => _EditProductScreenState();
}

class _EditProductScreenState extends State<EditProductScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _price25Controller;
  late final TextEditingController _price50Controller;

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.product.name);
    _price25Controller = TextEditingController(
      text: _formatInput(widget.product.sellingPrice25Kg),
    );
    _price50Controller = TextEditingController(
      text: _formatInput(widget.product.sellingPrice50Kg),
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _price25Controller.dispose();
    _price50Controller.dispose();
    super.dispose();
  }

  String _formatInput(double? value) {
    if (value == null) return '';
    if (value == value.roundToDouble()) return value.toStringAsFixed(0);
    return value.toString();
  }

  double _parse(TextEditingController controller) {
    return double.tryParse(controller.text.trim()) ?? 0;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    try {
      await widget.repository.updateProductDetails(
        productId: widget.product.id,
        name: _nameController.text.trim(),
        sackSizes: widget.product.sackSizes,
        sellingPrice25Kg: widget.product.sackSizes.contains(SackSize.kg25)
            ? _parse(_price25Controller)
            : null,
        sellingPrice50Kg: widget.product.sackSizes.contains(SackSize.kg50)
            ? _parse(_price50Controller)
            : null,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on InventoryException catch (error) {
      if (!mounted) return;
      _showMessage(error.message);
    } catch (error, stackTrace) {
      debugPrint('Unable to update product: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (!mounted) return;
      _showMessage('Unable to update the product. Please try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return InventoryPageScaffold(
      children: [
        SubpageHeader(
          title: 'Edit Product',
          onBack: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(height: 20),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InventoryFormSection(
                title: 'Product information',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const InventoryFieldLabel('Product name'),
                    TextFormField(
                      key: const ValueKey('edit-product-name'),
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
                  ],
                ),
              ),
              if (widget.product.sackSizes.isNotEmpty) ...[
                const SizedBox(height: 12),
                InventoryFormSection(
                  title: 'Selling prices',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.product.sackSizes.contains(SackSize.kg25)) ...[
                        const InventoryFieldLabel(
                          'Price per 25 kg sack (₱)',
                        ),
                        TextFormField(
                          key: const ValueKey('edit-price-25'),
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
                          validator: (value) =>
                              InventoryValidation.nonNegativeNumber(
                                value,
                                label: 'the 25 kg sack selling price',
                              ),
                        ),
                        if (widget.product.sackSizes.contains(SackSize.kg50))
                          const SizedBox(height: 14),
                      ],
                      if (widget.product.sackSizes.contains(SackSize.kg50)) ...[
                        const InventoryFieldLabel(
                          'Price per 50 kg sack (₱)',
                        ),
                        TextFormField(
                          key: const ValueKey('edit-price-50'),
                          controller: _price50Controller,
                          enabled: !_isSubmitting,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          textInputAction: TextInputAction.done,
                          style: inventoryFieldTextStyle,
                          cursorColor: AppColors.navy,
                          onFieldSubmitted: (_) => _submit(),
                          decoration: inventoryFieldDecoration(
                            hint: 'Enter 50 kg sack price',
                            enabled: !_isSubmitting,
                            prefixIcon: Icons.payments_outlined,
                          ),
                          validator: (value) =>
                              InventoryValidation.nonNegativeNumber(
                                value,
                                label: 'the 50 kg sack selling price',
                              ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              InventoryPrimaryButton(
                label: 'Save Changes',
                loadingLabel: 'Saving changes...',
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
