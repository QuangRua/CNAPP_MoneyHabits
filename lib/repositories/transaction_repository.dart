import 'package:uuid/uuid.dart';

import '../../core/config/app_constants.dart';
import '../../core/services/database_service.dart';
import '../../core/utils/format_utils.dart';
import '../../models/transaction_model.dart';

/// Repository CRUD giao dịch và thống kê
class TransactionRepository {
  TransactionRepository(this._db);

  final DatabaseService _db;
  static const _uuid = Uuid();

  Future<List<TransactionWithDetails>> getAllWithDetails(String userId) async {
    final db = await _db.database;
    final rows = await db.rawQuery('''
      SELECT t.*, c.name as category_name, c.icon as category_icon,
             c.color as category_color, w.name as wallet_name
      FROM transactions t
      LEFT JOIN categories c ON t.category_id = c.id
      LEFT JOIN wallets w ON t.wallet_id = w.id
      WHERE t.user_id = ?
      ORDER BY t.date DESC
    ''', [userId]);

    return rows.map(_mapWithDetails).toList();
  }

  Future<List<TransactionWithDetails>> search({
    required String userId,
    String? query,
    TransactionType? type,
    String? categoryId,
    String? walletId,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final db = await _db.database;
    final conditions = <String>['t.user_id = ?'];
    final args = <dynamic>[userId];

    if (type != null) {
      conditions.add('t.type = ?');
      args.add(type.dbValue);
    }
    if (categoryId != null) {
      conditions.add('t.category_id = ?');
      args.add(categoryId);
    }
    if (walletId != null) {
      conditions.add('t.wallet_id = ?');
      args.add(walletId);
    }
    if (startDate != null) {
      conditions.add('t.date >= ?');
      args.add(startDate.toIso8601String());
    }
    if (endDate != null) {
      conditions.add('t.date <= ?');
      args.add(endDate.toIso8601String());
    }
    if (query != null && query.isNotEmpty) {
      conditions.add('(t.note LIKE ? OR c.name LIKE ?)');
      args.addAll(['%$query%', '%$query%']);
    }

    final rows = await db.rawQuery('''
      SELECT t.*, c.name as category_name, c.icon as category_icon,
             c.color as category_color, w.name as wallet_name
      FROM transactions t
      LEFT JOIN categories c ON t.category_id = c.id
      LEFT JOIN wallets w ON t.wallet_id = w.id
      WHERE ${conditions.join(' AND ')}
      ORDER BY t.date DESC
    ''', args);

    return rows.map(_mapWithDetails).toList();
  }

  Future<TransactionModel?> getById(String id) async {
    final db = await _db.database;
    final rows =
        await db.query('transactions', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return TransactionModel.fromMap(rows.first);
  }

  Future<TransactionModel> create(TransactionModel transaction) async {
    final db = await _db.database;
    final model = transaction.copyWith(
      id: transaction.id.isEmpty ? _uuid.v4() : transaction.id,
      createdAt: DateTime.now(),
    );

    await db.transaction((txn) async {
      await txn.insert('transactions', model.toMap());
      await _adjustWalletBalance(txn, model, isDelete: false);
    });

    return model;
  }

  Future<TransactionModel> update(
    TransactionModel oldTx,
    TransactionModel newTx,
  ) async {
    final db = await _db.database;

    await db.transaction((txn) async {
      await _adjustWalletBalance(txn, oldTx, isDelete: true);
      await txn.update(
        'transactions',
        newTx.toMap(),
        where: 'id = ?',
        whereArgs: [newTx.id],
      );
      await _adjustWalletBalance(txn, newTx, isDelete: false);
    });

    return newTx;
  }

  Future<void> updateLocation({
    required String transactionId,
    required double latitude,
    required double longitude,
  }) async {
    final db = await _db.database;
    await db.update(
      'transactions',
      {'latitude': latitude, 'longitude': longitude},
      where: 'id = ?',
      whereArgs: [transactionId],
    );
  }

  Future<void> updatePhotoPath({
    required String transactionId,
    required String photoPath,
  }) async {
    final db = await _db.database;
    await db.update(
      'transactions',
      {'photo_path': photoPath},
      where: 'id = ?',
      whereArgs: [transactionId],
    );
  }

  Future<void> delete(TransactionModel transaction) async {
    final db = await _db.database;

    await db.transaction((txn) async {
      await _adjustWalletBalance(txn, transaction, isDelete: true);
      await txn.delete(
        'transactions',
        where: 'id = ?',
        whereArgs: [transaction.id],
      );
    });
  }

  Future<double> getTotalByType({
    required String userId,
    required TransactionType type,
    DateTime? start,
    DateTime? end,
  }) async {
    final db = await _db.database;
    final conditions = <String>['user_id = ?', 'type = ?'];
    final args = <dynamic>[userId, type.dbValue];

    if (start != null) {
      conditions.add('date >= ?');
      args.add(start.toIso8601String());
    }
    if (end != null) {
      conditions.add('date <= ?');
      args.add(end.toIso8601String());
    }

    final result = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) as total FROM transactions WHERE ${conditions.join(' AND ')}',
      args,
    );
    return (result.first['total'] as num).toDouble();
  }

