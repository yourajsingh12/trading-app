import '../money/money.dart';

/// User-facing number formatting.
///
/// Works directly on integer paise / basis points, so no value ever passes
/// through a `double` on its way to the screen.
abstract final class Fmt {
  /// `₹1,23,456.78` (Indian digit grouping). Pass `symbol: false` to omit ₹.
  static String money(Money m, {bool symbol = true}) {
    final sign = m.isNegative ? '-' : '';
    return '$sign${symbol ? '₹' : ''}${_grouped(m.paise.abs())}';
  }

  /// `+12.35` / `-4.10` / `0.00` — always shows a sign for non-zero values.
  static String signedMoney(Money m, {bool symbol = false}) {
    final sign = m.isPositive ? '+' : (m.isNegative ? '-' : '');
    return '$sign${symbol ? '₹' : ''}${_grouped(m.paise.abs())}';
  }

  /// `+0.51%` / `-1.20%`.
  static String percent(BasisPoints bp, {bool signed = true}) {
    final sign = signed && bp.isPositive ? '+' : (bp.isNegative ? '-' : '');
    final abs = bp.value.abs();
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}%';
  }

  /// Integer with Indian grouping: `1,00,000`.
  static String quantity(int q) {
    final sign = q < 0 ? '-' : '';
    return '$sign${_groupIndian(q.abs().toString())}';
  }

  /// Compact form for headline numbers: `₹12.4L`, `₹1.2Cr`.
  static String compactMoney(Money m) {
    final abs = m.paise.abs() ~/ 100;
    final sign = m.isNegative ? '-' : '';
    if (abs >= 10000000) return '$sign₹${_oneDecimal(abs, 10000000)}Cr';
    if (abs >= 100000) return '$sign₹${_oneDecimal(abs, 100000)}L';
    return money(m);
  }

  static String time(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  static String dateTime(DateTime t) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${t.day} ${months[t.month - 1]} ${t.year}, ${time(t)}';
  }

  static String _oneDecimal(int value, int unit) {
    final tenths = divRound(value * 10, unit);
    return '${tenths ~/ 10}.${tenths % 10}';
  }

  static String _grouped(int absPaise) {
    final rupees = absPaise ~/ 100;
    final paise = (absPaise % 100).toString().padLeft(2, '0');
    return '${_groupIndian(rupees.toString())}.$paise';
  }

  /// Indian grouping: last three digits, then groups of two.
  static String _groupIndian(String digits) {
    if (digits.length <= 3) return digits;
    final last3 = digits.substring(digits.length - 3);
    var rest = digits.substring(0, digits.length - 3);
    final parts = <String>[];
    while (rest.length > 2) {
      parts.insert(0, rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) parts.insert(0, rest);
    return '${parts.join(',')},$last3';
  }
}
