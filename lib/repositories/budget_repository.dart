import 'package:uuid/uuid.dart';

import '../../core/services/database_service.dart';
import '../../core/services/notification_service.dart';
import '../../models/budget_model.dart';
import 'transaction_repository.dart';

/// Repository CRUD ngân sách
class BudgetRepository {
  BudgetRepository(this._db, this._transactionRepo);

  final DatabaseService _db;
  final TransactionRepository _transactionRepo;
  static const _uuid = Uuid();

  Future<List<BudgetWithSpent>> getAllWithSpent(
    String userId, {
    int? month,
    int? year,
  }) async {
    final now = DateTime.now();
    final m = month ?? now.month;
    final y = year ?? now.year;

    final db = await _db.database;
    final rows = await db.rawQuery('''
      SELECT b.*, c.name as category_name, c.color as category_color
      FROM budgets b
      LEFT JOIN categories c ON b.category_id = c.id
      WHERE b.user_id = ? AND b.month = ? AND b.year = ?
      ORDER BY c.name ASC
    ''', [userId, m, y]);

    final result = <BudgetWithSpent>[];
    for (final row in rows) {
      final budget = BudgetModel.fromMap(row);
      final spent = await _transactionRepo.getSpentForCategoryInMonth(
        userId: userId,
        categoryId: budget.categoryId,
        month: m,
        year: y,
      );

      result.add(BudgetWithSpent(
        budget: budget,
        spent: spent,
        categoryName: row['category_name'] as String?,
        categoryColor: row['category_color'] as String?,
      ));

      await _notifyIfOverBudget(
        categoryName: row['category_name'] as String? ?? 'Danh mục',
        spent: spent,
        budgetAmount: budget.amount,
      );
    }
    return result;
  }

  /// Kiểm tra và gửi cảnh báo khi chi tiêu vượt ngân sách danh mục
  Future<void> checkBudgetAlertForCategory({
    required String userId,
    required String categoryId,
  }) async {
    final now = DateTime.now();
    final db = await _db.database;
    final rows = await db.rawQuery('''
      SELECT b.*, c.name as category_name
      FROM budgets b
      LEFT JOIN categories c ON b.category_id = c.id
      WHERE b.user_id = ? AND b.category_id = ? AND b.month = ? AND b.year = ?
    ''', [userId, categoryId, now.month, now.year]);

    if (rows.isEmpty) return;

    final budget = BudgetModel.fromMap(rows.first);
    final spent = await _transactionRepo.getSpentForCategoryInMonth(
      userId: userId,
      categoryId: categoryId,
      month: now.month,
      year: now.year,
    );

    await _notifyIfOverBudget(
      categoryName: rows.first['category_name'] as String? ?? 'Danh mục',
      spent: spent,
      budgetAmount: budget.amount,
    );
  }

  Future<void> _notifyIfOverBudget({
    required String categoryName,
    required double spent,
    required double budgetAmount,
  }) async {
    if (spent >= budgetAmount) {
      await NotificationService.instance.showBudgetAlert(
        categoryName: categoryName,
        spent: spent,
        budget: budgetAmount,
      );
    }
  }

  Future<BudgetModel> create(BudgetModel budget) async {
    final db = await _db.database;
    final existing = await db.query(
      'budgets',
      where: 'user_id = ? AND category_id = ? AND month = ? AND year = ?',
      whereArgs: [
        budget.userId,
        budget.categoryId,
        budget.month,
        budget.year,
      ],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw StateError('Danh mục này đã có ngân sách trong tháng.');
    }
    final model = budget.copyWith(
      id: budget.id.isEmpty ? _uuid.v4() : budget.id,
      createdAt: DateTime.now(),
    );
    await db.insert('budgets', model.toMap());
    return model;
  }

  Future<BudgetModel> update(BudgetModel budget) async {
    final db = await _db.database;
    await db.update(
      'budgets',
      budget.toMap(),
      where: 'id = ?',
      whereArgs: [budget.id],
    );
    return budget;
  }

  Future<void> delete(String id) async {
    final db = await _db.database;
    await db.delete('budgets', where: 'id = ?', whereArgs: [id]);
  }
}
