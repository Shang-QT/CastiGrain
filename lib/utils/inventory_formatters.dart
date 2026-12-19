// Formatting helpers shared by the inventory screens.
//
// Kept dependency-free so the app does not need an internationalization
// package for a handful of inventory labels.

String formatNumber(num value, {int maxDecimals = 2}) {
  if (!value.isFinite) return '0';
  final fixed = value.toStringAsFixed(maxDecimals);
  var trimmed = fixed;
  if (trimmed.contains('.')) {
    trimmed = trimmed.replaceFirst(RegExp(r'0+$'), '');
    trimmed = trimmed.replaceFirst(RegExp(r'\.$'), '');
  }
  if (trimmed == '-0') trimmed = '0';

  final negative = trimmed.startsWith('-');
  final unsigned = negative ? trimmed.substring(1) : trimmed;
  final parts = unsigned.split('.');
  final whole = parts.first;
  final buffer = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(',');
    buffer.write(whole[i]);
  }
  final grouped = parts.length > 1 ? '$buffer.${parts[1]}' : buffer.toString();
  return negative ? '-$grouped' : grouped;
}

String formatKilograms(num value) => '${formatNumber(value)} kg';

String formatSacks(num value) {
  final rounded = value.roundToDouble();
  if ((value - rounded).abs() < 0.000001) {
    return '${formatNumber(rounded)} ${rounded == 1 ? 'sack' : 'sacks'}';
  }
  return '${formatNumber(value)} sacks';
}

String formatPeso(num value) {
  final fixed = value.toStringAsFixed(2);
  final negative = fixed.startsWith('-');
  final unsigned = negative ? fixed.substring(1) : fixed;
  final parts = unsigned.split('.');
  final whole = parts.first;
  final buffer = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(',');
    buffer.write(whole[i]);
  }
  final result = '₱$buffer.${parts[1]}';
  return negative ? '-$result' : result;
}

String formatPesoPerKg(num value) => '${formatPeso(value)}/kg';

const List<String> _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String formatMovementDate(DateTime value) {
  final local = value.toLocal();
  return '${_months[local.month - 1]} ${local.day}, ${local.year}';
}

String formatMovementDateTime(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour < 12 ? 'AM' : 'PM';
  return '${formatMovementDate(value)} · $hour:$minute $period';
}
