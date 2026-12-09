import 'package:flutter/material.dart';

import '../services/customer_order_repository.dart';
import '../services/firestore_customer_order_repository.dart';
import '../services/firestore_sales_repository.dart';
import '../services/inventory_repository.dart';
import '../services/sales_repository.dart';
import '../widgets/app_header.dart';
import '../widgets/app_list_controls.dart';
import '../widgets/customer_orders_section.dart';
import 'sales_history_screen.dart';

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({
    super.key,
    required this.inventoryRepository,
    required this.isActive,
    this.salesRepository,
    this.customerOrderRepository,
    this.onOpenSettings,
  });

  final InventoryRepository inventoryRepository;
  final SalesRepository? salesRepository;
  final CustomerOrderRepository? customerOrderRepository;
  final bool isActive;
  final VoidCallback? onOpenSettings;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  late final SalesRepository _salesRepository =
      widget.salesRepository ?? FirestoreSalesRepository();
  late final CustomerOrderRepository _customerOrderRepository =
      widget.customerOrderRepository ?? FirestoreCustomerOrderRepository();

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openSalesHistory() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => SalesHistoryScreen(salesRepository: _salesRepository),
      ),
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
              onProfile:
                  widget.onOpenSettings ??
                  () => _showMessage('Profile settings are unavailable.'),
            ),
            const SizedBox(height: 24),
            AppPageTitle(
              title: 'Sales',
              action: AppPageAction(
                label: 'Sales History',
                icon: Icons.history_rounded,
                onPressed: _openSalesHistory,
              ),
            ),
            const SizedBox(height: 20),
            CustomerOrdersSection(repository: _customerOrderRepository),
          ],
        ),
      ),
    );
  }
}
