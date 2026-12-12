import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

/// Zero-polling, event-driven SQLite WAL store for Paisa Lite.
/// All reactive UI streams listen to [changes] rather than running timers.
class DatabaseService {
  DatabaseService({Database? testDb}) : _db = testDb;

  Database? _db;
  final StreamController<String> _changesController =
      StreamController<String>.broadcast();

  Stream<String> get changes => _changesController.stream;

  void notifyChange(String tableScope) {
    if (!_changesController.isClosed) {
      _changesController.add(tableScope);
    }
  }

  Future<Database> get db async {
    if (_db != null) return _db!;
    final dir = await getApplicationDocumentsDirectory();
    final String dbPath = p.join(dir.path, 'paisa_lite.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onConfigure: (database) async {
        await database.execute('PRAGMA journal_mode = WAL;');
        await database.execute('PRAGMA synchronous = NORMAL;');
        await database.execute('PRAGMA foreign_keys = ON;');
      },
      onCreate: (database, version) async => createSchema(database),
    );
    return _db!;
  }

  static Future<void> createSchema(Database database) async {
    await database.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        currency_code TEXT NOT NULL DEFAULT 'INR',
        is_current INTEGER NOT NULL DEFAULT 0
      );
    ''');

    await database.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        bank_name TEXT NOT NULL DEFAULT '',
        account_type TEXT NOT NULL,
        currency_code TEXT NOT NULL DEFAULT 'INR',
        initial_balance REAL NOT NULL DEFAULT 0,
        is_default INTEGER NOT NULL DEFAULT 0,
        is_excluded INTEGER NOT NULL DEFAULT 0,
        sort_order INTEGER NOT NULL DEFAULT 0,
        card_last4 TEXT,
        credit_limit REAL,
        billing_cycle_day INTEGER,
        due_day INTEGER,
        color_value INTEGER NOT NULL DEFAULT 4278218268,
        icon_code INTEGER NOT NULL DEFAULT 58979
      );
    ''');

    await database.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        category_type TEXT NOT NULL DEFAULT 'expense',
        parent_id INTEGER,
        icon_code INTEGER NOT NULL DEFAULT 57515,
        color_value INTEGER NOT NULL DEFAULT 4280391411,
        is_default INTEGER NOT NULL DEFAULT 0
      );
    ''');

    await database.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        amount REAL NOT NULL,
        currency_code TEXT NOT NULL DEFAULT 'INR',
        fx_rate_to_base REAL NOT NULL DEFAULT 1.0,
        transaction_type TEXT NOT NULL,
        timestamp_ms INTEGER NOT NULL,
        account_id INTEGER NOT NULL,
        to_account_id INTEGER,
        category_id INTEGER,
        budget_id INTEGER,
        goal_id INTEGER,
        loan_id INTEGER,
        person_id INTEGER,
        place_id INTEGER,
        label_ids_json TEXT NOT NULL DEFAULT '[]',
        image_path TEXT,
        reimbursement_status TEXT NOT NULL DEFAULT 'none',
        refund_of_transaction_id INTEGER,
        is_reconciled INTEGER NOT NULL DEFAULT 0
      );
    ''');

    await database.execute('''
      CREATE TABLE transaction_splits (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        transaction_id INTEGER NOT NULL,
        category_id INTEGER NOT NULL,
        amount REAL NOT NULL,
        note TEXT NOT NULL DEFAULT '',
        FOREIGN KEY (transaction_id) REFERENCES transactions(id) ON DELETE CASCADE
      );
    ''');

    await database.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        limit_amount REAL NOT NULL,
        period TEXT NOT NULL DEFAULT 'monthly',
        category_ids_json TEXT NOT NULL DEFAULT '[]',
        exclude_mode INTEGER NOT NULL DEFAULT 0,
        rollover_enabled INTEGER NOT NULL DEFAULT 0,
        alert_threshold_pct REAL NOT NULL DEFAULT 85.0,
        color_value INTEGER NOT NULL DEFAULT 4280391411
      );
    ''');

    await database.execute('''
      CREATE TABLE goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        target_amount REAL NOT NULL,
        saved_amount REAL NOT NULL DEFAULT 0,
        account_id INTEGER,
        target_date_ms INTEGER,
        color_value INTEGER NOT NULL DEFAULT 4280391411,
        icon_code INTEGER NOT NULL DEFAULT 58711
      );
    ''');

    await database.execute('''
      CREATE TABLE loans (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        person_id INTEGER,
        person_name TEXT NOT NULL,
        loan_type TEXT NOT NULL,
        principal_amount REAL NOT NULL,
        paid_amount REAL NOT NULL DEFAULT 0,
        due_date_ms INTEGER,
        note TEXT NOT NULL DEFAULT ''
      );
    ''');

    await database.execute('''
      CREATE TABLE recurring_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        amount REAL NOT NULL,
        transaction_type TEXT NOT NULL,
        account_id INTEGER NOT NULL,
        category_id INTEGER,
        period TEXT NOT NULL DEFAULT 'monthly',
        next_due_ms INTEGER NOT NULL,
        notify_enabled INTEGER NOT NULL DEFAULT 1,
        is_active INTEGER NOT NULL DEFAULT 1
      );
    ''');

    await database.execute('''
      CREATE TABLE peoples (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        upi_id TEXT NOT NULL DEFAULT '',
        phone TEXT NOT NULL DEFAULT ''
      );
    ''');

    await database.execute('''
      CREATE TABLE places (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL
      );
    ''');

    await database.execute('''
      CREATE TABLE labels (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        color_value INTEGER NOT NULL DEFAULT 4280391411
      );
    ''');

    await database.execute('''
      CREATE TABLE assets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        asset_type TEXT NOT NULL,
        invested_amount REAL NOT NULL,
        current_value REAL NOT NULL,
        note TEXT NOT NULL DEFAULT ''
      );
    ''');

    await database.execute('''
      CREATE TABLE bill_splitters (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        total_amount REAL NOT NULL,
        created_ms INTEGER NOT NULL,
        paid_by_me INTEGER NOT NULL DEFAULT 1,
        payer_person_id INTEGER
      );
    ''');

    await database.execute('''
      CREATE TABLE bill_participants (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        bill_id INTEGER NOT NULL,
        person_id INTEGER,
        person_name TEXT NOT NULL,
        share_amount REAL NOT NULL,
        is_settled INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (bill_id) REFERENCES bill_splitters(id) ON DELETE CASCADE
      );
    ''');

    await database.execute('''
      CREATE TABLE transaction_templates (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        transaction_type TEXT NOT NULL,
        account_id INTEGER NOT NULL,
        category_id INTEGER,
        label_ids_json TEXT NOT NULL DEFAULT '[]',
        usage_count INTEGER NOT NULL DEFAULT 0
      );
    ''');

    await database.execute('''
      CREATE TABLE categorization_rules (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        pattern TEXT NOT NULL,
        match_type TEXT NOT NULL DEFAULT 'contains',
        target_category_id INTEGER,
        target_account_id INTEGER,
        target_label_ids_json TEXT NOT NULL DEFAULT '[]',
        mark_reimbursable INTEGER NOT NULL DEFAULT 0,
        priority INTEGER NOT NULL DEFAULT 100
      );
    ''');

    await database.execute('''
      CREATE TABLE draft_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        raw_text TEXT NOT NULL,
        source TEXT NOT NULL,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        transaction_type TEXT NOT NULL,
        suggested_account_id INTEGER,
        suggested_category_id INTEGER,
        timestamp_ms INTEGER NOT NULL,
        status TEXT NOT NULL DEFAULT 'pending'
      );
    ''');

    await database.execute('''
      CREATE TABLE smart_views (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER NOT NULL,
        name TEXT NOT NULL,
        query_text TEXT NOT NULL DEFAULT '',
        transaction_type TEXT,
        account_id INTEGER,
        category_id INTEGER,
        reimbursement_only INTEGER NOT NULL DEFAULT 0,
        pinned INTEGER NOT NULL DEFAULT 1
      );
    ''');

    await database.execute('''
      CREATE TABLE app_settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      );
    ''');

    // Performance indexes for 90Hz scrolling & instant aggregations
    await database.execute(
      'CREATE INDEX idx_tx_user_time ON transactions(user_id, timestamp_ms DESC);',
    );
    await database.execute(
      'CREATE INDEX idx_tx_account ON transactions(account_id);',
    );
    await database.execute(
      'CREATE INDEX idx_tx_category ON transactions(category_id);',
    );
    await database.execute(
      'CREATE INDEX idx_splits_tx ON transaction_splits(transaction_id);',
    );
    await database.execute(
      'CREATE INDEX idx_drafts_status ON draft_transactions(user_id, status);',
    );
  }

  Future<void> seedInitialDataIfEmpty() async {
    final database = await db;
    final List<Map<String, Object?>> users = await database.query('users', limit: 1);
    if (users.isNotEmpty) return;

    await database.transaction((txn) async {
      final int userId = await txn.insert('users', {
        'name': 'Personal',
        'currency_code': 'INR',
        'is_current': 1,
      });

      final int upiAccId = await txn.insert('accounts', {
        'user_id': userId,
        'name': 'Primary UPI / Bank',
        'bank_name': 'HDFC / GPay',
        'account_type': 'wallet',
        'currency_code': 'INR',
        'initial_balance': 0.0,
        'is_default': 1,
        'sort_order': 0,
        'color_value': 0xFF006E1C,
        'icon_code': 0xe040,
      });

      await txn.insert('accounts', {
        'user_id': userId,
        'name': 'Cash Wallet',
        'bank_name': 'Pocket Cash',
        'account_type': 'cash',
        'currency_code': 'INR',
        'initial_balance': 0.0,
        'is_default': 0,
        'sort_order': 1,
        'color_value': 0xFF1565C0,
        'icon_code': 0xf05db,
      });

      final List<Map<String, Object?>> defaultCats = [
        {'name': 'Food & Dining', 'type': 'expense', 'icon': 0xe532, 'color': 0xFFE65100},
        {'name': 'Groceries', 'type': 'expense', 'icon': 0xe59c, 'color': 0xFF2E7D32},
        {'name': 'Transport & Fuel', 'type': 'expense', 'icon': 0xe1d5, 'color': 0xFF0277BD},
        {'name': 'Bills & Utilities', 'type': 'expense', 'icon': 0xe515, 'color': 0xFF6A1B9A},
        {'name': 'Shopping', 'type': 'expense', 'icon': 0xe59a, 'color': 0xFFC2185B},
        {'name': 'Health', 'type': 'expense', 'icon': 0xe3f3, 'color': 0xFFD32F2F},
        {'name': 'Salary & Income', 'type': 'income', 'icon': 0xe8e5, 'color': 0xFF006E1C},
      ];

      int? foodCatId;
      int? transportCatId;
      for (final c in defaultCats) {
        final int catId = await txn.insert('categories', {
          'user_id': userId,
          'name': c['name'],
          'category_type': c['type'],
          'icon_code': c['icon'],
          'color_value': c['color'],
          'is_default': 1,
        });
        if (c['name'] == 'Food & Dining') foodCatId = catId;
        if (c['name'] == 'Transport & Fuel') transportCatId = catId;
      }

      // Starter smart rules & templates so new features work out of the box
      if (foodCatId != null) {
        await txn.insert('categorization_rules', {
          'user_id': userId,
          'pattern': 'swiggy',
          'match_type': 'contains',
          'target_category_id': foodCatId,
          'target_account_id': upiAccId,
          'priority': 10,
        });
        await txn.insert('categorization_rules', {
          'user_id': userId,
          'pattern': 'zomato',
          'match_type': 'contains',
          'target_category_id': foodCatId,
          'target_account_id': upiAccId,
          'priority': 11,
        });
        await txn.insert('transaction_templates', {
          'user_id': userId,
          'name': 'Tea / Coffee',
          'title': 'Tea & Snacks',
          'amount': 30.0,
          'transaction_type': 'expense',
          'account_id': upiAccId,
          'category_id': foodCatId,
        });
      }
      if (transportCatId != null) {
        await txn.insert('categorization_rules', {
          'user_id': userId,
          'pattern': 'uber',
          'match_type': 'contains',
          'target_category_id': transportCatId,
          'target_account_id': upiAccId,
          'priority': 12,
        });
        await txn.insert('transaction_templates', {
          'user_id': userId,
          'name': 'Metro / Auto',
          'title': 'Daily Commute',
          'amount': 60.0,
          'transaction_type': 'expense',
          'account_id': upiAccId,
          'category_id': transportCatId,
        });
      }

      await txn.insert('smart_views', {
        'user_id': userId,
        'name': 'Pending Reimbursements',
        'query_text': '',
        'reimbursement_only': 1,
        'pinned': 1,
      });
    });

    notifyChange('all');
  }

  Future<void> close() async {
    await _changesController.close();
    await _db?.close();
    _db = null;
  }
}
