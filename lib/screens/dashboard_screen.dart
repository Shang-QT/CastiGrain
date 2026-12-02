import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/app_header.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key, this.onOpenInventory});

  /// Optional hook used by [MainShell] to switch to the Inventory tab.
  final VoidCallback? onOpenInventory;

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 126),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppHeader(
              onNotifications: () => _showMessage(
                context,
                'Notifications are not part of this preview.',
              ),
              onProfile: () => _showMessage(
                context,
                'Profile settings are not part of this preview.',
              ),
            ),
            const SizedBox(height: 28),
            const _Greeting(),
            const SizedBox(height: 24),
            const _StatsGrid(),
            const SizedBox(height: 28),
            _SectionHeader(
              title: 'Recent Transactions',
              onAction: () => _showMessage(
                context,
                'Transaction history is not part of this preview.',
              ),
            ),
            const SizedBox(height: 10),
            const _TransactionsCard(),
            const SizedBox(height: 26),
            _SectionHeader(
              title: 'Low Stock Alert',
              onAction: () {
                final openInventory = onOpenInventory;
                if (openInventory != null) {
                  openInventory();
                } else {
                  _showMessage(
                    context,
                    'The full inventory list is not part of this preview.',
                  );
                }
              },
            ),
            const SizedBox(height: 10),
            const _LowStockCard(),
          ],
        ),
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'TUESDAY, 24 NOVEMBER',
          style: TextStyle(
            color: AppColors.mist.withValues(alpha: 0.9),
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 7),
        const Text(
          'Good Day, Admin!',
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
          "Here's your store at a glance.",
          style: TextStyle(color: AppColors.mist, fontSize: 13, height: 1.4),
        ),
      ],
    );
  }
}

enum _StatTone { sage, gold, alert }

class _StatsGrid extends StatelessWidget {
  const _StatsGrid();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: const [
            Expanded(
              child: _StatCard(
                label: 'Total products',
                value: '18',
                caption: 'rice varieties',
                icon: Icons.inventory_2_rounded,
                tone: _StatTone.sage,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Total stock',
                value: '1,284',
                caption: 'sacks on hand',
                icon: Icons.warehouse_rounded,
                tone: _StatTone.sage,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: const [
            Expanded(
              child: _StatCard(
                label: "Today's sales",
                value: '₱48,250',
                caption: '12.4% vs yesterday',
                icon: Icons.payments_rounded,
                tone: _StatTone.gold,
                showTrend: true,
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Low stock items',
                value: '6',
                caption: 'need restocking',
                icon: Icons.warning_amber_rounded,
                tone: _StatTone.alert,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.caption,
    required this.icon,
    required this.tone,
    this.showTrend = false,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final _StatTone tone;
  final bool showTrend;

  @override
  Widget build(BuildContext context) {
    final isAlert = tone == _StatTone.alert;

    final background = switch (tone) {
      _StatTone.sage => AppColors.sage,
      _StatTone.gold => AppColors.accent,
      _StatTone.alert => AppColors.surfaceRaised,
    };
    final foreground = isAlert ? AppColors.accent : AppColors.navy;
    final labelColor = isAlert
        ? AppColors.mist
        : AppColors.navy.withValues(alpha: 0.72);
    final captionColor = isAlert
        ? AppColors.mist
        : AppColors.navy.withValues(alpha: 0.68);
    final iconBackground = isAlert
        ? AppColors.accent.withValues(alpha: 0.12)
        : AppColors.navy.withValues(alpha: 0.08);
    final iconColor = isAlert ? AppColors.accent : AppColors.navy;

    return Container(
      height: 112,
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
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
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
            ],
          ),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            style: TextStyle(
              color: foreground,
              fontSize: 24.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.9,
              height: 1,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              if (showTrend) ...[
                Icon(
                  Icons.trending_up_rounded,
                  size: 13,
                  color: AppColors.navy.withValues(alpha: 0.65),
                ),
                const SizedBox(width: 3),
              ],
              Expanded(
                child: Text(
                  caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: captionColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.onAction});

  final String title;
  final VoidCallback onAction;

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
        TextButton(
          onPressed: onAction,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.accent,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            minimumSize: const Size(0, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'View all',
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 1),
              const Icon(Icons.chevron_right_rounded, size: 15),
            ],
          ),
        ),
      ],
    );
  }
}

class _Transaction {
  const _Transaction({
    required this.product,
    required this.type,
    required this.time,
    required this.sacks,
    required this.amount,
    required this.isSale,
  });

  final String product;
  final String type;
  final String time;
  final int sacks;
  final String amount;
  final bool isSale;
}

class _TransactionsCard extends StatelessWidget {
  const _TransactionsCard();

  static const _transactions = [
    _Transaction(
      product: 'Jasmine Rice · 25 kg',
      type: 'Sale',
      time: 'Today, 10:24 AM',
      sacks: 20,
      amount: '+₱24,000',
      isSale: true,
    ),
    _Transaction(
      product: 'Dinorado Rice · 50 kg',
      type: 'Purchase',
      time: 'Today, 8:05 AM',
      sacks: 50,
      amount: '−₱92,500',
      isSale: false,
    ),
    _Transaction(
      product: 'Sinandomeng · 25 kg',
      type: 'Sale',
      time: 'Yesterday, 4:30 PM',
      sacks: 15,
      amount: '+₱16,500',
      isSale: true,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.10)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < _transactions.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 64,
                endIndent: 16,
                color: AppColors.sage.withValues(alpha: 0.07),
              ),
            _TransactionRow(transaction: _transactions[i]),
          ],
        ],
      ),
    );
  }
}

class _TransactionRow extends StatelessWidget {
  const _TransactionRow({required this.transaction});

  final _Transaction transaction;

  @override
  Widget build(BuildContext context) {
    final t = transaction;
    final accentColor = t.isSale ? AppColors.sage : AppColors.accent;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              t.isSale ? Icons.south_west_rounded : Icons.north_east_rounded,
              size: 18,
              color: accentColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t.product,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${t.type} · ${t.time} · ${t.sacks} sacks',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.mist, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            t.amount,
            style: TextStyle(
              color: t.isSale ? AppColors.sage : AppColors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _LowStockItem {
  const _LowStockItem({
    required this.product,
    required this.stock,
    required this.reorderPoint,
  });

  final String product;
  final int stock;
  final int reorderPoint;
}

class _LowStockCard extends StatelessWidget {
  const _LowStockCard();

  static const _items = [
    _LowStockItem(product: 'Jasmine Rice · 25 kg', stock: 8, reorderPoint: 20),
    _LowStockItem(product: 'Sinandomeng · 50 kg', stock: 12, reorderPoint: 25),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.10)),
      ),
      child: Column(
        children: [
          for (var i = 0; i < _items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 64,
                endIndent: 16,
                color: AppColors.sage.withValues(alpha: 0.07),
              ),
            _LowStockRow(item: _items[i]),
          ],
        ],
      ),
    );
  }
}

class _LowStockRow extends StatelessWidget {
  const _LowStockRow({required this.item});

  final _LowStockItem item;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.sage.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.rice_bowl_rounded,
              size: 19,
              color: AppColors.sage,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.product,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${item.stock} sacks left · reorder at ${item.reorderPoint}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.mist, fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.accent.withValues(alpha: 0.28),
              ),
            ),
            child: const Text(
              'LOW',
              style: TextStyle(
                color: AppColors.accent,
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
