/// Model ví tiền
class WalletModel {
  const WalletModel({
    required this.id,
    required this.userId,
    required this.name,
    required this.balance,
    this.icon = 'account_balance_wallet',
    this.color = '#6750A4',
    this.currencyCode = 'VND',
    this.isDefault = false,
    this.createdAt,
  });

  final String id;
  final String userId;
  final String name;
  final double balance;
  final String icon;
  final String color;
  final String currencyCode;
  final bool isDefault;
  final DateTime? createdAt;

  WalletModel copyWith({
    String? id,
    String? userId,
    String? name,
    double? balance,
    String? icon,
    String? color,
    String? currencyCode,
    bool? isDefault,
    DateTime? createdAt,
  }) {
    return WalletModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      balance: balance ?? this.balance,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      currencyCode: currencyCode ?? this.currencyCode,
      isDefault: isDefault ?? this.isDefault,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'name': name,
        'balance': balance,
        'icon': icon,
        'color': color,
        'currency_code': currencyCode,
        'is_default': isDefault ? 1 : 0,
        'created_at': createdAt?.toIso8601String(),
      };

  factory WalletModel.fromMap(Map<String, dynamic> map) => WalletModel(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        name: map['name'] as String,
        balance: (map['balance'] as num).toDouble(),
        icon: map['icon'] as String? ?? 'account_balance_wallet',
        color: map['color'] as String? ?? '#6750A4',
        currencyCode: map['currency_code'] as String? ?? 'VND',
        isDefault: (map['is_default'] as int? ?? 0) == 1,
        createdAt: map['created_at'] != null
            ? DateTime.parse(map['created_at'] as String)
            : null,
      );
}
