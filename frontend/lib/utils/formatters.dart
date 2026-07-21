import 'package:intl/intl.dart';

/// Indian rupee formatting (₹1,84,000 style lakh/crore grouping).
final _inrFormat = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

String formatInr(num amount) => _inrFormat.format(amount);

final _dayMonth = DateFormat('d MMMM');
String formatDayMonth(DateTime date) => _dayMonth.format(date);

final _dayMonthYear = DateFormat('d MMM y');
String formatFullDate(DateTime date) => _dayMonthYear.format(date);
