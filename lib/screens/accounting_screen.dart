import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/app_header.dart';

class AccountingScreen extends StatelessWidget {
  const AccountingScreen({super.key});

  static const _receivables = [
    _LedgerEntry(
      title: 'Sari-Sari Store · Marilao',
      reference: 'Invoice #1042',
      due: 'Due Nov 26',
      amount: '₱12,500',
      isReceivable: true,
    ),
    _LedgerEntry(
      title: 'Rice Dealer · Bocaue',
      reference: 'Invoice #1038',
      due: 'Due Nov 30',
      amount: '₱28,000',
      isReceivable: true,
    ),
  ];

  static const _payables = [
    _LedgerEntry(
      title: 'Rice Mill · Bulacan',
      reference: 'PO #221',
      due: 'Due Nov 28',
      amount: '₱45,000',
      isReceivable: false,
    ),
    _LedgerEntry(
      title: 'Logistics · Valenzuela',
      reference: 'PO #219',
      due: 'Due Nov 25',
      amount: '₱6,800',
      isReceivable: false,
    ),
  ];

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
            const SizedBox(height: 24),
            const _PageTitle(),
            const SizedBox(height: 20),
            const _SummaryRow(),
            const SizedBox(height: 24),
            const _SectionHeader(title: 'Receivables', count: 2),
            const SizedBox(height: 10),
            const _LedgerCard(entries: _receivables),
            const SizedBox(height: 24),
            const _SectionHeader(title: 'Payables', count: 2),
            const SizedBox(height: 10),
            const _LedgerCard(entries: _payables),
            const SizedBox(height: 24),
            _RecordEntryButton(
              onPressed: () => _showMessage(
                context,
                'Recording entries is not part of this preview.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LedgerEntry {
  const _LedgerEntry({
    required this.title,
    required this.reference,
    required this.due,
    required this.amount,
    required this.isReceivable,
  });

  final String title;
  final String reference;
  final String due;
  final String amount;
  final bool isReceivable;
}

class _PageTitle extends StatelessWidget {
  const _PageTitle();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'FINANCIALS',
          style: TextStyle(
            color: AppColors.inkSoft.withValues(alpha: 0.9),
            fontSize: AppTextSizes.caption,
            fontWeight: AppFontWeights.medium,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Accounting',
          style: TextStyle(
            color: AppColors.ink,
            fontSize: AppTextSizes.screenTitle,
            fontWeight: AppFontWeights.bold,
            letterSpacing: -0.5,
            height: 1.15,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Monitor cash flow and outstanding balances.',
          style: TextStyle(
            color: AppColors.inkSoft,
            fontSize: AppTextSizes.body,
            fontWeight: AppFontWeights.medium,
            height: 1.4,
          ),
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
            label: 'REVENUE',
            value: '₱186,400',
            caption: 'this month',
            icon: Icons.trending_up_rounded,
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: _SummaryTile(
            label: 'EXPENSES',
            value: '₱122,150',
            caption: 'this month',
            icon: Icons.trending_down_rounded,
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: _SummaryTile(
            label: 'BALANCE',
            value: '₱64,250',
            caption: 'available cash',
            icon: Icons.account_balance_wallet_rounded,
            isAccent: true,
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
    required this.caption,
    required this.icon,
    this.isAccent = false,
  });

  final String label;
  final String value;
  final String caption;
  final IconData icon;
  final bool isAccent;

  @override
  Widget build(BuildContext context) {
    final background = isAccent ? AppColors.accent : AppColors.surface;
    final foreground = isAccent ? AppColors.accentInk : AppColors.ink;
    final labelColor = isAccent
        ? AppColors.accentInk.withValues(alpha: 0.8)
        : AppColors.inkSoft;
    final captionColor = isAccent
        ? AppColors.accentInk.withValues(alpha: 0.7)
        : AppColors.inkSoft;

    return Container(
      height: 96,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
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
                    fontSize: AppTextSizes.caption,
                    fontWeight: AppFontWeights.medium,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              Icon(icon, size: 16, color: AppColors.ink),
            ],
          ),
          const Spacer(),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: foreground,
                fontSize: AppTextSizes.cardTitle,
                fontWeight: AppFontWeights.bold,
                letterSpacing: -0.4,
                height: 1,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: captionColor,
              fontSize: AppTextSizes.caption,
              fontWeight: AppFontWeights.medium,
            ),
          ),
        ],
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
              color: AppColors.ink,
              fontSize: AppTextSizes.sectionHeader,
              fontWeight: AppFontWeights.semiBold,
              letterSpacing: -0.1,
            ),
          ),
        ),
        Container(
          height: 22,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: AppColors.taupeSoft,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Center(
            child: Text(
              '$count open',
              style: const TextStyle(
                color: AppColors.inkSoft,
                fontSize: AppTextSizes.caption,
                fontWeight: AppFontWeights.medium,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LedgerCard extends StatelessWidget {
  const _LedgerCard({required this.entries});

  final List<_LedgerEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          for (var i = 0; i < entries.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                thickness: 1,
                indent: 64,
                endIndent: 16,
                color: AppColors.taupe,
              ),
            _LedgerRow(entry: entries[i]),
          ],
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({required this.entry});

  final _LedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final accentColor = entry.isReceivable
        ? AppColors.success
        : AppColors.accentInk;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.ink.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              entry.isReceivable
                  ? Icons.call_received_rounded
                  : Icons.call_made_rounded,
              size: 18,
              color: AppColors.ink,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: AppTextSizes.body,
                    fontWeight: AppFontWeights.semiBold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${entry.reference} · ${entry.due}',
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
            entry.amount,
            style: TextStyle(
              color: accentColor,
              fontSize: AppTextSizes.cardTitle,
              fontWeight: AppFontWeights.bold,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordEntryButton extends StatelessWidget {
  const _RecordEntryButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accent,
        foregroundColor: AppColors.ink,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      icon: const Icon(Icons.add_rounded, size: 20),
      label: const Text(
        'Record Entry',
        style: TextStyle(
          fontSize: AppTextSizes.body,
          fontWeight: AppFontWeights.semiBold,
          letterSpacing: 0.1,
        ),
      ),
    );
  }
}
