import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';
import '../widgets/app_header.dart';

enum _TxType { sale, purchase }

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  static const _products = [
    'Dinorado',
    'Sinandomeng',
    'Jasmine Rice',
    'Well-Milled Rice',
    'Premium Rice',
  ];

  static const _recent = [
    _RecentTransaction(
      product: 'Dinorado',
      type: _TxType.sale,
      quantityKg: 50,
      amount: '₱2,500',
      when: 'Today, 9:40 AM',
    ),
    _RecentTransaction(
      product: 'Sinandomeng',
      type: _TxType.purchase,
      quantityKg: 100,
      amount: '₱4,800',
      when: 'Today, 8:15 AM',
    ),
    _RecentTransaction(
      product: 'Jasmine Rice',
      type: _TxType.sale,
      quantityKg: 25,
      amount: '₱1,500',
      when: 'Yesterday, 3:20 PM',
    ),
    _RecentTransaction(
      product: 'Well-Milled Rice',
      type: _TxType.purchase,
      quantityKg: 80,
      amount: '₱3,600',
      when: 'Nov 23, 11:05 AM',
    ),
  ];

  final _quantityController = TextEditingController();
  final _priceController = TextEditingController();

  _TxType _type = _TxType.sale;
  String _product = _products.first;

  @override
  void initState() {
    super.initState();
    _quantityController.addListener(_refreshTotal);
    _priceController.addListener(_refreshTotal);
  }

  @override
  void dispose() {
    _quantityController
      ..removeListener(_refreshTotal)
      ..dispose();
    _priceController
      ..removeListener(_refreshTotal)
      ..dispose();
    super.dispose();
  }

  void _refreshTotal() => setState(() {});

  double get _total {
    final quantity = double.tryParse(_quantityController.text) ?? 0;
    final price = double.tryParse(_priceController.text) ?? 0;
    return quantity * price;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _recordTransaction() {
    final quantity = double.tryParse(_quantityController.text) ?? 0;
    final price = double.tryParse(_priceController.text) ?? 0;

    if (quantity <= 0 || price <= 0) {
      _showMessage('Enter a quantity and price to preview a transaction.');
      return;
    }

    _showMessage('Recording transactions is not part of this preview.');
  }

  @override
  Widget build(BuildContext context) {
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
            _TypeSelector(
              type: _type,
              onChanged: (type) => setState(() => _type = type),
            ),
            const SizedBox(height: 18),
            const _SummaryRow(),
            const SizedBox(height: 24),
            _RecordTransactionCard(
              type: _type,
              product: _product,
              products: _products,
              quantityController: _quantityController,
              priceController: _priceController,
              totalLabel: _formatPeso(_total),
              onProductChanged: (product) {
                if (product == null) return;
                setState(() => _product = product);
              },
              onRecord: _recordTransaction,
            ),
            const SizedBox(height: 26),
            _SectionHeader(count: _recent.length),
            const SizedBox(height: 10),
            Column(
              children: [
                for (var i = 0; i < _recent.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _RecentTransactionCard(transaction: _recent[i]),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecentTransaction {
  const _RecentTransaction({
    required this.product,
    required this.type,
    required this.quantityKg,
    required this.amount,
    required this.when,
  });

  final String product;
  final _TxType type;
  final int quantityKg;
  final String amount;
  final String when;

  bool get isSale => type == _TxType.sale;
}

String _formatPeso(double value) {
  final fixed = value.toStringAsFixed(2);
  final parts = fixed.split('.');
  final whole = parts.first;
  final buffer = StringBuffer();

  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(',');
    buffer.write(whole[i]);
  }

  return '₱$buffer.${parts.last}';
}

class _PageTitle extends StatelessWidget {
  const _PageTitle();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'SALES & PURCHASES',
          style: TextStyle(
            color: AppColors.mist.withValues(alpha: 0.9),
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.5,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Transactions',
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
          'Record rice sales and purchases in one place.',
          style: TextStyle(color: AppColors.mist, fontSize: 13, height: 1.4),
        ),
      ],
    );
  }
}

class _TypeSelector extends StatelessWidget {
  const _TypeSelector({required this.type, required this.onChanged});

  final _TxType type;
  final ValueChanged<_TxType> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.10)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TypeTab(
              label: 'Sales',
              icon: Icons.south_west_rounded,
              selected: type == _TxType.sale,
              onTap: () => onChanged(_TxType.sale),
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: _TypeTab(
              label: 'Purchases',
              icon: Icons.north_east_rounded,
              selected: type == _TxType.purchase,
              onTap: () => onChanged(_TxType.purchase),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeTab extends StatelessWidget {
  const _TypeTab({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.navy : AppColors.mist;

    return Material(
      color: selected ? AppColors.accent : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 17, color: color),
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: color,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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
            label: 'TOTAL SALES',
            value: '₱4,000',
            caption: '2 sales',
            icon: Icons.south_west_rounded,
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: _SummaryTile(
            label: 'TOTAL PURCHASES',
            value: '₱8,400',
            caption: '2 purchases',
            icon: Icons.north_east_rounded,
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: _SummaryTile(
            label: 'TRANSACTIONS',
            value: '4',
            caption: 'this week',
            icon: Icons.receipt_long_rounded,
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
    final background = isAccent ? AppColors.surfaceRaised : AppColors.sage;
    final foreground = isAccent ? AppColors.accent : AppColors.navy;
    final labelColor = isAccent
        ? AppColors.mist
        : AppColors.navy.withValues(alpha: 0.72);
    final captionColor = isAccent
        ? AppColors.mist
        : AppColors.navy.withValues(alpha: 0.62);
    final iconColor = isAccent
        ? AppColors.accent
        : AppColors.navy.withValues(alpha: 0.55);

    return Container(
      height: 96,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(18),
        border: isAccent
            ? Border.all(color: AppColors.sage.withValues(alpha: 0.16))
            : null,
        boxShadow: [
          BoxShadow(
            color: (isAccent ? Colors.black : background).withValues(
              alpha: isAccent ? 0.28 : 0.16,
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
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                color: foreground,
                fontSize: 19,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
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
              fontSize: 9,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordTransactionCard extends StatelessWidget {
  const _RecordTransactionCard({
    required this.type,
    required this.product,
    required this.products,
    required this.quantityController,
    required this.priceController,
    required this.totalLabel,
    required this.onProductChanged,
    required this.onRecord,
  });

  final _TxType type;
  final String product;
  final List<String> products;
  final TextEditingController quantityController;
  final TextEditingController priceController;
  final String totalLabel;
  final ValueChanged<String?> onProductChanged;
  final VoidCallback onRecord;

  bool get _isSale => type == _TxType.sale;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.10)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _isSale ? 'Record a Sale' : 'Record a Purchase',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _TypePill(type: type),
            ],
          ),
          const SizedBox(height: 16),
          const _FieldLabel('Rice Product'),
          const SizedBox(height: 7),
          _ProductDropdown(
            product: product,
            products: products,
            onChanged: onProductChanged,
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _FieldLabel('Quantity (kg)'),
                    const SizedBox(height: 7),
                    TextField(
                      controller: quantityController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      textInputAction: TextInputAction.next,
                      style: _fieldTextStyle,
                      cursorColor: AppColors.navy,
                      onTapOutside: (_) => FocusScope.of(context).unfocus(),
                      decoration: _sageFieldDecoration('0'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _FieldLabel('Price / kg'),
                    const SizedBox(height: 7),
                    TextField(
                      controller: priceController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      textInputAction: TextInputAction.done,
                      style: _fieldTextStyle,
                      cursorColor: AppColors.navy,
                      onTapOutside: (_) => FocusScope.of(context).unfocus(),
                      decoration: _sageFieldDecoration('0.00'),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const _FieldLabel('Total Amount'),
          const SizedBox(height: 7),
          _TotalAmountBox(value: totalLabel),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: onRecord,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accent,
              foregroundColor: AppColors.navy,
              minimumSize: const Size.fromHeight(52),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.check_circle_outline_rounded, size: 19),
            label: const Text(
              'Record Transaction',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

const _fieldTextStyle = TextStyle(
  color: AppColors.navy,
  fontSize: 14.5,
  fontWeight: FontWeight.w600,
  letterSpacing: 0.1,
);

InputDecoration _sageFieldDecoration(String hint) {
  final radius = BorderRadius.circular(14);

  OutlineInputBorder border(Color color, double width) {
    return OutlineInputBorder(
      borderRadius: radius,
      borderSide: BorderSide(color: color, width: width),
    );
  }

  return InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(
      color: AppColors.navy.withValues(alpha: 0.5),
      fontSize: 14,
      fontWeight: FontWeight.w500,
    ),
    filled: true,
    fillColor: AppColors.sage,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    border: border(Colors.transparent, 0),
    enabledBorder: border(Colors.transparent, 0),
    focusedBorder: border(AppColors.accentDeep, 2),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: AppColors.sageLight,
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.2,
      ),
    );
  }
}

class _ProductDropdown extends StatelessWidget {
  const _ProductDropdown({
    required this.product,
    required this.products,
    required this.onChanged,
  });

  final String product;
  final List<String> products;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(14),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: product,
          isExpanded: true,
          isDense: true,
          itemHeight: 48,
          borderRadius: BorderRadius.circular(14),
          dropdownColor: AppColors.surfaceRaised,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppColors.navy.withValues(alpha: 0.6),
          ),
          style: const TextStyle(
            color: AppColors.white,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
          selectedItemBuilder: (context) => [
            for (final item in products)
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  item,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _fieldTextStyle,
                ),
              ),
          ],
          items: [
            for (final item in products)
              DropdownMenuItem<String>(value: item, child: Text(item)),
          ],
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _TotalAmountBox extends StatelessWidget {
  const _TotalAmountBox({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.32)),
      ),
      child: Row(
        children: [
          const Icon(Icons.payments_rounded, size: 18, color: AppColors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                maxLines: 1,
                style: const TextStyle(
                  color: AppColors.accent,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Text(
            'PHP',
            style: TextStyle(
              color: AppColors.mist,
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
            ),
          ),
        ],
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
            'Recent Transactions',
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
              '$count ${count == 1 ? 'record' : 'records'}',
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

class _RecentTransactionCard extends StatelessWidget {
  const _RecentTransactionCard({required this.transaction});

  final _RecentTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final isSale = transaction.isSale;
    final accentColor = isSale ? AppColors.sage : AppColors.accent;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.sage.withValues(alpha: 0.10)),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              isSale ? Icons.south_west_rounded : Icons.north_east_rounded,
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
                  transaction.product,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _TypePill(type: transaction.type),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${transaction.quantityKg} kg · ${transaction.when}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.mist,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            transaction.amount,
            style: TextStyle(
              color: isSale ? AppColors.sage : AppColors.accent,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
        ],
      ),
    );
  }
}

class _TypePill extends StatelessWidget {
  const _TypePill({required this.type});

  final _TxType type;

  @override
  Widget build(BuildContext context) {
    final isSale = type == _TxType.sale;
    final color = isSale ? AppColors.sage : AppColors.accent;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Text(
        isSale ? 'Sale' : 'Purchase',
        style: TextStyle(
          color: color,
          fontSize: 8.5,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}
