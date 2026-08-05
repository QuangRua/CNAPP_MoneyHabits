import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Hiển thị số tiền theo kiểu Việt Nam: 1250000 -> 1.250.000.
class VietnameseMoneyInputFormatter extends TextInputFormatter {
  VietnameseMoneyInputFormatter()
      : _formatter = NumberFormat.decimalPattern('vi_VN');

  final NumberFormat _formatter;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();

    digits = digits.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (digits.length > 15) return oldValue;

    final formatted = _formatter.format(int.parse(digits));
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

double parseVietnameseMoney(String value) {
  final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
  return double.tryParse(digits) ?? 0;
}

String formatVietnameseMoneyInput(num value) {
  return NumberFormat.decimalPattern('vi_VN').format(value);
}
