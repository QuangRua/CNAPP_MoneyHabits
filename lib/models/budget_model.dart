/// Model ngân sách theo danh mục
class BudgetModel {
  const BudgetModel({
    required this.id,
    required this.userId,
    required this.categoryId,
    required this.amount,
    required this.month,
    required this.year,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String categoryId;
  final double amount;
  final int month;
  final int year;
  final DateTime? createdAt;

  BudgetModel copyWith({
    String? id,
    String? userId,
    String? categoryId,
    double? amount,
    int? month,
    int? year,
    DateTime? createdAt,
  }) {
    return BudgetModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      categoryId: categoryId ?? this.categoryId,
      amount: amount ?? this.amount,
      month: month ?? this.month,
      year: year ?? this.year,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'category_id': categoryId,
        'amount': amount,
        'month': month,
        'year': year,
        'created_at': createdAt?.toIso8601String(),
      };

  factory BudgetModel.fromMap(Map<String, dynamic> map) => BudgetModel(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        categoryId: map['category_id'] as String,
        amount: (map['amount'] as num).toDouble(),
        month: map['month'] as int,
        year: map['year'] as int,
        createdAt: map['created_at'] != null
            ? DateTime.parse(map['created_at'] as String)
            : null,
      );
}

/// Ngân sách kèm tên danh mục và số đã chi
class BudgetWithSpent {
  const BudgetWithSpent({
    required this.budget,
    required this.spent,
    this.categoryName,
    this.categoryColor,
  });

  final BudgetModel budget;
  final double spent;
  final String? categoryName;
  final String? categoryColor;

  double get remaining => budget.amount - spent;
  double get progress => budget.amount > 0 ? (spent / budget.amount).clamp(0, 1) : 0;
}
