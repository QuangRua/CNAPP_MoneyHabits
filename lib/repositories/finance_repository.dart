import 'package:uuid/uuid.dart';

import '../core/services/database_service.dart';
import '../models/finance_item_model.dart';

class FinanceRepository {
  FinanceRepository(this._db);

  final DatabaseService _db;
  static const _uuid = Uuid();

  Future<List<FinanceItemModel>> getAll(String userId) async {
    final db = await _db.database;
    final rows = await db.query(
      'finance_items',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map(FinanceItemModel.fromMap).toList();
  }

  Future<FinanceItemModel> save(FinanceItemModel item) async {
    if (!item.amount.isFinite || item.amount <= 0) {
      throw const FormatException('Số tiền phải lớn hơn 0.');
    }
    final db = await _db.database;
    final existing = await db.query(
      'finance_items',
      columns: ['id'],
      where: 'id = ?',
      whereArgs: [item.id],
      limit: 1,
    );
    final model = FinanceItemModel(
      id: item.id.isEmpty ? _uuid.v4() : item.id,
      userId: item.userId,
      section: item.section,
      name: item.name.trim(),
      amount: item.amount,
      currentValue: item.currentValue,
      interestRate: item.interestRate,
      interestMethod: item.interestMethod,
      paymentFrequency: item.paymentFrequency,
      direction: item.direction,
      startDate: item.startDate,
      dueDate: item.dueDate,
      note: item.note,
      createdAt: item.createdAt ?? DateTime.now(),
    );
    if (existing.isEmpty) {
      await db.insert('finance_items', model.toMap());
    } else {
      await db.update('finance_items', model.toMap(),
          where: 'id = ?', whereArgs: [model.id]);
    }
    return model;
  }

  Future<void> delete(String id) async {
    final db = await _db.database;
    await db.delete('finance_items', where: 'id = ?', whereArgs: [id]);
  }
}
