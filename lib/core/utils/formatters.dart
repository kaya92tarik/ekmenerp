import 'package:intl/intl.dart';

class Formatters {
  static final NumberFormat _currencyFormat = NumberFormat('#,##0.00', 'tr_TR');
  static final NumberFormat _unitPriceFormat = NumberFormat('#,##0.000', 'tr_TR');
  static final NumberFormat _weightFormat = NumberFormat('#,##0.0', 'tr_TR');
  static final NumberFormat _preciseWeightFormat = NumberFormat('#,##0.000', 'tr_TR');
  static final NumberFormat _intFormat = NumberFormat('#,##0', 'tr_TR');
  static final DateFormat _dateFormat = DateFormat('dd.MM.yyyy');
  static final DateFormat _dateTimeFormat = DateFormat('dd.MM.yyyy HH:mm');

  static String formatKg(double value) {
    if (value == 0) return '0 kg';
    if (value.abs() < 1.0 || (value * 100).truncateToDouble() != (value * 100)) {
      return '${_preciseWeightFormat.format(value)} kg';
    }
    return '${_weightFormat.format(value)} kg';
  }

  static String formatRecipeAmount(double value) {
    if (value == 0) return '0,000 kg';
    if (value.abs() < 1.0 || (value * 100).truncateToDouble() != (value * 100)) {
      return '${_preciseWeightFormat.format(value)} kg';
    }
    return '${NumberFormat('#,##0.00', 'tr_TR').format(value)} kg';
  }

  static String formatPercent(double value) {
    if (value == 0) return '%0';
    if (value < 0.01) return '%${value.toStringAsFixed(3)}';
    if (value < 0.1) return '%${value.toStringAsFixed(2)}';
    return '%${value.toStringAsFixed(1)}';
  }

  static String formatTon(double value) => '${_weightFormat.format(value / 1000)} ton';
  static String formatCurrency(double value, {String symbol = 'USD'}) {
    return '${_currencyFormat.format(value)} $symbol';
  }
  static String formatUnitPrice(double value, {String symbol = 'USD'}) {
    return '${_unitPriceFormat.format(value)} $symbol';
  }
  static String formatNumber(double value) => _currencyFormat.format(value);
  static String formatNumber3(double value) => _unitPriceFormat.format(value);
  static String formatInt(int value) => _intFormat.format(value);
  static String formatDate(DateTime? date) => date != null ? _dateFormat.format(date) : '-';
  static String formatDateTime(DateTime? date) => date != null ? _dateTimeFormat.format(date) : '-';
  static String formatTime(DateTime dt) =>
      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';

  /// Hem virgül (,) hem de nokta (.) girişlerini güvenli şekilde sayıya dönüştürür
  static double parseDouble(dynamic value, [double defaultValue = 0.0]) {
    if (value == null) return defaultValue;
    if (value is num) return value.toDouble();
    final clean = value.toString().replaceAll(',', '.').trim();
    return double.tryParse(clean) ?? defaultValue;
  }
}