  Future<Map<String, double>> getCategoryBreakdown({
    required String userId,
    required TransactionType type,
    DateTime? start,
    DateTime? end,
  }) async {
    final db = await _db.database;
    final conditions = <String>['t.user_id = ?', 't.type = ?'];
    final args = <dynamic>[userId, type.dbValue];

    if (start != null) {
      conditions.add('t.date >= ?');
      args.add(start.toIso8601String());
    }
    if (end != null) {
      conditions.add('t.date <= ?');
      args.add(end.toIso8601String());
    }

    final rows = await db.rawQuery('''
      SELECT c.name, SUM(t.amount) as total
      FROM transactions t
      JOIN categories c ON t.category_id = c.id
      WHERE ${conditions.join(' AND ')}
      GROUP BY c.id, c.name
      ORDER BY total DESC
    ''', args);

    return {
      for (final row in rows)
        row['name'] as String: (row['total'] as num).toDouble(),
    };
  }

  Future<List<Map<String, dynamic>>> getMonthlyTrend({
    required String userId,
    required int months,
  }) async {
    final db = await _db.database;
    final now = DateTime.now();
    final start = DateTime(now.year, now.month - months + 1, 1);

    final rows = await db.rawQuery('''
      SELECT strftime('%Y-%m', date) as month,
             type,
             SUM(amount) as total
      FROM transactions
      WHERE user_id = ? AND date >= ?
      GROUP BY month, type
      ORDER BY month ASC
    ''', [userId, start.toIso8601String()]);

    return rows;
  }

  Future<double> getSpentForCategoryInMonth({
    required String userId,
    required String categoryId,
    required int month,
    required int year,
  }) async {
    final start = DateTime(year, month, 1);
    final end = FormatUtils.endOfMonth(start);
    final db = await _db.database;
    final result = await db.rawQuery('''
      SELECT COALESCE(SUM(amount), 0) as total FROM transactions
      WHERE user_id = ? AND category_id = ? AND type = ?
        AND date >= ? AND date <= ?
    ''', [
      userId,
      categoryId,
      TransactionType.expense.dbValue,
      start.toIso8601String(),
      end.toIso8601String(),
    ]);
    return (result.first['total'] as num).toDouble();
  }

  TransactionWithDetails _mapWithDetails(Map<String, dynamic> row) {
    return TransactionWithDetails(
      transaction: TransactionModel.fromMap(row),
      categoryName: row['category_name'] as String?,
      categoryIcon: row['category_icon'] as String?,
      categoryColor: row['category_color'] as String?,
      walletName: row['wallet_name'] as String?,
    );
  }

  Future<void> _adjustWalletBalance(
    dynamic txn,
    TransactionModel transaction, {
    required bool isDelete,
  }) async {
    final walletRows = await txn.query(
      'wallets',
      columns: ['balance'],
      where: 'id = ?',
      whereArgs: [transaction.walletId],
      limit: 1,
    );
    if (walletRows.isEmpty) return;

    var balance = (walletRows.first['balance'] as num).toDouble();
    final delta = transaction.type == TransactionType.income
        ? transaction.amount
        : -transaction.amount;

    if (isDelete) {
      balance -= delta;
    } else {
      balance += delta;
    }

    await txn.update(
      'wallets',
      {'balance': balance},
      where: 'id = ?',
      whereArgs: [transaction.walletId],
    );
  }
}
