import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite/sqflite.dart';

import '../config/app_constants.dart';
import 'database_service.dart';

/// Dịch vụ sao lưu và khôi phục database
class BackupService {
  BackupService._();
  static final BackupService instance = BackupService._();

  /// Xuất toàn bộ dữ liệu ra JSON
  Future<File> createBackup() async {
    final db = await DatabaseService.instance.database;
    final backup = <String, dynamic>{};

    for (final table in [
      'users',
      'wallets',
      'categories',
      'transactions',
      'budgets',
      'saving_goals',
    ]) {
      backup[table] = await db.query(table);
    }

    backup['exported_at'] = DateTime.now().toIso8601String();
    backup['app'] = AppConstants.appName;

    final dir = await getApplicationDocumentsDirectory();
    final file = File(
      '${dir.path}/backup_${DateTime.now().millisecondsSinceEpoch}.json',
    );
    await file.writeAsString(jsonEncode(backup));
    return file;
  }

  /// Khôi phục từ file JSON backup
  Future<void> restoreFromFile(File file) async {
    final content = await file.readAsString();
    final backup = jsonDecode(content) as Map<String, dynamic>;
    final db = await DatabaseService.instance.database;

    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('budgets');
      await txn.delete('saving_goals');
      await txn.delete('categories');
      await txn.delete('wallets');
      await txn.delete('users');

      for (final table in [
        'users',
        'wallets',
        'categories',
        'transactions',
        'budgets',
        'saving_goals',
      ]) {
        final rows = backup[table] as List<dynamic>? ?? [];
        for (final row in rows) {
          await txn.insert(
            table,
            Map<String, dynamic>.from(row as Map),
            conflictAlgorithm: ConflictAlgorithm.replace,
          );
        }
      }
    });
  }

  Future<void> shareBackup(File file) async {
    await Share.shareXFiles([XFile(file.path)]);
  }
}
