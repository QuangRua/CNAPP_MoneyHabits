class CalculatorResult {
  const CalculatorResult({required this.value, required this.expression});

  final double value;
  final String expression;
}

/// Handles and validates money calculations outside the presentation layer.
class CalculatorService {
  const CalculatorService();

  CalculatorResult evaluate({
    required double left,
    required String operator,
    required double right,
  }) {
    if (!left.isFinite || !right.isFinite) {
      throw const FormatException('Số tiền không hợp lệ.');
    }

    final value = switch (operator) {
      '+' => left + right,
      '-' => left - right,
      '×' => left * right,
      '÷' when right != 0 => left / right,
      '÷' => throw const FormatException('Không thể chia cho 0.'),
      _ => throw const FormatException('Phép tính không được hỗ trợ.'),
    };

    if (!value.isFinite) {
      throw const FormatException('Kết quả vượt quá giới hạn.');
    }

    final normalized = double.parse(value.toStringAsFixed(6));
    return CalculatorResult(
      value: normalized,
      expression:
          '${_formatNumber(left)} $operator ${_formatNumber(right)} = ${_formatNumber(normalized)}',
    );
  }

  String _formatNumber(double value) {
    if (value == value.roundToDouble()) return value.round().toString();
    return value
        .toStringAsFixed(6)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }
}
