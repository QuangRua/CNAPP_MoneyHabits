import '../core/config/app_constants.dart';

/// Model danh mục thu/chi
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.type,
    this.icon = 'category',
    this.color = '#6750A4',
    this.createdAt,
  });

  final String id;
  final String userId;
  final String name;
  final TransactionType type;
  final String icon;
  final String color;
  final DateTime? createdAt;

  CategoryModel copyWith({
    String? id,
    String? userId,
    String? name,
    TransactionType? type,
    String? icon,
    String? color,
    DateTime? createdAt,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      type: type ?? this.type,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'name': name,
        'type': type.dbValue,
        'icon': icon,
        'color': color,
        'created_at': createdAt?.toIso8601String(),
      };

  factory CategoryModel.fromMap(Map<String, dynamic> map) => CategoryModel(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        name: map['name'] as String,
        type: TransactionType.values.firstWhere(
          (e) => e.dbValue == map['type'],
          orElse: () => TransactionType.expense,
        ),
        icon: map['icon'] as String? ?? 'category',
        color: map['color'] as String? ?? '#6750A4',
        createdAt: map['created_at'] != null
            ? DateTime.parse(map['created_at'] as String)
            : null,
      );
}
