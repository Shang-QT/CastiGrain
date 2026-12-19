import 'package:flutter/material.dart';

import '../models/purchase.dart';
import '../services/firestore_purchase_repository.dart';
import '../services/firestore_supplier_repository.dart';
import '../services/inventory_repository.dart';
import '../services/purchase_repository.dart';
import '../services/supplier_repository.dart';
import '../theme/app_theme.dart';
import '../utils/inventory_formatters.dart';
import '../widgets/app_header.dart';
import '../widgets/app_list_controls.dart';
import '../widgets/purchase_widgets.dart';
import 'new_purchase_screen.dart';
import 'purchase_details_screen.dart';

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({
    super.key,
    required this.inventoryRepository,
    this.purchaseRepository,
    this.supplierRepository,
    this.isActive = true,
    this.onOpenSettings,
    this.unpaidRequest = 0,
  });

  final InventoryRepository inventoryRepository;
  final PurchaseRepository? purchaseRepository;
  final SupplierRepository? supplierRepository;
  final bool isActive;
  final VoidCallback? onOpenSettings;
  final int unpaidRequest;

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final _searchController = TextEditingController();

  late final PurchaseRepository _purchaseRepository =
      widget.purchaseRepository ?? FirestorePurchaseRepository();
  late final SupplierRepository _supplierRepository =
      widget.supplierRepository ?? FirestoreSupplierRepository();

  Stream<List<PurchaseRecord>>? _purchasesStream;
  String _search = '';
  String _paymentFilter = 'All';
  String _receivingFilter = 'All';

  @override
  void initState() {
    super.initState();
    _startPurchasesStream();
  }

  @override
  void didUpdateWidget(covariant PurchasesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive != oldWidget.isActive) {
      _startPurchasesStream();
    }
    if (widget.unpaidRequest != oldWidget.unpaidRequest) {
      _paymentFilter = 'Unpaid';
    }
  }

  void _startPurchasesStream() {
    _purchasesStream = widget.isActive
        ? _purchaseRepository.watchPurchases()
        : null;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openNewPurchase() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NewPurchaseScreen(
          inventoryRepository: widget.inventoryRepository,
          supplierRepository: _supplierRepository,
          purchaseRepository: _purchaseRepository,
        ),
      ),
    );
    if (created == true && mounted) {
      _message('Purchase saved with Pending Receipt status.');
    }
  }

  Future<void> _openDetails(PurchaseRecord purchase) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => PurchaseDetailsScreen(
          purchase: purchase,
          purchaseRepository: _purchaseRepository,
        ),
      ),
    );
  }

  List<PurchaseRecord> _visiblePurchases(List<PurchaseRecord> purchases) {
    final search = _search.trim().toLowerCase();
    return purchases.where((purchase) {
      if (_paymentFilter == 'Paid' &&
          purchase.paymentStatus != PurchasePaymentStatus.paid) {
        return false;
      }
      if (_paymentFilter == 'Unpaid' &&
          purchase.paymentStatus != PurchasePaymentStatus.unpaid) {
        return false;
      }
      if (_receivingFilter != 'All' &&
          purchase.receivingStatus.label != _receivingFilter) {
        return false;
      }
      if (search.isNotEmpty) {
        final matchesNumber = purchase.purchaseNumber.toLowerCase().contains(
          search,
        );
        final matchesSupplier = purchase.supplierName.toLowerCase().contains(
          search,
        );
        final matchesProduct = purchase.items.any(
          (item) => item.productName.toLowerCase().contains(search),
        );
        if (!matchesNumber && !matchesSupplier && !matchesProduct) return false;
      }
      return true;
    }).toList();
  }

  List<({String value, String label})> _receivingOptions(
    List<PurchaseRecord> purchases,
  ) {
    int countFor(String label) => label == 'All'
        ? purchases.length
        : purchases
              .where((purchase) => purchase.receivingStatus.label == label)
              .length;
    return [
      (value: 'All', label: 'All (${purchases.length})'),
      for (final status in PurchaseReceivingStatus.values)
        (
          value: status.label,
          label: '${status.label} (${countFor(status.label)})',
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive) return const SizedBox.shrink();
    return SafeArea(
      bottom: false,
      child: StreamBuilder<List<PurchaseRecord>>(
        stream: _purchasesStream,
        builder: (context, snapshot) {
          final purchases = snapshot.data ?? const <PurchaseRecord>[];
          final visible = _visiblePurchases(purchases);
          return SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 126),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppHeader(
                  onNotifications: () => _message('No new notifications.'),
                  onProfile:
                      widget.onOpenSettings ??
                      () => _message('Admin Settings are unavailable.'),
                ),
                const SizedBox(height: 24),
                AppPageTitle(
                  title: 'Purchases',
                  action: AppPageAction(
                    label: 'New Purchase',
                    icon: Icons.add_rounded,
                    onPressed: _openNewPurchase,
                  ),
                ),
                const SizedBox(height: 20),
                if (snapshot.hasError)
                  _InlineState(
                    icon: Icons.error_outline_rounded,
                    message: 'Purchases could not be loaded.',
                    action: TextButton(
                      onPressed: () => setState(_startPurchasesStream),
                      child: const Text('Retry'),
                    ),
                  )
                else if (!snapshot.hasData)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.inkSoft,
                      ),
                    ),
                  )
                else ...[
                  Row(
                    children: [
                      Expanded(
                        child: AppSearchField(
                          fieldKey: const ValueKey('purchases-search-field'),
                          controller: _searchController,
                          hintText: 'Search reference, supplier, or product',
                          onChanged: (value) => setState(() => _search = value),
                        ),
                      ),
                      const SizedBox(width: 10),
                      AppFilterButton(
                        key: const ValueKey('purchases-filter-button'),
                        tooltip: 'Filter purchases',
                        isActive:
                            _receivingFilter != 'All' ||
                            _paymentFilter != 'All',
                        onPressed: () => showAppFilterSheet(
                          context,
                          title: 'Filter purchases',
                          sections: [
                            AppFilterSection(
                              label: 'Receiving',
                              options: [
                                for (final option in _receivingOptions(
                                  purchases,
                                ))
                                  AppFilterOption(
                                    label: option.label,
                                    selected: option.value == _receivingFilter,
                                    onTap: () => setState(
                                      () => _receivingFilter = option.value,
                                    ),
                                  ),
                              ],
                            ),
                            AppFilterSection(
                              label: 'Payment',
                              options: [
                                for (final option in const [
                                  'All',
                                  'Paid',
                                  'Unpaid',
                                ])
                                  AppFilterOption(
                                    key: ValueKey('purchases-payment-$option'),
                                    label: option,
                                    selected: option == _paymentFilter,
                                    onTap: () =>
                                        setState(() => _paymentFilter = option),
                                  ),
                              ],
                            ),
                          ],
                          onReset: () => setState(() {
                            _receivingFilter = 'All';
                            _paymentFilter = 'All';
                          }),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  if (visible.isEmpty)
                    _InlineState(
                      icon: Icons.receipt_long_outlined,
                      message: purchases.isEmpty
                          ? 'No purchases recorded yet.'
                          : 'No purchases match these filters.',
                    )
                  else
                    Column(
                      children: [
                        for (
                          var index = 0;
                          index < visible.length;
                          index++
                        ) ...[
                          _PurchaseCard(
                            purchase: visible[index],
                            onTap: () => _openDetails(visible[index]),
                          ),
                          if (index != visible.length - 1)
                            const SizedBox(height: 9),
                        ],
                      ],
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PurchaseCard extends StatelessWidget {
  const _PurchaseCard({required this.purchase, required this.onTap});

  final PurchaseRecord purchase;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.ink.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.shopping_bag_rounded,
                      size: 18,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          purchase.purchaseNumber,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.ink,
                            fontSize: AppTextSizes.cardTitle,
                            fontWeight: AppFontWeights.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          purchase.supplierName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.inkSoft,
                            fontSize: AppTextSizes.caption,
                            fontWeight: AppFontWeights.regular,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    formatPeso(purchase.totalPurchaseCost),
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontSize: AppTextSizes.cardTitle,
                      fontWeight: AppFontWeights.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${formatMovementDateTime(purchase.purchaseDate)} · '
                      '${formatSacks(purchase.totalSacks)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.inkSoft,
                        fontSize: AppTextSizes.caption,
                        fontWeight: AppFontWeights.regular,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  PurchaseStatusChip(
                    label: purchase.receivingStatus.label,
                    tone: purchaseReceivingTone(purchase.receivingStatus),
                  ),
                  const SizedBox(width: 4),
                  PurchaseStatusChip(
                    label: purchase.paymentStatus.label,
                    tone: purchasePaymentTone(purchase.paymentStatus),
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
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        Icon(icon, size: 26, color: AppColors.ink),
        const SizedBox(height: 8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.inkSoft,
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.medium,
          ),
        ),
        ?action,
      ],
    ),
  );
}
