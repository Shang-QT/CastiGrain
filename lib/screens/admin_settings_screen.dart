import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/supplier.dart';
import '../services/firestore_supplier_repository.dart';
import '../services/supplier_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/inventory_widgets.dart';
import '../widgets/purchase_widgets.dart';

/// Admin Settings currently hosts supplier management.
///
/// Purchases deliberately has no Add Supplier action; suppliers are created
/// and maintained here and only selected from the purchase workflow.
class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key, this.supplierRepository});

  final SupplierRepository? supplierRepository;

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  late final SupplierRepository _repository =
      widget.supplierRepository ?? FirestoreSupplierRepository();
  late Stream<List<Supplier>> _suppliersStream = _repository.watchSuppliers(
    includeArchived: true,
  );
  bool _busy = false;

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addSupplier() async {
    final draft = await showDialog<SupplierDraft>(
      context: context,
      barrierColor: AppColors.navy.withValues(alpha: 0.72),
      builder: (_) => const _SupplierEditorDialog(),
    );
    if (draft == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _repository.addSupplier(draft);
      if (mounted) _message('Supplier added.');
    } on SupplierException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Supplier could not be added.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editSupplier(Supplier supplier) async {
    final draft = await showDialog<SupplierDraft>(
      context: context,
      barrierColor: AppColors.navy.withValues(alpha: 0.72),
      builder: (_) => _SupplierEditorDialog(supplier: supplier),
    );
    if (draft == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await _repository.updateSupplier(supplierId: supplier.id, draft: draft);
      if (mounted) _message('Supplier updated.');
    } on SupplierException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Supplier could not be updated.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleArchived(Supplier supplier) async {
    setState(() => _busy = true);
    try {
      await _repository.setArchived(
        supplierId: supplier.id,
        archived: !supplier.isArchived,
      );
      if (mounted) {
        _message(
          supplier.isArchived
              ? 'Supplier restored and available for purchases.'
              : 'Supplier archived and hidden from new purchases.',
        );
      }
    } on SupplierException catch (error) {
      _message(error.message);
    } on FirebaseException catch (error) {
      _message(error.message ?? 'Supplier could not be updated.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return InventoryPageScaffold(
      children: [
        InventoryPageHeader(
          eyebrow: 'ADMIN',
          title: 'Settings',
          subtitle: 'Manage the suppliers available to the Purchases module.',
          onBack: () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            const Expanded(
              child: InventoryFormHeading(
                'Suppliers',
                description:
                    'Supplier creation and changes are kept out of the '
                    'purchase workflow.',
              ),
            ),
            const SizedBox(width: 10),
            TextButton.icon(
              onPressed: _busy ? null : _addSupplier,
              icon: const Icon(Icons.add_rounded, size: 17),
              label: const Text('Add Supplier'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accent,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        StreamBuilder<List<Supplier>>(
          stream: _suppliersStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return InventoryErrorState(
                message: 'Check your connection and sign-in, then try again.',
                onRetry: () => setState(() {
                  _suppliersStream = _repository.watchSuppliers(
                    includeArchived: true,
                  );
                }),
              );
            }
            if (!snapshot.hasData) {
              return const InventoryLoadingState(
                message: 'Loading suppliers...',
              );
            }
            final suppliers = snapshot.data!;
            if (suppliers.isEmpty) {
              return const InventoryEmptyState(
                title: 'No suppliers yet',
                message:
                    'Add a supplier here first. It will then appear in the '
                    'New Purchase supplier list.',
                icon: Icons.local_shipping_outlined,
              );
            }
            return Column(
              children: [
                for (var index = 0; index < suppliers.length; index++) ...[
                  _SupplierCard(
                    supplier: suppliers[index],
                    busy: _busy,
                    onEdit: () => _editSupplier(suppliers[index]),
                    onToggleArchived: () => _toggleArchived(suppliers[index]),
                  ),
                  if (index != suppliers.length - 1) const SizedBox(height: 9),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SupplierCard extends StatelessWidget {
  const _SupplierCard({
    required this.supplier,
    required this.busy,
    required this.onEdit,
    required this.onToggleArchived,
  });

  final Supplier supplier;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onToggleArchived;

  @override
  Widget build(BuildContext context) {
    final details = [
      if (supplier.contactPerson != null) supplier.contactPerson!,
      if (supplier.phone != null) supplier.phone!,
      if (supplier.address != null) supplier.address!,
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: (supplier.isArchived ? AppColors.mist : AppColors.sage)
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              Icons.local_shipping_rounded,
              size: 18,
              color: supplier.isArchived ? AppColors.mist : AppColors.sage,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        supplier.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (supplier.isArchived) ...[
                      const SizedBox(width: 6),
                      const PurchaseStatusChip(
                        label: 'Archived',
                        tone: PurchaseChipTone.muted,
                      ),
                    ],
                  ],
                ),
                if (details.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    details.join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.mist,
                      fontSize: 10.5,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: busy ? null : onEdit,
            tooltip: 'Edit supplier',
            icon: const Icon(Icons.edit_outlined),
            color: AppColors.sageLight,
            iconSize: 18,
          ),
          IconButton(
            onPressed: busy ? null : onToggleArchived,
            tooltip: supplier.isArchived
                ? 'Restore supplier'
                : 'Archive supplier',
            icon: Icon(
              supplier.isArchived
                  ? Icons.unarchive_outlined
                  : Icons.archive_outlined,
            ),
            color: supplier.isArchived ? AppColors.accent : AppColors.mist,
            iconSize: 18,
          ),
        ],
      ),
    );
  }
}

class _SupplierEditorDialog extends StatefulWidget {
  const _SupplierEditorDialog({this.supplier});

  final Supplier? supplier;

  @override
  State<_SupplierEditorDialog> createState() => _SupplierEditorDialogState();
}

class _SupplierEditorDialogState extends State<_SupplierEditorDialog> {
  late final TextEditingController _nameController = TextEditingController(
    text: widget.supplier?.name ?? '',
  );
  late final TextEditingController _contactController = TextEditingController(
    text: widget.supplier?.contactPerson ?? '',
  );
  late final TextEditingController _phoneController = TextEditingController(
    text: widget.supplier?.phone ?? '',
  );
  late final TextEditingController _addressController = TextEditingController(
    text: widget.supplier?.address ?? '',
  );

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  bool get _valid => _nameController.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final editing = widget.supplier != null;
    return AlertDialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        editing ? 'Edit Supplier' : 'Add Supplier',
        style: const TextStyle(
          color: AppColors.white,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _nameController,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              style: purchaseFieldTextStyle,
              decoration: purchaseFieldDecoration(label: 'Supplier name'),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 11),
            TextFormField(
              controller: _contactController,
              textCapitalization: TextCapitalization.words,
              style: purchaseFieldTextStyle,
              decoration: purchaseFieldDecoration(
                label: 'Contact person (optional)',
              ),
            ),
            const SizedBox(height: 11),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9+()\-\s]')),
              ],
              style: purchaseFieldTextStyle,
              decoration: purchaseFieldDecoration(label: 'Phone (optional)'),
            ),
            const SizedBox(height: 11),
            TextFormField(
              controller: _addressController,
              textCapitalization: TextCapitalization.sentences,
              maxLines: 2,
              style: purchaseFieldTextStyle,
              decoration: purchaseFieldDecoration(label: 'Address (optional)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.of(context).pop(
                  SupplierDraft(
                    name: _nameController.text,
                    contactPerson: _contactController.text,
                    phone: _phoneController.text,
                    address: _addressController.text,
                  ),
                )
              : null,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.accent,
            foregroundColor: AppColors.navy,
          ),
          child: Text(editing ? 'Save Changes' : 'Add Supplier'),
        ),
      ],
    );
  }
}
