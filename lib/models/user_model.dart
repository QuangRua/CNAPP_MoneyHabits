/// Model người dùng
class UserModel {
  const UserModel({
    required this.id,
    required this.email,
    required this.passwordHash,
    required this.fullName,
    this.avatarPath,
    this.phone,
    this.createdAt,
  });

  final String id;
  final String email;
  final String passwordHash;
  final String fullName;
  final String? avatarPath;
  final String? phone;
  final DateTime? createdAt;

  UserModel copyWith({
    String? id,
    String? email,
    String? passwordHash,
    String? fullName,
    String? avatarPath,
    String? phone,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      email: email ?? this.email,
      passwordHash: passwordHash ?? this.passwordHash,
      fullName: fullName ?? this.fullName,
      avatarPath: avatarPath ?? this.avatarPath,
      phone: phone ?? this.phone,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'email': email,
        'password_hash': passwordHash,
        'full_name': fullName,
        'avatar_path': avatarPath,
        'phone': phone,
        'created_at': createdAt?.toIso8601String(),
      };

  factory UserModel.fromMap(Map<String, dynamic> map) => UserModel(
        id: map['id'] as String,
        email: map['email'] as String,
        passwordHash: map['password_hash'] as String,
        fullName: map['full_name'] as String,
        avatarPath: map['avatar_path'] as String?,
        phone: map['phone'] as String?,
        createdAt: map['created_at'] != null
            ? DateTime.parse(map['created_at'] as String)
            : null,
      );
}
