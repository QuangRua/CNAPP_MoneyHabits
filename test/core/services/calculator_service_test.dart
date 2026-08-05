import 'package:expense_manager/core/services/calculator_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const calculator = CalculatorService();

  test('evaluates supported money operations', () {
    expect(calculator.evaluate(left: 10, operator: '+', right: 5).value, 15);
    expect(calculator.evaluate(left: 10, operator: '-', right: 5).value, 5);
    expect(calculator.evaluate(left: 10, operator: '×', right: 5).value, 50);
    expect(calculator.evaluate(left: 10, operator: '÷', right: 4).value, 2.5);
  });

  test('returns the expression saved with a transaction', () {
    final result = calculator.evaluate(left: 12000, operator: '+', right: 3000);

    expect(result.expression, '12000 + 3000 = 15000');
  });

  test('rejects division by zero', () {
    expect(
      () => calculator.evaluate(left: 10, operator: '÷', right: 0),
      throwsA(isA<FormatException>()),
    );
  });
}
