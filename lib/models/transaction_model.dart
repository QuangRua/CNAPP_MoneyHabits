import '../core/config/app_constants.dart';

/// Model giao dịch thu/chi
class TransactionModel {
  const TransactionModel({
    required this.id,
    required this.userId,
    required this.walletId,
    required this.categoryId,
    required this.amount,
    required this.type,
    required this.date,
    this.note,
    this.photoPath,
    this.calculationExpression,
    this.latitude,
    this.longitude,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String walletId;
  final String categoryId;
  final double amount;
  final TransactionType type;
  final DateTime date;
  final String? note;
  final String? photoPath;
  final String? calculationExpression;
  final double? latitude;
  final double? longitude;
  final DateTime? createdAt;

  TransactionModel copyWith({
    String? id,
    String? userId,
    String? walletId,
    String? categoryId,
    double? amount,
    TransactionType? type,
    DateTime? date,
    String? note,
    String? photoPath,
    String? calculationExpression,
    double? latitude,
    double? longitude,
    DateTime? createdAt,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      walletId: walletId ?? this.walletId,
      categoryId: categoryId ?? this.categoryId,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      date: date ?? this.date,
      note: note ?? this.note,
      photoPath: photoPath ?? this.photoPath,
      calculationExpression:
          calculationExpression ?? this.calculationExpression,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'wallet_id': walletId,
        'category_id': categoryId,
        'amount': amount,
        'type': type.dbValue,
        'date': date.toIso8601String(),
        'note': note,
        'photo_path': photoPath,
        'calculation_expression': calculationExpression,
        'latitude': latitude,
        'longitude': longitude,
        'created_at': createdAt?.toIso8601String(),
      };

  factory TransactionModel.fromMap(Map<String, dynamic> map) =>
      TransactionModel(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        walletId: map['wallet_id'] as String,
        categoryId: map['category_id'] as String,
        amount: (map['amount'] as num).toDouble(),
        type: TransactionType.values.firstWhere(
          (e) => e.dbValue == map['type'],
          orElse: () => TransactionType.expense,
        ),
        date: DateTime.parse(map['date'] as String),
        note: map['note'] as String?,
        photoPath: map['photo_path'] as String?,
        calculationExpression: map['calculation_expression'] as String?,
        latitude: (map['latitude'] as num?)?.toDouble(),
        longitude: (map['longitude'] as num?)?.toDouble(),
        createdAt: map['created_at'] != null
            ? DateTime.parse(map['created_at'] as String)
            : null,
      );
}

/// Giao dịch kèm thông tin danh mục và ví (dùng hiển thị)
class TransactionWithDetails {
  const TransactionWithDetails({
    required this.transaction,
    this.categoryName,
    this.categoryIcon,
    this.categoryColor,
    this.walletName,
  });

  final TransactionModel transaction;
  final String? categoryName;
  final String? categoryIcon;
  final String? categoryColor;
  final String? walletName;
}
