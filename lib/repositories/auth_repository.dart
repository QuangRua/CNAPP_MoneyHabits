import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/config/app_constants.dart';
import '../../core/services/database_service.dart';
import '../../core/utils/auth_utils.dart';
import '../../models/category_model.dart';
import '../../models/user_model.dart';
import '../../models/wallet_model.dart';

/// Repository xử lý xác thực người dùng
class AuthRepository {
  AuthRepository(this._db);

  final DatabaseService _db;
  static const _uuid = Uuid();

  Future<UserModel?> getCurrentUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getString(AppConstants.keyLoggedInUserId);
    if (userId == null) return null;
    return getUserById(userId);
  }

  Future<UserModel?> getUserById(String id) async {
    final db = await _db.database;
    final rows = await db.query('users', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return UserModel.fromMap(rows.first);
  }

  Future<UserModel?> getUserByEmail(String email) async {
    final db = await _db.database;
    final rows =
        await db.query('users', where: 'email = ?', whereArgs: [email]);
    if (rows.isEmpty) return null;
    return UserModel.fromMap(rows.first);
  }

  Future<UserModel> register({
    required String email,
    required String password,
    required String fullName,
  }) async {
    final existing = await getUserByEmail(email);
    if (existing != null) {
      throw Exception('Email đã được sử dụng');
    }

    final user = UserModel(
      id: _uuid.v4(),
      email: email.trim().toLowerCase(),
      passwordHash: AuthUtils.hashPassword(password),
      fullName: fullName.trim(),
      createdAt: DateTime.now(),
    );

    final db = await _db.database;
    await db.transaction((txn) async {
      await txn.insert('users', user.toMap());
      await _seedDefaultData(txn, user.id);
    });
    
    await _setLoggedInUser(user.id);
    return user;
  }

  Future<void> _seedDefaultData(dynamic txn, String userId) async {
    // 1. Tạo ví mặc định
    final defaultWallet = WalletModel(
      id: _uuid.v4(),
      userId: userId,
      name: 'Tiền mặt',
      balance: 0,
      icon: 'account_balance_wallet',
      color: '#4CAF50',
      isDefault: true,
      createdAt: DateTime.now(),
    );
    await txn.insert('wallets', defaultWallet.toMap());

    // 2. Tạo các danh mục mặc định
    final defaultCategories = [
      CategoryModel(id: _uuid.v4(), userId: userId, name: 'Ăn uống', type: TransactionType.expense, icon: 'restaurant', color: '#FF9800'),
      CategoryModel(id: _uuid.v4(), userId: userId, name: 'Di chuyển', type: TransactionType.expense, icon: 'directions_car', color: '#2196F3'),
      CategoryModel(id: _uuid.v4(), userId: userId, name: 'Mua sắm', type: TransactionType.expense, icon: 'shopping_cart', color: '#E91E63'),
      CategoryModel(id: _uuid.v4(), userId: userId, name: 'Giải trí', type: TransactionType.expense, icon: 'movie', color: '#9C27B0'),
      CategoryModel(id: _uuid.v4(), userId: userId, name: 'Hóa đơn', type: TransactionType.expense, icon: 'receipt', color: '#F44336'),
      CategoryModel(id: _uuid.v4(), userId: userId, name: 'Lương', type: TransactionType.income, icon: 'attach_money', color: '#4CAF50'),
      CategoryModel(id: _uuid.v4(), userId: userId, name: 'Thưởng', type: TransactionType.income, icon: 'card_giftcard', color: '#8BC34A'),
    ];

    for (var cat in defaultCategories) {
      await txn.insert('categories', cat.toMap());
    }
  }

  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final user = await getUserByEmail(email.trim().toLowerCase());
    if (user == null || !AuthUtils.verifyPassword(password, user.passwordHash)) {
      throw Exception('Email hoặc mật khẩu không đúng');
    }
    await _setLoggedInUser(user.id);
    return user;
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.keyLoggedInUserId);
  }

  Future<void> resetPassword({
    required String email,
    required String newPassword,
  }) async {
    final user = await getUserByEmail(email.trim().toLowerCase());
    if (user == null) {
      throw Exception('Không tìm thấy tài khoản với email này');
    }

    final db = await _db.database;
    await db.update(
      'users',
      {'password_hash': AuthUtils.hashPassword(newPassword)},
      where: 'id = ?',
      whereArgs: [user.id],
    );
  }

  Future<UserModel> updateProfile(UserModel user) async {
    final db = await _db.database;
    await db.update(
      'users',
      user.toMap(),
      where: 'id = ?',
      whereArgs: [user.id],
    );
    return user;
  }

  Future<bool> isOnboardingDone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(AppConstants.keyOnboardingDone) ?? false;
  }

  Future<void> setOnboardingDone() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(AppConstants.keyOnboardingDone, true);
  }

  Future<void> _setLoggedInUser(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.keyLoggedInUserId, userId);
  }
}
