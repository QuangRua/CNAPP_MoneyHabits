import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../config/app_constants.dart';

/// Dịch vụ SQLite - quản lý kết nối và schema database
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  Database? _database;

  Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, AppConstants.dbName);

    return openDatabase(
      path,
      version: AppConstants.dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE users (
        id TEXT PRIMARY KEY,
        email TEXT UNIQUE NOT NULL,
        password_hash TEXT NOT NULL,
        full_name TEXT NOT NULL,
        avatar_path TEXT,
        phone TEXT,
        created_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE wallets (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        balance REAL NOT NULL DEFAULT 0,
        icon TEXT,
        color TEXT,
        currency_code TEXT NOT NULL DEFAULT 'VND',
        is_default INTEGER NOT NULL DEFAULT 0,
        created_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        icon TEXT,
        color TEXT,
        created_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        wallet_id TEXT NOT NULL,
        category_id TEXT NOT NULL,
        amount REAL NOT NULL,
        type TEXT NOT NULL,
        date TEXT NOT NULL,
        note TEXT,
        photo_path TEXT,
        calculation_expression TEXT,
        latitude REAL,
        longitude REAL,
        created_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
        FOREIGN KEY (wallet_id) REFERENCES wallets(id) ON DELETE CASCADE,
        FOREIGN KEY (category_id) REFERENCES categories(id)
      )
    ''');

    await db.execute('''
      CREATE TABLE budgets (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        category_id TEXT NOT NULL,
        amount REAL NOT NULL,
        month INTEGER NOT NULL,
        year INTEGER NOT NULL,
        created_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
        FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE saving_goals (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        target_amount REAL NOT NULL,
        current_amount REAL NOT NULL DEFAULT 0,
        deadline TEXT,
        icon TEXT,
        color TEXT,
        created_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');

    await _createWalletTransfersTable(db);
    await _createFinanceItemsTable(db);

    // Indexes cho truy vấn nhanh
    await db.execute(
        'CREATE INDEX idx_transactions_user_date ON transactions(user_id, date)');
    await db.execute(
        'CREATE INDEX idx_transactions_category ON transactions(category_id)');
    await db.execute('CREATE INDEX idx_wallets_user ON wallets(user_id)');
    await db.execute('CREATE INDEX idx_categories_user ON categories(user_id)');
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Migration cho các phiên bản sau
    if (oldVersion < 2) {
      await db.execute('ALTER TABLE transactions ADD COLUMN photo_path TEXT');
    }
    if (oldVersion < 3) {
      await _createWalletTransfersTable(db);
    }
    if (oldVersion < 4) {
      await db.execute(
        'ALTER TABLE transactions ADD COLUMN calculation_expression TEXT',
      );
    }
    if (oldVersion < 5) {
      await _createFinanceItemsTable(db);
    }
    if (oldVersion < 6) {
      await db.execute(
        "ALTER TABLE wallets ADD COLUMN currency_code TEXT NOT NULL DEFAULT 'VND'",
      );
      await db.execute(
        "ALTER TABLE finance_items ADD COLUMN interest_method TEXT NOT NULL DEFAULT 'flat'",
      );
      await db.execute(
        "ALTER TABLE finance_items ADD COLUMN payment_frequency TEXT NOT NULL DEFAULT 'monthly'",
      );
    }
    if (oldVersion < 7) {
      await db.execute('ALTER TABLE transactions ADD COLUMN latitude REAL');
      await db.execute('ALTER TABLE transactions ADD COLUMN longitude REAL');
    }
  }

  Future<void> _createWalletTransfersTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS wallet_transfers (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        from_wallet_id TEXT NOT NULL,
        to_wallet_id TEXT NOT NULL,
        amount REAL NOT NULL,
        date TEXT NOT NULL,
        note TEXT,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
        FOREIGN KEY (from_wallet_id) REFERENCES wallets(id),
        FOREIGN KEY (to_wallet_id) REFERENCES wallets(id)
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_wallet_transfers_user_date '
      'ON wallet_transfers(user_id, date)',
    );
  }

  Future<void> _createFinanceItemsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS finance_items (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        section TEXT NOT NULL,
        name TEXT NOT NULL,
        amount REAL NOT NULL,
        current_value REAL NOT NULL,
        interest_rate REAL NOT NULL DEFAULT 0,
        interest_method TEXT NOT NULL DEFAULT 'flat',
        payment_frequency TEXT NOT NULL DEFAULT 'monthly',
        direction TEXT,
        start_date TEXT NOT NULL,
        due_date TEXT,
        note TEXT,
        created_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_finance_items_user_section '
      'ON finance_items(user_id, section)',
    );
  }

  /// Đóng kết nối database
  Future<void> close() async {
    await _database?.close();
    _database = null;
  }

  /// Xóa toàn bộ dữ liệu (dùng khi restore)
  Future<void> clearAllData() async {
    final db = await database;
    await db.delete('wallet_transfers');
    await db.delete('transactions');
    await db.delete('budgets');
    await db.delete('saving_goals');
    await db.delete('finance_items');
    await db.delete('categories');
    await db.delete('wallets');
    await db.delete('users');
  }
}
