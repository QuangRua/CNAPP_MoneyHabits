enum FinanceSection { loan, investment }

enum LoanDirection { borrowed, lent }

class FinanceItemModel {
  const FinanceItemModel({
    required this.id,
    required this.userId,
    required this.section,
    required this.name,
    required this.amount,
    required this.currentValue,
    required this.startDate,
    this.interestRate = 0,
    this.interestMethod = 'flat',
    this.paymentFrequency = 'monthly',
    this.direction,
    this.dueDate,
    this.note,
    this.createdAt,
  });

  final String id;
  final String userId;
  final FinanceSection section;
  final String name;
  final double amount;
  final double currentValue;
  final double interestRate;
  final String interestMethod;
  final String paymentFrequency;
  final LoanDirection? direction;
  final DateTime startDate;
  final DateTime? dueDate;
  final String? note;
  final DateTime? createdAt;

  double get projectedValue {
    if (section == FinanceSection.investment) return currentValue;
    final end = dueDate ?? startDate;
    final months =
        ((end.year - startDate.year) * 12 + end.month - startDate.month)
            .clamp(1, 1200);
    final periods = switch (paymentFrequency) {
      'quarterly' => (months / 3).ceil(),
      'yearly' => (months / 12).ceil(),
      _ => months,
    };
    if (interestMethod == 'compound') {
      return amount * _pow(1 + interestRate / 100, periods);
    }
    if (interestMethod == 'declining') {
      return amount + (amount * interestRate / 100 * (periods + 1) / 2);
    }
    return amount + (amount * interestRate / 100 * periods);
  }

  double _pow(double base, int exponent) {
    var result = 1.0;
    for (var i = 0; i < exponent; i++) {
      result *= base;
    }
    return result;
  }

  double get profit => currentValue - amount;

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'section': section.name,
        'name': name,
        'amount': amount,
        'current_value': currentValue,
        'interest_rate': interestRate,
        'interest_method': interestMethod,
        'payment_frequency': paymentFrequency,
        'direction': direction?.name,
        'start_date': startDate.toIso8601String(),
        'due_date': dueDate?.toIso8601String(),
        'note': note,
        'created_at': createdAt?.toIso8601String(),
      };

  factory FinanceItemModel.fromMap(Map<String, dynamic> map) =>
      FinanceItemModel(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        section: FinanceSection.values.firstWhere(
          (item) => item.name == map['section'],
          orElse: () => FinanceSection.loan,
        ),
        name: map['name'] as String,
        amount: (map['amount'] as num).toDouble(),
        currentValue: (map['current_value'] as num).toDouble(),
        interestRate: (map['interest_rate'] as num? ?? 0).toDouble(),
        interestMethod: map['interest_method'] as String? ?? 'flat',
        paymentFrequency: map['payment_frequency'] as String? ?? 'monthly',
        direction: map['direction'] == null
            ? null
            : LoanDirection.values.firstWhere(
                (item) => item.name == map['direction'],
                orElse: () => LoanDirection.borrowed,
              ),
        startDate: DateTime.parse(map['start_date'] as String),
        dueDate: map['due_date'] == null
            ? null
            : DateTime.parse(map['due_date'] as String),
        note: map['note'] as String?,
        createdAt: map['created_at'] == null
            ? null
            : DateTime.parse(map['created_at'] as String),
      );
}
