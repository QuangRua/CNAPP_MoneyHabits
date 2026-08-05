import 'package:uuid/uuid.dart';

import '../../core/services/database_service.dart';
import '../../models/wallet_model.dart';
import '../../models/wallet_transfer_model.dart';

/// Repository CRUD ví tiền
class WalletRepository {
  WalletRepository(this._db);

  final DatabaseService _db;
  static const _uuid = Uuid();

  Future<List<WalletModel>> getAll(String userId) async {
    final db = await _db.database;
    final rows = await db.query(
      'wallets',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'is_default DESC, name ASC',
    );
    return rows.map(WalletModel.fromMap).toList();
  }

  Future<WalletModel?> getById(String id) async {
    final db = await _db.database;
    final rows = await db.query('wallets', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    return WalletModel.fromMap(rows.first);
  }

  Future<WalletModel?> getDefault(String userId) async {
    final db = await _db.database;
    final rows = await db.query(
      'wallets',
      where: 'user_id = ? AND is_default = 1',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return WalletModel.fromMap(rows.first);
  }

  Future<double> getTotalBalance(String userId) async {
    final wallets = await getAll(userId);
    return wallets.fold<double>(0, (sum, w) => sum + w.balance);
  }

  Future<WalletModel> create(WalletModel wallet) async {
    final db = await _db.database;

    if (wallet.isDefault) {
      await db.update(
        'wallets',
        {'is_default': 0},
        where: 'user_id = ?',
        whereArgs: [wallet.userId],
      );
    }

    final model = wallet.copyWith(
      id: wallet.id.isEmpty ? _uuid.v4() : wallet.id,
      createdAt: DateTime.now(),
    );
    await db.insert('wallets', model.toMap());
    return model;
  }

  Future<WalletModel> update(WalletModel wallet) async {
    final db = await _db.database;

    if (wallet.isDefault) {
      await db.update(
        'wallets',
        {'is_default': 0},
        where: 'user_id = ?',
        whereArgs: [wallet.userId],
      );
    }

    await db.update(
      'wallets',
      wallet.toMap(),
      where: 'id = ?',
      whereArgs: [wallet.id],
    );
    return wallet;
  }

  Future<void> updateBalance(String walletId, double newBalance) async {
    final db = await _db.database;
    await db.update(
      'wallets',
      {'balance': newBalance},
      where: 'id = ?',
      whereArgs: [walletId],
    );
  }

  Future<void> transfer({
    required String userId,
    required String fromWalletId,
    required String toWalletId,
    required double amount,
    String? note,
  }) async {
    if (fromWalletId == toWalletId) {
      throw ArgumentError('Hai tài khoản phải khác nhau.');
    }
    if (amount <= 0) throw ArgumentError('Số tiền phải lớn hơn 0.');

    final db = await _db.database;
    await db.transaction((txn) async {
      final sourceRows = await txn.query(
        'wallets',
        where: 'id = ? AND user_id = ?',
        whereArgs: [fromWalletId, userId],
        limit: 1,
      );
      final targetRows = await txn.query(
        'wallets',
        where: 'id = ? AND user_id = ?',
        whereArgs: [toWalletId, userId],
        limit: 1,
      );
      if (sourceRows.isEmpty || targetRows.isEmpty) {
        throw StateError('Không tìm thấy tài khoản.');
      }

      final sourceBalance = (sourceRows.first['balance'] as num).toDouble();
      final targetBalance = (targetRows.first['balance'] as num).toDouble();
      if (sourceBalance < amount) {
        throw StateError('Số dư tài khoản nguồn không đủ.');
      }

      await txn.update('wallets', {'balance': sourceBalance - amount},
          where: 'id = ?', whereArgs: [fromWalletId]);
      await txn.update('wallets', {'balance': targetBalance + amount},
          where: 'id = ?', whereArgs: [toWalletId]);
      await txn.insert(
        'wallet_transfers',
        WalletTransferModel(
          id: _uuid.v4(),
          userId: userId,
          fromWalletId: fromWalletId,
          toWalletId: toWalletId,
          amount: amount,
          date: DateTime.now(),
          note: note,
        ).toMap(),
      );
    });
  }

  Future<List<WalletTransferModel>> getTransfers(String userId) async {
    final db = await _db.database;
    final rows = await db.rawQuery('''
      SELECT wt.*, source.name AS from_wallet_name,
             target.name AS to_wallet_name
      FROM wallet_transfers wt
      LEFT JOIN wallets source ON source.id = wt.from_wallet_id
      LEFT JOIN wallets target ON target.id = wt.to_wallet_id
      WHERE wt.user_id = ?
      ORDER BY wt.date DESC
    ''', [userId]);
    return rows.map(WalletTransferModel.fromMap).toList();
  }

  Future<void> delete(String id) async {
    final db = await _db.database;
    await db.delete('wallets', where: 'id = ?', whereArgs: [id]);
  }

  /// Tạo ví mặc định khi đăng ký
  Future<void> seedDefaultWallet(String userId) async {
    final existing = await getAll(userId);
    if (existing.isNotEmpty) return;

    await create(WalletModel(
      id: _uuid.v4(),
      userId: userId,
      name: 'Ví chính',
      balance: 0,
      icon: 'account_balance_wallet',
      color: '#6750A4',
      isDefault: true,
    ));
  }
}
