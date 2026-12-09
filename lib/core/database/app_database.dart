import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../models/models.dart';

class LocalSqliteDatabase {
  static final LocalSqliteDatabase instance = LocalSqliteDatabase._();
  LocalSqliteDatabase._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    final dbFolder = await getDatabasesPath();
    final path = p.join(dbFolder, 'ho_kinh_doanh_dynamic_v2.db');
    _db = await openDatabase(
      path,
      version: 1,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onOpen: (db) async {
        try {
          await db.execute("ALTER TABLE store_settings ADD COLUMN theme_mode TEXT DEFAULT 'system'");
        } catch (_) {}
        try {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS users (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              full_name TEXT NOT NULL,
              phone TEXT NOT NULL UNIQUE,
              email TEXT NOT NULL UNIQUE,
              password_hash TEXT NOT NULL,
              store_name TEXT NOT NULL,
              recovery_channel TEXT DEFAULT 'sms',
              created_at TEXT NOT NULL
            )
          ''');
        } catch (_) {}
        try {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS auth_session (
              id INTEGER PRIMARY KEY CHECK (id = 1),
              user_id INTEGER,
              logged_in_at TEXT,
              FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE SET NULL
            )
          ''');
        } catch (_) {}
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            full_name TEXT NOT NULL,
            phone TEXT NOT NULL UNIQUE,
            email TEXT NOT NULL UNIQUE,
            password_hash TEXT NOT NULL,
            store_name TEXT NOT NULL,
            recovery_channel TEXT DEFAULT 'sms',
            created_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE auth_session (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            user_id INTEGER,
            logged_in_at TEXT,
            FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE SET NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE store_settings (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            store_name TEXT NOT NULL,
            store_subtitle TEXT NOT NULL,
            bank_name TEXT,
            bank_account TEXT,
            bank_holder TEXT,
            theme_mode TEXT DEFAULT 'system'
          )
        ''');

        await db.execute('''
          CREATE TABLE categories (
            id INTEGER PRIMARY KEY,
            parent_id INTEGER,
            name TEXT NOT NULL,
            icon TEXT NOT NULL,
            materialized_path TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE suppliers (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL,
            phone TEXT,
            address TEXT,
            payable_debt INTEGER NOT NULL DEFAULT 0,
            category_ids_json TEXT NOT NULL DEFAULT '[]'
          )
        ''');

        await db.execute('''
          CREATE TABLE products (
            id INTEGER PRIMARY KEY,
            sku TEXT NOT NULL,
            name TEXT NOT NULL,
            category_id INTEGER NOT NULL,
            primary_supplier_id INTEGER,
            supplier_ids_json TEXT NOT NULL DEFAULT '[]',
            base_unit TEXT NOT NULL,
            stock_qty REAL NOT NULL DEFAULT 0,
            min_stock REAL NOT NULL DEFAULT 5,
            cost_price INTEGER NOT NULL DEFAULT 0,
            retail_price INTEGER NOT NULL DEFAULT 0,
            pack_unit_name TEXT,
            pack_rate REAL NOT NULL DEFAULT 1,
            pack_price INTEGER NOT NULL DEFAULT 0,
            track_shell INTEGER NOT NULL DEFAULT 0,
            spec_note TEXT,
            image_path TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE households (
            id INTEGER PRIMARY KEY,
            name TEXT NOT NULL,
            head_name TEXT NOT NULL,
            phone TEXT,
            address TEXT,
            credit_limit INTEGER NOT NULL DEFAULT 20000000,
            current_debt INTEGER NOT NULL DEFAULT 0,
            container_owed INTEGER NOT NULL DEFAULT 0,
            members_json TEXT NOT NULL DEFAULT '[]'
          )
        ''');

        await db.execute('''
          CREATE TABLE debt_ledgers (
            id INTEGER PRIMARY KEY,
            household_id INTEGER NOT NULL,
            date_str TEXT NOT NULL,
            actor_name TEXT NOT NULL,
            description TEXT NOT NULL,
            change_amount INTEGER NOT NULL,
            balance_after INTEGER NOT NULL,
            FOREIGN KEY (household_id) REFERENCES households (id) ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE TABLE orders (
            id INTEGER PRIMARY KEY,
            date_str TEXT NOT NULL,
            order_type TEXT NOT NULL,
            category_root_id INTEGER NOT NULL,
            total_amount INTEGER NOT NULL,
            cogs INTEGER NOT NULL,
            paid_amount INTEGER NOT NULL,
            debt_amount INTEGER NOT NULL,
            description TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE cash_transactions (
            id INTEGER PRIMARY KEY,
            date_str TEXT NOT NULL,
            flow TEXT NOT NULL,
            category TEXT NOT NULL,
            method TEXT NOT NULL,
            amount INTEGER NOT NULL,
            note TEXT NOT NULL
          )
        ''');
      },
    );
    return _db!;
  }

  Future<StoreConfig> loadStoreConfig() async {
    final db = await database;
    final rows = await db.query('store_settings', where: 'id = 1');
    if (rows.isEmpty) return const StoreConfig();
    return StoreConfig.fromMap(rows.first);
  }

  Future<void> saveStoreConfig(StoreConfig config) async {
    final db = await database;
    await db.insert(
      'store_settings',
      {'id': 1, ...config.toMap()},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<CategoryNode>> loadCategories() async {
    final db = await database;
    final rows = await db.query('categories', orderBy: 'id ASC');
    return rows.map(CategoryNode.fromMap).toList();
  }

  Future<void> upsertCategory(CategoryNode cat) async {
    final db = await database;
    await db.insert('categories', cat.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteCategorySubtree(List<int> subtreeIds) async {
    if (subtreeIds.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(subtreeIds.length, '?').join(',');
    await db.transaction((txn) async {
      await txn.delete('categories', where: 'id IN ($placeholders)', whereArgs: subtreeIds);
      await txn.delete('products', where: 'category_id IN ($placeholders)', whereArgs: subtreeIds);
    });
  }

  Future<List<SupplierModel>> loadSuppliers() async {
    final db = await database;
    final rows = await db.query('suppliers', orderBy: 'id ASC');
    return rows.map(SupplierModel.fromMap).toList();
  }

  Future<void> upsertSupplier(SupplierModel sup) async {
    final db = await database;
    await db.insert('suppliers', sup.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteSupplier(int id) async {
    final db = await database;
    await db.delete('suppliers', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<ProductModel>> loadProducts() async {
    final db = await database;
    final rows = await db.query('products', orderBy: 'id DESC');
    return rows.map(ProductModel.fromMap).toList();
  }

  Future<void> upsertProduct(ProductModel prod) async {
    final db = await database;
    await db.insert('products', prod.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteProduct(int id) async {
    final db = await database;
    await db.delete('products', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<HouseholdModel>> loadHouseholds() async {
    final db = await database;
    final hhRows = await db.query('households', orderBy: 'id DESC');
    final ledgerRows = await db.query('debt_ledgers', orderBy: 'id DESC');
    final allLedgers = ledgerRows.map(DebtLedgerEntry.fromMap).toList();

    return hhRows.map((row) {
      final hhId = row['id'] as int;
      final hhLedgers = allLedgers.where((l) => l.householdId == hhId).toList();
      return HouseholdModel.fromMap(row, ledger: hhLedgers);
    }).toList();
  }

  Future<void> upsertHousehold(HouseholdModel hh) async {
    final db = await database;
    await db.insert('households', hh.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> insertDebtLedger(DebtLedgerEntry entry) async {
    final db = await database;
    await db.insert('debt_ledgers', entry.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteHousehold(int id) async {
    final db = await database;
    await db.delete('households', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<OrderRecordModel>> loadOrders() async {
    final db = await database;
    final rows = await db.query('orders', orderBy: 'date_str DESC, id DESC');
    return rows.map(OrderRecordModel.fromMap).toList();
  }

  Future<void> insertOrder(OrderRecordModel order) async {
    final db = await database;
    await db.insert('orders', order.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<CashTxModel>> loadCashTransactions() async {
    final db = await database;
    final rows = await db.query('cash_transactions', orderBy: 'date_str DESC, id DESC');
    return rows.map(CashTxModel.fromMap).toList();
  }

  Future<void> insertCashTransaction(CashTxModel tx) async {
    final db = await database;
    await db.insert('cash_transactions', tx.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('cash_transactions');
      await txn.delete('orders');
      await txn.delete('debt_ledgers');
      await txn.delete('households');
      await txn.delete('products');
      await txn.delete('suppliers');
      await txn.delete('categories');
    });
  }

  // ==================== AUTHENTICATION & USERS ====================

  Future<UserModel?> registerUser(UserModel user) async {
    final db = await database;
    final cleanPhone = user.phone.trim();
    final cleanEmail = user.email.trim().toLowerCase();

    // Check if phone or email already exists
    final existing = await db.query(
      'users',
      where: 'phone = ? OR LOWER(email) = ?',
      whereArgs: [cleanPhone, cleanEmail],
    );
    if (existing.isNotEmpty) {
      return null;
    }

    final id = await db.insert('users', {
      'full_name': user.fullName.trim(),
      'phone': cleanPhone,
      'email': cleanEmail,
      'password_hash': user.passwordHash,
      'store_name': user.storeName.trim(),
      'recovery_channel': user.recoveryChannel,
      'created_at': user.createdAt,
    });

    final createdUser = user.copyWith(id: id);
    await saveAuthSession(id);
    return createdUser;
  }

  /// Đồng bộ/cập nhật user từ Backend vào SQLite nội bộ mà không lỗi Foreign Key khi đăng nhập lại
  Future<UserModel> upsertUser(UserModel user, {String? token}) async {
    final db = await database;
    final cleanPhone = user.phone.trim();
    final cleanEmail = user.email.trim().toLowerCase();

    final existing = await db.query(
      'users',
      where: 'phone = ? OR LOWER(email) = ?',
      whereArgs: [cleanPhone, cleanEmail],
      limit: 1,
    );

    int localId;
    if (existing.isNotEmpty) {
      localId = existing.first['id'] as int;
      await db.update(
        'users',
        {
          'full_name': user.fullName.trim(),
          'phone': cleanPhone,
          'email': cleanEmail,
          if (user.passwordHash.isNotEmpty) 'password_hash': user.passwordHash,
          'store_name': user.storeName.trim(),
          'recovery_channel': user.recoveryChannel,
        },
        where: 'id = ?',
        whereArgs: [localId],
      );
    } else {
      localId = await db.insert('users', {
        'full_name': user.fullName.trim(),
        'phone': cleanPhone,
        'email': cleanEmail,
        'password_hash': user.passwordHash,
        'store_name': user.storeName.trim(),
        'recovery_channel': user.recoveryChannel,
        'created_at': user.createdAt.isNotEmpty ? user.createdAt : DateTime.now().toIso8601String(),
      });
    }

    await saveAuthSession(localId, token: token);
    return user.copyWith(id: localId);
  }

  Future<UserModel?> findUserByIdentifier(String identifier) async {
    final db = await database;
    final clean = identifier.trim().toLowerCase();
    final rows = await db.query(
      'users',
      where: 'phone = ? OR LOWER(email) = ?',
      whereArgs: [clean, clean],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return UserModel.fromMap(rows.first);
  }

  Future<UserModel?> loginUser(String identifier, String passwordHash) async {
    final db = await database;
    final clean = identifier.trim().toLowerCase();
    final rows = await db.query(
      'users',
      where: '(phone = ? OR LOWER(email) = ?) AND password_hash = ?',
      whereArgs: [clean, clean, passwordHash],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final user = UserModel.fromMap(rows.first);
    await saveAuthSession(user.id);
    return user;
  }

  Future<UserModel?> getActiveSessionUser() async {
    final db = await database;
    final sessions = await db.query('auth_session', where: 'id = 1', limit: 1);
    if (sessions.isEmpty || sessions.first['user_id'] == null) {
      return null;
    }
    final userId = sessions.first['user_id'] as int;
    final users = await db.query('users', where: 'id = ?', whereArgs: [userId], limit: 1);
    if (users.isEmpty) return null;
    return UserModel.fromMap(users.first);
  }

  Future<void> saveAuthSession(int userId, {String? token}) async {
    final db = await database;
    try {
      await db.execute('ALTER TABLE auth_session ADD COLUMN token TEXT');
    } catch (_) {}
    await db.insert('auth_session', {
      'id': 1,
      'user_id': userId,
      'logged_in_at': DateTime.now().toIso8601String(),
      'token': token,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getAuthToken() async {
    final db = await database;
    try {
      final rows = await db.query('auth_session', where: 'id = 1', limit: 1);
      if (rows.isNotEmpty) {
        return rows.first['token'] as String?;
      }
    } catch (_) {}
    return null;
  }

  Future<void> clearAuthSession() async {
    final db = await database;
    try {
      await db.execute('ALTER TABLE auth_session ADD COLUMN token TEXT');
    } catch (_) {}
    await db.insert('auth_session', {
      'id': 1,
      'user_id': null,
      'logged_in_at': null,
      'token': null,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> updatePasswordByIdentifier(String identifier, String newPasswordHash) async {
    final db = await database;
    final clean = identifier.trim().toLowerCase();
    final count = await db.update(
      'users',
      {'password_hash': newPasswordHash},
      where: 'phone = ? OR LOWER(email) = ?',
      whereArgs: [clean, clean],
    );
    return count > 0;
  }

  Future<List<UserModel>> getAllUsers() async {
    final db = await database;
    final rows = await db.query('users', orderBy: 'id ASC');
    return rows.map(UserModel.fromMap).toList();
  }
}
