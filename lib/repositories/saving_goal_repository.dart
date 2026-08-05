import 'package:uuid/uuid.dart';

import '../../core/services/database_service.dart';
import '../../models/saving_goal_model.dart';

/// Repository CRUD mục tiêu tiết kiệm
class SavingGoalRepository {
  SavingGoalRepository(this._db);

  final DatabaseService _db;
  static const _uuid = Uuid();

  Future<List<SavingGoalModel>> getAll(String userId) async {
    final db = await _db.database;
    final rows = await db.query(
      'saving_goals',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(SavingGoalModel.fromMap).toList();
  }

  Future<SavingGoalModel> create(SavingGoalModel goal) async {
    final db = await _db.database;
    final model = goal.copyWith(
      id: goal.id.isEmpty ? _uuid.v4() : goal.id,
      createdAt: DateTime.now(),
    );
    await db.insert('saving_goals', model.toMap());
    return model;
  }

  Future<SavingGoalModel> update(SavingGoalModel goal) async {
    final db = await _db.database;
    await db.update(
      'saving_goals',
      goal.toMap(),
      where: 'id = ?',
      whereArgs: [goal.id],
    );
    return goal;
  }

  Future<void> addAmount(String id, double amount) async {
    final db = await _db.database;
    final rows =
        await db.query('saving_goals', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return;

    final goal = SavingGoalModel.fromMap(rows.first);
    await update(goal.copyWith(currentAmount: goal.currentAmount + amount));
  }

  Future<void> delete(String id) async {
    final db = await _db.database;
    await db.delete('saving_goals', where: 'id = ?', whereArgs: [id]);
  }
}
