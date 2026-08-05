import 'package:uuid/uuid.dart';

import '../../core/config/app_constants.dart';
import '../../core/services/database_service.dart';
import '../../models/category_model.dart';

/// Repository CRUD danh mục
class CategoryRepository {
  CategoryRepository(this._db);

  final DatabaseService _db;
  static const _uuid = Uuid();

  Future<List<CategoryModel>> getAll(String userId) async {
    final db = await _db.database;
    final rows = await db.query(
      'categories',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'name ASC',
    );
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<List<CategoryModel>> getByType(
    String userId,
    TransactionType type,
  ) async {
    final db = await _db.database;
    final rows = await db.query(
      'categories',
      where: 'user_id = ? AND type = ?',
      whereArgs: [userId, type.dbValue],
      orderBy: 'name ASC',
    );
    return rows.map(CategoryModel.fromMap).toList();
  }

  Future<CategoryModel?> getById(String id) async {
    final db = await _db.database;
    final rows = await db.query('categories', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return CategoryModel.fromMap(rows.first);
  }

  Future<CategoryModel> create(CategoryModel category) async {
    final db = await _db.database;
    final model = category.copyWith(
      id: category.id.isEmpty ? _uuid.v4() : category.id,
      createdAt: DateTime.now(),
    );
    await db.insert('categories', model.toMap());
    return model;
  }

  Future<CategoryModel> update(CategoryModel category) async {
    final db = await _db.database;
    await db.update(
      'categories',
      category.toMap(),
      where: 'id = ?',
      whereArgs: [category.id],
    );
    return category;
  }

  Future<void> delete(String id) async {
    final db = await _db.database;
    await db.delete('categories', where: 'id = ?', whereArgs: [id]);
  }

  /// Tạo danh mục mặc định khi đăng ký
  Future<void> seedDefaultCategories(String userId) async {
    final existing = await getAll(userId);
    if (existing.isNotEmpty) return;

    final defaults = [
      ('Ăn uống', TransactionType.expense, 'restaurant', '#E53935'),
      ('Di chuyển', TransactionType.expense, 'directions_car', '#1E88E5'),
      ('Mua sắm', TransactionType.expense, 'shopping_bag', '#8E24AA'),
      ('Giải trí', TransactionType.expense, 'movie', '#FB8C00'),
      ('Hóa đơn', TransactionType.expense, 'receipt_long', '#546E7A'),
      ('Sức khỏe', TransactionType.expense, 'local_hospital', '#43A047'),
      ('Lương', TransactionType.income, 'payments', '#2E7D32'),
      ('Thưởng', TransactionType.income, 'card_giftcard', '#00897B'),
      ('Đầu tư', TransactionType.income, 'trending_up', '#3949AB'),
      ('Khác', TransactionType.expense, 'more_horiz', '#757575'),
    ];

    for (final (name, type, icon, color) in defaults) {
      await create(CategoryModel(
        id: _uuid.v4(),
        userId: userId,
        name: name,
        type: type,
        icon: icon,
        color: color,
      ));
    }
  }
}
