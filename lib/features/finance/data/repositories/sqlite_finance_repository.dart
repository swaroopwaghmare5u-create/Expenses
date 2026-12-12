import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:collection/collection.dart';
import 'package:csv/csv.dart';
import 'package:dartz/dartz.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/error/failures.dart';
import 'package:paisa_lite/core/services/csv_smart_mapper.dart';
import 'package:paisa_lite/core/services/database_service.dart';
import 'package:paisa_lite/core/services/notification_service.dart';
import 'package:paisa_lite/core/utils/crypto_backup.dart';
import 'package:paisa_lite/core/utils/upi_sms_parser.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/domain/repositories/finance_repository.dart';
import 'package:sqflite/sqflite.dart';

class SqliteFinanceRepository implements FinanceRepository {
  SqliteFinanceRepository({
    required DatabaseService databaseService,
    required NotificationService notificationService,
  })  : _dbService = databaseService,
        _notifications = notificationService;

  final DatabaseService _dbService;
  final NotificationService _notifications;

  @override
  Future<void> init() async {
    await _dbService.db;
    await _dbService.seedInitialDataIfEmpty();
  }

  Stream<T> _reactiveStream<T>(Future<T> Function() loader) async* {
    yield await loader();
    await for (final _ in _dbService.changes) {
      yield await loader();
    }
  }

  Future<int> _currentUserId() async {
    final UserProfile u = await getCurrentUser();
    return u.id!;
  }

  // ---------------------------------------------------------------------------
  // Users
  // ---------------------------------------------------------------------------
  @override
  Stream<List<UserProfile>> watchUsers() => _reactiveStream(() async {
        final db = await _dbService.db;
        final rows = await db.query('users', orderBy: 'id ASC');
        return rows.map(UserProfile.fromMap).toList(growable: false);
      });

  @override
  Future<UserProfile> getCurrentUser() async {
    final db = await _dbService.db;
    final rows = await db.query('users', where: 'is_current = 1', limit: 1);
    if (rows.isNotEmpty) return UserProfile.fromMap(rows.first);
    final all = await db.query('users', orderBy: 'id ASC', limit: 1);
    if (all.isEmpty) {
      await _dbService.seedInitialDataIfEmpty();
      final seeded = await db.query('users', limit: 1);
      return UserProfile.fromMap(seeded.first);
    }
    return UserProfile.fromMap(all.first);
  }

  @override
  Future<Either<Failure, int>> saveUser(UserProfile user) async {
    if (user.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    final db = await _dbService.db;
    final int id = user.id == null
        ? await db.insert('users', user.toMap())
        : await db.update('users', user.toMap(), where: 'id = ?', whereArgs: [user.id]);
    _dbService.notifyChange('users');
    return Right(id == 0 && user.id != null ? user.id! : id);
  }

  @override
  Future<Either<Failure, Unit>> switchUser(int userId) async {
    final db = await _dbService.db;
    await db.transaction((txn) async {
      await txn.update('users', {'is_current': 0});
      await txn.update('users', {'is_current': 1}, where: 'id = ?', whereArgs: [userId]);
    });
    _dbService.notifyChange('all');
    return const Right(unit);
  }

  // ---------------------------------------------------------------------------
  // Accounts & Balance Reconciliation
  // ---------------------------------------------------------------------------
  @override
  Stream<List<AccountModel>> watchAccounts() => _reactiveStream(_loadAccounts);

  Future<List<AccountModel>> _loadAccounts() async {
    final db = await _dbService.db;
    final int userId = await _currentUserId();
    final rows = await db.query(
      'accounts',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'sort_order ASC, id ASC',
    );
    final txRows = await db.query(
      'transactions',
      columns: ['account_id', 'to_account_id', 'transaction_type', 'amount', 'fx_rate_to_base'],
      where: 'user_id = ?',
      whereArgs: [userId],
    );

    final Map<int, double> deltas = {};
    for (final tx in txRows) {
      final int acctId = tx['account_id'] as int;
      final int? toAcctId = tx['to_account_id'] as int?;
      final String type = tx['transaction_type'] as String;
      final double amt = (tx['amount'] as num).toDouble();

      if (type == TransactionType.expense.name) {
        deltas[acctId] = (deltas[acctId] ?? 0.0) - amt;
      } else if (type == TransactionType.income.name) {
        deltas[acctId] = (deltas[acctId] ?? 0.0) + amt;
      } else if (type == TransactionType.transfer.name) {
        deltas[acctId] = (deltas[acctId] ?? 0.0) - amt;
        if (toAcctId != null) {
          deltas[toAcctId] = (deltas[toAcctId] ?? 0.0) + amt;
        }
      }
    }

    return rows.map((r) {
      final int id = r['id'] as int;
      final double initBal = (r['initial_balance'] as num?)?.toDouble() ?? 0.0;
      return AccountModel.fromMap(r, balance: initBal + (deltas[id] ?? 0.0));
    }).toList(growable: false);
  }

  @override
  Future<Either<Failure, int>> saveAccount(AccountModel account) async {
    if (account.name.trim().isEmpty) {
      return const Left(EnterValidAccountNameFailure());
    }
    final db = await _dbService.db;
    final int userId = account.userId == 0 ? await _currentUserId() : account.userId;
    final AccountModel toSave = AccountModel(
      id: account.id,
      userId: userId,
      name: account.name.trim(),
      bankName: account.bankName.trim(),
      accountType: account.accountType,
      currencyCode: account.currencyCode,
      initialBalance: account.initialBalance,
      isDefault: account.isDefault,
      isExcluded: account.isExcluded,
      sortOrder: account.sortOrder,
      cardLast4: account.cardLast4?.trim(),
      creditLimit: account.creditLimit,
      billingCycleDay: account.billingCycleDay,
      dueDay: account.dueDay,
      colorValue: account.colorValue,
      iconCode: account.iconCode,
    );

    late int savedId;
    await db.transaction((txn) async {
      if (toSave.isDefault) {
        await txn.update('accounts', {'is_default': 0}, where: 'user_id = ?', whereArgs: [userId]);
      }
      if (toSave.id == null) {
        savedId = await txn.insert('accounts', toSave.toMap());
      } else {
        await txn.update('accounts', toSave.toMap(), where: 'id = ?', whereArgs: [toSave.id]);
        savedId = toSave.id!;
      }
    });
    _dbService.notifyChange('accounts');
    return Right(savedId);
  }

  @override
  Future<Either<Failure, Unit>> deleteAccount(int accountId) async {
    final db = await _dbService.db;
    await db.transaction((txn) async {
      await txn.delete('transactions', where: 'account_id = ? OR to_account_id = ?', whereArgs: [accountId, accountId]);
      await txn.delete('accounts', where: 'id = ?', whereArgs: [accountId]);
    });
    _dbService.notifyChange('accounts');
    return const Right(unit);
  }

  @override
  Future<Either<Failure, int>> reconcileAccountBalance({
    required int accountId,
    required double actualBalance,
  }) async {
    final accounts = await _loadAccounts();
    final acct = accounts.where((a) => a.id == accountId).firstOrNull;
    if (acct == null) return const Left(NotFoundFailure('Account not found'));

    final double diff = actualBalance - acct.computedBalance;
    if (diff.abs() < 0.01) return const Right(0);

    final tx = TransactionModel(
      userId: acct.userId,
      title: 'Balance Reconciliation',
      description: 'Adjusted from ${acct.computedBalance.toStringAsFixed(2)} to ${actualBalance.toStringAsFixed(2)}',
      amount: diff.abs(),
      currencyCode: acct.currencyCode,
      type: diff > 0 ? TransactionType.income : TransactionType.expense,
      timestamp: DateTime.now(),
      accountId: accountId,
      isReconciled: true,
    );
    return saveTransaction(tx);
  }

  // ---------------------------------------------------------------------------
  // Categories
  // ---------------------------------------------------------------------------
  @override
  Stream<List<CategoryModel>> watchCategories() => _reactiveStream(_loadCategories);

  Future<List<CategoryModel>> _loadCategories() async {
    final db = await _dbService.db;
    final int userId = await _currentUserId();
    final rows = await db.query(
      'categories',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'parent_id ASC, name ASC',
    );
    return rows.map(CategoryModel.fromMap).toList(growable: false);
  }

  @override
  Future<Either<Failure, int>> saveCategory(CategoryModel category) async {
    if (category.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    final db = await _dbService.db;
    final int userId = category.userId == 0 ? await _currentUserId() : category.userId;
    final map = CategoryModel(
      id: category.id,
      userId: userId,
      name: category.name.trim(),
      categoryType: category.categoryType,
      parentId: category.parentId,
      iconCode: category.iconCode,
      colorValue: category.colorValue,
      isDefault: category.isDefault,
    ).toMap();

    final int id = category.id == null
        ? await db.insert('categories', map)
        : (await db.update('categories', map, where: 'id = ?', whereArgs: [category.id]) > 0
            ? category.id!
            : category.id!);
    _dbService.notifyChange('categories');
    return Right(id);
  }

  @override
  Future<Either<Failure, Unit>> deleteCategory(int categoryId) async {
    final db = await _dbService.db;
    await db.delete('categories', where: 'id = ?', whereArgs: [categoryId]);
    _dbService.notifyChange('categories');
    return const Right(unit);
  }

  // ---------------------------------------------------------------------------
  // Transactions, Splits, Duplicates & Reimbursement Sync
  // ---------------------------------------------------------------------------
  @override
  Stream<List<TransactionModel>> watchTransactions() =>
      _reactiveStream(_loadTransactions);

  Future<List<TransactionModel>> _loadTransactions() async {
    final db = await _dbService.db;
    final int userId = await _currentUserId();
    final rows = await db.query(
      'transactions',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'timestamp_ms DESC, id DESC',
    );
    final splitRows = await db.rawQuery('''
      SELECT s.* FROM transaction_splits s
      INNER JOIN transactions t ON t.id = s.transaction_id
      WHERE t.user_id = ?
    ''', [userId]);

    final Map<int, List<TransactionSplitModel>> splitsByTx = {};
    for (final s in splitRows) {
      final int txId = s['transaction_id'] as int;
      splitsByTx.putIfAbsent(txId, () => []).add(TransactionSplitModel.fromMap(s));
    }

    return rows.map((r) {
      final int id = r['id'] as int;
      return TransactionModel.fromMap(r, splits: splitsByTx[id] ?? const []);
    }).toList(growable: false);
  }

  @override
  Future<List<TransactionModel>> findPotentialDuplicates({
    required double amount,
    required int accountId,
    required DateTime timestamp,
    int? excludeId,
  }) async {
    final db = await _dbService.db;
    final int userId = await _currentUserId();
    final int minMs = timestamp.subtract(const Duration(hours: 24)).millisecondsSinceEpoch;
    final int maxMs = timestamp.add(const Duration(hours: 24)).millisecondsSinceEpoch;

    final rows = await db.query(
      'transactions',
      where: 'user_id = ? AND account_id = ? AND ABS(amount - ?) < 0.01 AND timestamp_ms BETWEEN ? AND ?',
      whereArgs: [userId, accountId, amount, minMs, maxMs],
    );
    return rows
        .map(TransactionModel.fromMap)
        .where((t) => excludeId == null || t.id != excludeId)
        .toList(growable: false);
  }

  @override
  Future<Either<Failure, int>> saveTransaction(TransactionModel tx) async {
    if (tx.amount <= 0) return const Left(EnterValidAmountFailure());
    if (tx.title.trim().isEmpty) return const Left(EnterValidNameFailure());
    if (tx.accountId <= 0) return const Left(SelectAccountFailure());
    if (tx.type == TransactionType.transfer) {
      if (tx.toAccountId == null || tx.toAccountId! <= 0) {
        return const Left(SelectAccountFailure('Select destination account'));
      }
      if (tx.toAccountId == tx.accountId) {
        return const Left(FromAndToAccountSameFailure());
      }
    }
    if (tx.splits.isNotEmpty) {
      final double splitSum = tx.splits.fold(0.0, (sum, s) => sum + s.amount);
      if ((splitSum - tx.amount).abs() > 0.05) {
        return const Left(SplitMismatchFailure());
      }
    }

    final db = await _dbService.db;
    final int userId = tx.userId == 0 ? await _currentUserId() : tx.userId;
    final TransactionModel normalized = TransactionModel(
      id: tx.id,
      userId: userId,
      title: tx.title.trim(),
      description: tx.description.trim(),
      amount: tx.amount,
      currencyCode: tx.currencyCode,
      fxRateToBase: tx.fxRateToBase,
      type: tx.type,
      timestamp: tx.timestamp,
      accountId: tx.accountId,
      toAccountId: tx.toAccountId,
      categoryId: tx.splits.isNotEmpty ? tx.splits.first.categoryId : tx.categoryId,
      budgetId: tx.budgetId,
      goalId: tx.goalId,
      loanId: tx.loanId,
      personId: tx.personId,
      placeId: tx.placeId,
      labelIds: tx.labelIds,
      imagePath: tx.imagePath,
      reimbursementStatus: tx.reimbursementStatus,
      refundOfTransactionId: tx.refundOfTransactionId,
      isReconciled: tx.isReconciled,
      splits: tx.splits,
    );

    late int savedId;
    final bool isInsert = normalized.id == null;

    await db.transaction((txn) async {
      if (isInsert) {
        savedId = await txn.insert('transactions', normalized.toMap());
      } else {
        savedId = normalized.id!;
        await txn.update(
          'transactions',
          normalized.toMap(),
          where: 'id = ?',
          whereArgs: [savedId],
        );
        await txn.delete(
          'transaction_splits',
          where: 'transaction_id = ?',
          whereArgs: [savedId],
        );
      }

      for (final split in normalized.splits) {
        await txn.insert('transaction_splits', split.toMap(savedId));
      }

      // Sync linked Goal & Loan on new transaction creation
      if (isInsert && normalized.goalId != null) {
        await txn.rawUpdate(
          'UPDATE goals SET saved_amount = saved_amount + ? WHERE id = ?',
          [normalized.baseAmount, normalized.goalId],
        );
      }
      if (isInsert && normalized.loanId != null) {
        await txn.rawUpdate(
          'UPDATE loans SET paid_amount = paid_amount + ? WHERE id = ?',
          [normalized.baseAmount, normalized.loanId],
        );
      }
      if (isInsert && normalized.refundOfTransactionId != null) {
        await txn.update(
          'transactions',
          {'reimbursement_status': ReimbursementStatus.reimbursed.name},
          where: 'id = ?',
          whereArgs: [normalized.refundOfTransactionId],
        );
      }
    });

    _dbService.notifyChange('transactions');

    // Check Budget pace alerts on new expense (event-driven, zero polling)
    if (isInsert && normalized.type == TransactionType.expense) {
      await _checkBudgetAlerts();
    }

    return Right(savedId);
  }

  @override
  Future<Either<Failure, Unit>> deleteTransaction(int txId) async {
    final db = await _dbService.db;
    await db.delete('transactions', where: 'id = ?', whereArgs: [txId]);
    _dbService.notifyChange('transactions');
    return const Right(unit);
  }

  @override
  Future<Either<Failure, int>> linkRefund({
    required int originalTxId,
    required double refundAmount,
    required int accountId,
  }) async {
    final db = await _dbService.db;
    final rows = await db.query('transactions', where: 'id = ?', whereArgs: [originalTxId], limit: 1);
    if (rows.isEmpty) return const Left(NotFoundFailure('Original transaction not found'));
    final orig = TransactionModel.fromMap(rows.first);

    final refund = TransactionModel(
      userId: orig.userId,
      title: 'Refund: ${orig.title}',
      description: 'Linked refund for #${orig.id}',
      amount: refundAmount,
      currencyCode: orig.currencyCode,
      fxRateToBase: orig.fxRateToBase,
      type: TransactionType.income,
      timestamp: DateTime.now(),
      accountId: accountId,
      categoryId: orig.categoryId,
      personId: orig.personId,
      refundOfTransactionId: orig.id,
    );
    return saveTransaction(refund);
  }

  // ---------------------------------------------------------------------------
  // Budgets, Rollover & Daily Safe-to-Spend
  // ---------------------------------------------------------------------------
  @override
  Stream<List<BudgetStatusSnapshot>> watchBudgetSnapshots() =>
      _reactiveStream(_loadBudgetSnapshots);

  Future<List<BudgetStatusSnapshot>> _loadBudgetSnapshots() async {
    final db = await _dbService.db;
    final int userId = await _currentUserId();
    final budgetRows = await db.query(
      'budgets',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'id ASC',
    );
    if (budgetRows.isEmpty) return const [];

    final List<TransactionModel> allTx = await _loadTransactions();
    final DateTime now = DateTime.now();

    return budgetRows.map((row) {
      final BudgetModel b = BudgetModel.fromMap(row);
      final _PeriodRange current = _periodRangeFor(b.period, now);
      final double spent = _sumBudgetSpend(b, allTx, current.start, current.end);

      double rolloverCarry = 0.0;
      if (b.rolloverEnabled) {
        final _PeriodRange prev = _previousPeriodRangeFor(b.period, current.start);
        final double prevSpent = _sumBudgetSpend(b, allTx, prev.start, prev.end);
        if (prevSpent < b.limitAmount) {
          rolloverCarry = b.limitAmount - prevSpent;
        }
      }

      final double effectiveLimit = b.limitAmount + rolloverCarry;
      final double remaining = effectiveLimit - spent;
      final int daysRemaining =
          current.end.difference(DateTime(now.year, now.month, now.day)).inDays.clamp(1, 366);
      final double dailySafe = remaining <= 0 ? 0.0 : remaining / daysRemaining;
      final double pct = effectiveLimit <= 0 ? 0.0 : (spent / effectiveLimit) * 100.0;

      return BudgetStatusSnapshot(
        budget: b,
        spentAmount: spent,
        rolloverCarry: rolloverCarry,
        effectiveLimit: effectiveLimit,
        remaining: remaining,
        dailySafeToSpend: dailySafe,
        daysRemaining: daysRemaining,
        spentPct: pct,
      );
    }).toList(growable: false);
  }

  double _sumBudgetSpend(
    BudgetModel b,
    List<TransactionModel> txs,
    DateTime start,
    DateTime end,
  ) {
    double total = 0.0;
    for (final t in txs) {
      if (t.type != TransactionType.expense) continue;
      if (t.reimbursementStatus == ReimbursementStatus.reimbursed) continue;
      if (t.timestamp.isBefore(start) || !t.timestamp.isBefore(end)) continue;

      if (t.splits.isNotEmpty) {
        for (final s in t.splits) {
          if (_budgetMatchesCategory(b, s.categoryId)) {
            total += s.amount * t.fxRateToBase;
          }
        }
      } else if (_budgetMatchesCategory(b, t.categoryId)) {
        total += t.baseAmount;
      }
    }
    return total;
  }

  bool _budgetMatchesCategory(BudgetModel b, int? categoryId) {
    if (b.categoryIds.isEmpty) return true;
    if (categoryId == null) return b.excludeMode;
    final bool contains = b.categoryIds.contains(categoryId);
    return b.excludeMode ? !contains : contains;
  }

  Future<void> _checkBudgetAlerts() async {
    final String? enabled = await getSetting('budget_alerts_enabled');
    if (enabled == 'false') return;
    final snapshots = await _loadBudgetSnapshots();
    for (final s in snapshots) {
      if (s.isAlertTriggered && s.budget.id != null) {
        await _notifications.showBudgetPaceAlert(
          id: 5000 + s.budget.id!,
          budgetName: s.budget.name,
          spentPct: s.spentPct,
        );
      }
    }
  }

  @override
  Future<Either<Failure, int>> saveBudget(BudgetModel budget) async {
    if (budget.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    if (budget.limitAmount <= 0) return const Left(EnterValidAmountFailure());
    final db = await _dbService.db;
    final int userId = budget.userId == 0 ? await _currentUserId() : budget.userId;
    final map = BudgetModel(
      id: budget.id,
      userId: userId,
      name: budget.name.trim(),
      limitAmount: budget.limitAmount,
      period: budget.period,
      categoryIds: budget.categoryIds,
      excludeMode: budget.excludeMode,
      rolloverEnabled: budget.rolloverEnabled,
      alertThresholdPct: budget.alertThresholdPct,
      colorValue: budget.colorValue,
    ).toMap();
    final int id = budget.id == null
        ? await db.insert('budgets', map)
        : (await db.update('budgets', map, where: 'id = ?', whereArgs: [budget.id]) > 0
            ? budget.id!
            : budget.id!);
    _dbService.notifyChange('budgets');
    return Right(id);
  }

  @override
  Future<Either<Failure, Unit>> deleteBudget(int budgetId) async {
    final db = await _dbService.db;
    await db.delete('budgets', where: 'id = ?', whereArgs: [budgetId]);
    _dbService.notifyChange('budgets');
    return const Right(unit);
  }

  // ---------------------------------------------------------------------------
  // Goals, Loans, Recurring
  // ---------------------------------------------------------------------------
  @override
  Stream<List<GoalModel>> watchGoals() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final rows = await db.query('goals', where: 'user_id = ?', whereArgs: [userId]);
        return rows.map(GoalModel.fromMap).toList(growable: false);
      });

  @override
  Future<Either<Failure, int>> saveGoal(GoalModel goal) async {
    if (goal.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    if (goal.targetAmount <= 0) return const Left(EnterValidAmountFailure());
    final db = await _dbService.db;
    final int userId = goal.userId == 0 ? await _currentUserId() : goal.userId;
    final map = GoalModel(
      id: goal.id,
      userId: userId,
      name: goal.name.trim(),
      targetAmount: goal.targetAmount,
      savedAmount: goal.savedAmount,
      accountId: goal.accountId,
      targetDate: goal.targetDate,
      colorValue: goal.colorValue,
      iconCode: goal.iconCode,
    ).toMap();
    final int id = goal.id == null
        ? await db.insert('goals', map)
        : (await db.update('goals', map, where: 'id = ?', whereArgs: [goal.id]) > 0
            ? goal.id!
            : goal.id!);
    _dbService.notifyChange('goals');
    return Right(id);
  }

  @override
  Future<Either<Failure, Unit>> deleteGoal(int goalId) async {
    final db = await _dbService.db;
    await db.delete('goals', where: 'id = ?', whereArgs: [goalId]);
    _dbService.notifyChange('goals');
    return const Right(unit);
  }

  @override
  Stream<List<LoanModel>> watchLoans() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final rows = await db.query('loans', where: 'user_id = ?', whereArgs: [userId]);
        return rows.map(LoanModel.fromMap).toList(growable: false);
      });

  @override
  Future<Either<Failure, int>> saveLoan(LoanModel loan) async {
    if (loan.personName.trim().isEmpty) return const Left(EnterValidNameFailure());
    if (loan.principalAmount <= 0) return const Left(EnterValidAmountFailure());
    final db = await _dbService.db;
    final int userId = loan.userId == 0 ? await _currentUserId() : loan.userId;
    final map = LoanModel(
      id: loan.id,
      userId: userId,
      personId: loan.personId,
      personName: loan.personName.trim(),
      loanType: loan.loanType,
      principalAmount: loan.principalAmount,
      paidAmount: loan.paidAmount,
      dueDate: loan.dueDate,
      note: loan.note,
    ).toMap();
    final int id = loan.id == null
        ? await db.insert('loans', map)
        : (await db.update('loans', map, where: 'id = ?', whereArgs: [loan.id]) > 0
            ? loan.id!
            : loan.id!);
    _dbService.notifyChange('loans');
    return Right(id);
  }

  @override
  Future<Either<Failure, Unit>> deleteLoan(int loanId) async {
    final db = await _dbService.db;
    await db.delete('loans', where: 'id = ?', whereArgs: [loanId]);
    _dbService.notifyChange('loans');
    return const Right(unit);
  }

  @override
  Stream<List<RecurringModel>> watchRecurring() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final rows = await db.query(
          'recurring_items',
          where: 'user_id = ?',
          whereArgs: [userId],
          orderBy: 'next_due_ms ASC',
        );
        return rows.map(RecurringModel.fromMap).toList(growable: false);
      });

  @override
  Future<Either<Failure, int>> saveRecurring(RecurringModel item) async {
    if (item.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    if (item.amount <= 0) return const Left(EnterValidAmountFailure());
    final db = await _dbService.db;
    final int userId = item.userId == 0 ? await _currentUserId() : item.userId;
    final map = RecurringModel(
      id: item.id,
      userId: userId,
      name: item.name.trim(),
      amount: item.amount,
      type: item.type,
      accountId: item.accountId,
      categoryId: item.categoryId,
      period: item.period,
      nextDueDate: item.nextDueDate,
      notifyEnabled: item.notifyEnabled,
      isActive: item.isActive,
    ).toMap();
    final int id = item.id == null
        ? await db.insert('recurring_items', map)
        : (await db.update('recurring_items', map, where: 'id = ?', whereArgs: [item.id]) > 0
            ? item.id!
            : item.id!);
    if (item.notifyEnabled && item.isActive) {
      await _notifications.scheduleRecurringReminder(
        id: 7000 + id,
        title: item.name,
        dueDate: item.nextDueDate,
      );
    }
    _dbService.notifyChange('recurring');
    return Right(id);
  }

  @override
  Future<Either<Failure, int>> logRecurringPayment(int recurringId) async {
    final db = await _dbService.db;
    final rows = await db.query('recurring_items', where: 'id = ?', whereArgs: [recurringId], limit: 1);
    if (rows.isEmpty) return const Left(NotFoundFailure('Recurring item not found'));
    final RecurringModel r = RecurringModel.fromMap(rows.first);

    final res = await saveTransaction(TransactionModel(
      userId: r.userId,
      title: r.name,
      description: 'Recurring payment (${r.period.label})',
      amount: r.amount,
      type: r.type,
      timestamp: DateTime.now(),
      accountId: r.accountId,
      categoryId: r.categoryId,
    ));
    return res.fold<Future<Either<Failure, int>>>(
      (f) async => Left(f),
      (txId) async {
      final DateTime nextDue = r.period.nextOccurrence(r.nextDueDate);
      await db.update(
        'recurring_items',
        {'next_due_ms': nextDue.millisecondsSinceEpoch},
        where: 'id = ?',
        whereArgs: [r.id],
      );
      if (r.notifyEnabled && r.isActive) {
        await _notifications.scheduleRecurringReminder(
          id: 7000 + r.id!,
          title: r.name,
          dueDate: nextDue,
        );
      }
      _dbService.notifyChange('recurring');
      return Right(txId);
    });
  }

  @override
  Future<Either<Failure, Unit>> deleteRecurring(int recurringId) async {
    final db = await _dbService.db;
    await db.delete('recurring_items', where: 'id = ?', whereArgs: [recurringId]);
    await _notifications.cancelNotification(7000 + recurringId);
    _dbService.notifyChange('recurring');
    return const Right(unit);
  }

  // ---------------------------------------------------------------------------
  // People, Places, Labels, Assets, Bill Splitter & Unified Who Owes Whom
  // ---------------------------------------------------------------------------
  @override
  Stream<List<PersonModel>> watchPeople() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final rows = await db.query('peoples', where: 'user_id = ?', whereArgs: [userId], orderBy: 'name ASC');
        return rows.map(PersonModel.fromMap).toList(growable: false);
      });

  @override
  Future<Either<Failure, int>> savePerson(PersonModel person) async {
    if (person.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    final db = await _dbService.db;
    final int userId = person.userId == 0 ? await _currentUserId() : person.userId;
    final map = PersonModel(id: person.id, userId: userId, name: person.name.trim(), upiId: person.upiId, phone: person.phone).toMap();
    final int id = person.id == null
        ? await db.insert('peoples', map)
        : (await db.update('peoples', map, where: 'id = ?', whereArgs: [person.id]) > 0 ? person.id! : person.id!);
    _dbService.notifyChange('peoples');
    return Right(id);
  }

  @override
  Stream<List<PlaceModel>> watchPlaces() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final rows = await db.query('places', where: 'user_id = ?', whereArgs: [userId], orderBy: 'name ASC');
        return rows.map(PlaceModel.fromMap).toList(growable: false);
      });

  @override
  Future<Either<Failure, int>> savePlace(PlaceModel place) async {
    if (place.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    final db = await _dbService.db;
    final int userId = place.userId == 0 ? await _currentUserId() : place.userId;
    final int id = place.id == null
        ? await db.insert('places', {'user_id': userId, 'name': place.name.trim()})
        : (await db.update('places', {'name': place.name.trim()}, where: 'id = ?', whereArgs: [place.id]) > 0 ? place.id! : place.id!);
    _dbService.notifyChange('places');
    return Right(id);
  }

  @override
  Stream<List<LabelModel>> watchLabels() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final rows = await db.query('labels', where: 'user_id = ?', whereArgs: [userId], orderBy: 'name ASC');
        return rows.map(LabelModel.fromMap).toList(growable: false);
      });

  @override
  Future<Either<Failure, int>> saveLabel(LabelModel label) async {
    if (label.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    final db = await _dbService.db;
    final int userId = label.userId == 0 ? await _currentUserId() : label.userId;
    final map = LabelModel(id: label.id, userId: userId, name: label.name.trim(), colorValue: label.colorValue).toMap();
    final int id = label.id == null
        ? await db.insert('labels', map)
        : (await db.update('labels', map, where: 'id = ?', whereArgs: [label.id]) > 0 ? label.id! : label.id!);
    _dbService.notifyChange('labels');
    return Right(id);
  }

  @override
  Stream<List<AssetModel>> watchAssets() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final rows = await db.query('assets', where: 'user_id = ?', whereArgs: [userId]);
        return rows.map(AssetModel.fromMap).toList(growable: false);
      });

  @override
  Future<Either<Failure, int>> saveAsset(AssetModel asset) async {
    if (asset.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    final db = await _dbService.db;
    final int userId = asset.userId == 0 ? await _currentUserId() : asset.userId;
    final map = AssetModel(
      id: asset.id,
      userId: userId,
      name: asset.name.trim(),
      assetType: asset.assetType,
      investedAmount: asset.investedAmount,
      currentValue: asset.currentValue,
      note: asset.note,
    ).toMap();
    final int id = asset.id == null
        ? await db.insert('assets', map)
        : (await db.update('assets', map, where: 'id = ?', whereArgs: [asset.id]) > 0 ? asset.id! : asset.id!);
    _dbService.notifyChange('assets');
    return Right(id);
  }

  @override
  Future<Either<Failure, Unit>> deleteAsset(int assetId) async {
    final db = await _dbService.db;
    await db.delete('assets', where: 'id = ?', whereArgs: [assetId]);
    _dbService.notifyChange('assets');
    return const Right(unit);
  }

  @override
  Stream<List<BillSplitterModel>> watchBills() => _reactiveStream(_loadBills);

  Future<List<BillSplitterModel>> _loadBills() async {
    final db = await _dbService.db;
    final int userId = await _currentUserId();
    final billRows = await db.query(
      'bill_splitters',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'created_ms DESC',
    );
    final partRows = await db.rawQuery('''
      SELECT p.* FROM bill_participants p
      INNER JOIN bill_splitters b ON b.id = p.bill_id
      WHERE b.user_id = ?
    ''', [userId]);

    final Map<int, List<BillParticipantModel>> byBill = {};
    for (final p in partRows) {
      final int bid = p['bill_id'] as int;
      byBill.putIfAbsent(bid, () => []).add(BillParticipantModel.fromMap(p));
    }

    return billRows.map((b) {
      final int id = b['id'] as int;
      return BillSplitterModel.fromMap(b, participants: byBill[id] ?? const []);
    }).toList(growable: false);
  }

  @override
  Future<Either<Failure, int>> saveBill(BillSplitterModel bill) async {
    if (bill.title.trim().isEmpty) return const Left(EnterValidNameFailure());
    if (bill.totalAmount <= 0) return const Left(EnterValidAmountFailure());
    final db = await _dbService.db;
    final int userId = bill.userId == 0 ? await _currentUserId() : bill.userId;

    late int savedId;
    await db.transaction((txn) async {
      final map = BillSplitterModel(
        id: bill.id,
        userId: userId,
        title: bill.title.trim(),
        totalAmount: bill.totalAmount,
        createdAt: bill.createdAt,
        paidByMe: bill.paidByMe,
        payerPersonId: bill.payerPersonId,
      ).toMap();

      if (bill.id == null) {
        savedId = await txn.insert('bill_splitters', map);
      } else {
        savedId = bill.id!;
        await txn.update('bill_splitters', map, where: 'id = ?', whereArgs: [savedId]);
        await txn.delete('bill_participants', where: 'bill_id = ?', whereArgs: [savedId]);
      }

      for (final p in bill.participants) {
        await txn.insert('bill_participants', p.toMap(savedId));
      }
    });
    _dbService.notifyChange('bills');
    return Right(savedId);
  }

  @override
  Future<Either<Failure, Unit>> toggleParticipantSettled(
    int participantId,
    bool settled,
  ) async {
    final db = await _dbService.db;
    await db.update(
      'bill_participants',
      {'is_settled': settled ? 1 : 0},
      where: 'id = ?',
      whereArgs: [participantId],
    );
    _dbService.notifyChange('bills');
    return const Right(unit);
  }

  @override
  Stream<List<PersonNetBalance>> watchPersonNetBalances() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final bills = await _loadBills();
        final loanRows = await db.query('loans', where: 'user_id = ?', whereArgs: [userId]);
        final txRows = await db.query(
          'transactions',
          where: 'user_id = ? AND reimbursement_status = ? AND person_id IS NOT NULL',
          whereArgs: [userId, ReimbursementStatus.pending.name],
        );
        final peopleRows = await db.query('peoples', where: 'user_id = ?', whereArgs: [userId]);
        final Map<int, String> peopleNames = {
          for (final p in peopleRows) p['id'] as int: p['name'] as String,
        };

        final Map<String, _BalanceAccumulator> acc = {};
        _BalanceAccumulator bucket(String name, int? pid) =>
            acc.putIfAbsent(name.toLowerCase(), () => _BalanceAccumulator(name: name, personId: pid));

        for (final bill in bills) {
          for (final p in bill.participants) {
            if (p.isSettled) continue;
            final b = bucket(p.personName, p.personId);
            if (bill.paidByMe) {
              b.billOwedToMe += p.shareAmount;
            } else {
              b.billOwedToMe -= p.shareAmount;
            }
          }
        }

        for (final l in loanRows) {
          final LoanModel loan = LoanModel.fromMap(l);
          if (loan.remainingAmount <= 0) continue;
          final b = bucket(loan.personName, loan.personId);
          if (loan.loanType == LoanType.lent) {
            b.loanNetToMe += loan.remainingAmount;
          } else {
            b.loanNetToMe -= loan.remainingAmount;
          }
        }

        for (final t in txRows) {
          final TransactionModel tx = TransactionModel.fromMap(t);
          if (tx.personId == null) continue;
          final String name = peopleNames[tx.personId!] ?? 'Person #${tx.personId}';
          bucket(name, tx.personId).reimbursementOwedToMe += tx.baseAmount;
        }

        final list = acc.values
            .map((e) => PersonNetBalance(
                  personName: e.name,
                  personId: e.personId,
                  billOwedToMe: e.billOwedToMe,
                  loanNetToMe: e.loanNetToMe,
                  reimbursementOwedToMe: e.reimbursementOwedToMe,
                ))
            .where((b) => b.netAmountToMe.abs() >= 0.01)
            .toList()
          ..sort((a, b) => b.netAmountToMe.abs().compareTo(a.netAmountToMe.abs()));

        return list;
      });

  // ---------------------------------------------------------------------------
  // Templates, Smart Categorization Rules, Draft Capture & Smart Views
  // ---------------------------------------------------------------------------
  @override
  Stream<List<TransactionTemplateModel>> watchTemplates() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final rows = await db.query(
          'transaction_templates',
          where: 'user_id = ?',
          whereArgs: [userId],
          orderBy: 'usage_count DESC, id ASC',
        );
        return rows.map(TransactionTemplateModel.fromMap).toList(growable: false);
      });

  @override
  Future<Either<Failure, int>> saveTemplate(TransactionTemplateModel template) async {
    if (template.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    final db = await _dbService.db;
    final int userId = template.userId == 0 ? await _currentUserId() : template.userId;
    final map = TransactionTemplateModel(
      id: template.id,
      userId: userId,
      name: template.name.trim(),
      title: template.title.trim(),
      amount: template.amount,
      type: template.type,
      accountId: template.accountId,
      categoryId: template.categoryId,
      labelIds: template.labelIds,
      usageCount: template.usageCount,
    ).toMap();
    final int id = template.id == null
        ? await db.insert('transaction_templates', map)
        : (await db.update('transaction_templates', map, where: 'id = ?', whereArgs: [template.id]) > 0
            ? template.id!
            : template.id!);
    _dbService.notifyChange('templates');
    return Right(id);
  }

  @override
  Future<Either<Failure, int>> applyTemplate(int templateId, {double? overrideAmount}) async {
    final db = await _dbService.db;
    final rows = await db.query('transaction_templates', where: 'id = ?', whereArgs: [templateId], limit: 1);
    if (rows.isEmpty) return const Left(NotFoundFailure('Template not found'));
    final t = TransactionTemplateModel.fromMap(rows.first);
    final res = await saveTransaction(TransactionModel(
      userId: t.userId,
      title: t.title,
      amount: overrideAmount ?? t.amount,
      type: t.type,
      timestamp: DateTime.now(),
      accountId: t.accountId,
      categoryId: t.categoryId,
      labelIds: t.labelIds,
    ));
    await res.fold((_) async {}, (_) async {
      await db.rawUpdate(
        'UPDATE transaction_templates SET usage_count = usage_count + 1 WHERE id = ?',
        [templateId],
      );
      _dbService.notifyChange('templates');
    });
    return res;
  }

  @override
  Future<Either<Failure, Unit>> deleteTemplate(int templateId) async {
    final db = await _dbService.db;
    await db.delete('transaction_templates', where: 'id = ?', whereArgs: [templateId]);
    _dbService.notifyChange('templates');
    return const Right(unit);
  }

  @override
  Stream<List<CategorizationRuleModel>> watchRules() => _reactiveStream(_loadRules);

  Future<List<CategorizationRuleModel>> _loadRules() async {
    final db = await _dbService.db;
    final int userId = await _currentUserId();
    final rows = await db.query(
      'categorization_rules',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'priority ASC, id ASC',
    );
    return rows.map(CategorizationRuleModel.fromMap).toList(growable: false);
  }

  @override
  Future<Either<Failure, int>> saveRule(CategorizationRuleModel rule) async {
    if (rule.pattern.trim().isEmpty) return const Left(EnterValidNameFailure('Enter a keyword or pattern'));
    final db = await _dbService.db;
    final int userId = rule.userId == 0 ? await _currentUserId() : rule.userId;
    final map = CategorizationRuleModel(
      id: rule.id,
      userId: userId,
      pattern: rule.pattern.trim(),
      matchType: rule.matchType,
      targetCategoryId: rule.targetCategoryId,
      targetAccountId: rule.targetAccountId,
      targetLabelIds: rule.targetLabelIds,
      markReimbursable: rule.markReimbursable,
      priority: rule.priority,
    ).toMap();
    final int id = rule.id == null
        ? await db.insert('categorization_rules', map)
        : (await db.update('categorization_rules', map, where: 'id = ?', whereArgs: [rule.id]) > 0
            ? rule.id!
            : rule.id!);
    _dbService.notifyChange('rules');
    return Right(id);
  }

  @override
  Future<Either<Failure, Unit>> deleteRule(int ruleId) async {
    final db = await _dbService.db;
    await db.delete('categorization_rules', where: 'id = ?', whereArgs: [ruleId]);
    _dbService.notifyChange('rules');
    return const Right(unit);
  }

  @override
  Future<CategorizationRuleModel?> matchRuleForTitle(String title) async {
    final rules = await _loadRules();
    for (final rule in rules) {
      if (rule.matches(title)) return rule;
    }
    return null;
  }

  @override
  Stream<List<DraftTransactionModel>> watchPendingDrafts() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final rows = await db.query(
          'draft_transactions',
          where: 'user_id = ? AND status = ?',
          whereArgs: [userId, 'pending'],
          orderBy: 'timestamp_ms DESC',
        );
        return rows.map(DraftTransactionModel.fromMap).toList(growable: false);
      });

  @override
  Future<Either<Failure, int>> ingestRawAlert({
    required String rawText,
    required DraftSource source,
  }) async {
    final ParsedBankAlert? parsed = UpiSmsParser.parse(rawText);
    if (parsed == null) {
      return const Left(StorageErrorFailure('Could not detect a valid debit/credit transaction in this message'));
    }

    final int userId = await _currentUserId();
    final accounts = await _loadAccounts();
    int? suggestedAccountId;

    if (parsed.accountLast4 != null) {
      suggestedAccountId = accounts
          .where((a) => a.cardLast4 == parsed.accountLast4)
          .firstOrNull
          ?.id;
    }
    suggestedAccountId ??= accounts
        .where((a) =>
            (parsed.isCard && a.accountType == AccountType.card) ||
            (parsed.paymentMethodHint == 'UPI' && a.accountType == AccountType.wallet))
        .firstOrNull
        ?.id;
    suggestedAccountId ??= accounts.where((a) => a.isDefault).firstOrNull?.id ?? accounts.firstOrNull?.id;

    final CategorizationRuleModel? matchedRule = await matchRuleForTitle(parsed.merchant);
    final int? suggestedCategoryId = matchedRule?.targetCategoryId;
    if (matchedRule?.targetAccountId != null) {
      suggestedAccountId = matchedRule!.targetAccountId;
    }

    final db = await _dbService.db;
    final int id = await db.insert(
      'draft_transactions',
      DraftTransactionModel(
        userId: userId,
        rawText: parsed.rawText,
        source: source,
        title: parsed.merchant,
        amount: parsed.amount,
        type: parsed.type,
        suggestedAccountId: suggestedAccountId,
        suggestedCategoryId: suggestedCategoryId,
        timestamp: DateTime.now(),
      ).toMap(),
    );
    _dbService.notifyChange('drafts');
    return Right(id);
  }

  @override
  Future<Either<Failure, int>> confirmDraft({
    required int draftId,
    int? overrideAccountId,
    int? overrideCategoryId,
  }) async {
    final db = await _dbService.db;
    final rows = await db.query('draft_transactions', where: 'id = ?', whereArgs: [draftId], limit: 1);
    if (rows.isEmpty) return const Left(NotFoundFailure('Draft not found'));
    final DraftTransactionModel draft = DraftTransactionModel.fromMap(rows.first);

    final accounts = await _loadAccounts();
    final int accountId = overrideAccountId ??
        draft.suggestedAccountId ??
        accounts.firstOrNull?.id ??
        0;
    if (accountId <= 0) return const Left(SelectAccountFailure());

    final CategorizationRuleModel? matchedRule = await matchRuleForTitle(draft.title);

    final res = await saveTransaction(TransactionModel(
      userId: draft.userId,
      title: draft.title,
      description: 'Captured from ${draft.source.name}: ${draft.rawText}',
      amount: draft.amount,
      type: draft.type,
      timestamp: draft.timestamp,
      accountId: accountId,
      categoryId: overrideCategoryId ?? draft.suggestedCategoryId,
      labelIds: matchedRule?.targetLabelIds ?? const [],
      reimbursementStatus: (matchedRule?.markReimbursable ?? false)
          ? ReimbursementStatus.pending
          : ReimbursementStatus.none,
    ));

    return res.fold<Future<Either<Failure, int>>>(
      (f) async => Left(f),
      (txId) async {
      await db.update(
        'draft_transactions',
        {'status': 'confirmed'},
        where: 'id = ?',
        whereArgs: [draftId],
      );
      _dbService.notifyChange('drafts');
      return Right(txId);
    });
  }

  @override
  Future<Either<Failure, Unit>> dismissDraft(int draftId) async {
    final db = await _dbService.db;
    await db.update('draft_transactions', {'status': 'dismissed'}, where: 'id = ?', whereArgs: [draftId]);
    _dbService.notifyChange('drafts');
    return const Right(unit);
  }

  @override
  Stream<List<SmartViewModel>> watchSmartViews() => _reactiveStream(() async {
        final db = await _dbService.db;
        final int userId = await _currentUserId();
        final rows = await db.query('smart_views', where: 'user_id = ?', whereArgs: [userId]);
        return rows.map(SmartViewModel.fromMap).toList(growable: false);
      });

  @override
  Future<Either<Failure, int>> saveSmartView(SmartViewModel view) async {
    if (view.name.trim().isEmpty) return const Left(EnterValidNameFailure());
    final db = await _dbService.db;
    final int userId = view.userId == 0 ? await _currentUserId() : view.userId;
    final map = SmartViewModel(
      id: view.id,
      userId: userId,
      name: view.name.trim(),
      queryText: view.queryText,
      transactionType: view.transactionType,
      accountId: view.accountId,
      categoryId: view.categoryId,
      reimbursementOnly: view.reimbursementOnly,
      pinned: view.pinned,
    ).toMap();
    final int id = view.id == null
        ? await db.insert('smart_views', map)
        : (await db.update('smart_views', map, where: 'id = ?', whereArgs: [view.id]) > 0 ? view.id! : view.id!);
    _dbService.notifyChange('smart_views');
    return Right(id);
  }

  @override
  Future<Either<Failure, Unit>> deleteSmartView(int viewId) async {
    final db = await _dbService.db;
    await db.delete('smart_views', where: 'id = ?', whereArgs: [viewId]);
    _dbService.notifyChange('smart_views');
    return const Right(unit);
  }

  // ---------------------------------------------------------------------------
  // Isolate Analytics, CSV Import/Export, Encrypted Backup
  // ---------------------------------------------------------------------------
  @override
  Future<SpendingInsightsSummary> computeMonthlyInsights({DateTime? month}) async {
    final DateTime target = month ?? DateTime.now();
    final List<TransactionModel> all = await _loadTransactions();
    final List<Map<String, Object?>> serialized = all.map((t) {
      return {
        'type': t.type.name,
        'ms': t.timestamp.millisecondsSinceEpoch,
        'cat': t.categoryId ?? -1,
        'baseAmt': t.effectiveAnalyticsBaseAmount,
        'splits': t.splits
            .map((s) => {'cat': s.categoryId, 'amt': s.amount * t.fxRateToBase})
            .toList(growable: false),
      };
    }).toList(growable: false);

    return Isolate.run(() => _computeInsightsWorker(serialized, target.year, target.month));
  }

  static SpendingInsightsSummary _computeInsightsWorker(
    List<Map<String, Object?>> rows,
    int year,
    int month,
  ) {
    double income = 0;
    double expense = 0;
    final Map<int, double> catTotals = {};
    final Map<int, double> daily = {};

    for (final r in rows) {
      final DateTime dt = DateTime.fromMillisecondsSinceEpoch(r['ms'] as int);
      if (dt.year != year || dt.month != month) continue;
      final String type = r['type'] as String;
      final double amt = (r['baseAmt'] as num).toDouble();

      if (type == TransactionType.income.name) {
        income += amt;
      } else if (type == TransactionType.expense.name) {
        expense += amt;
        daily[dt.day] = (daily[dt.day] ?? 0.0) + amt;
        final List<dynamic> splits = r['splits'] as List<dynamic>;
        if (splits.isNotEmpty) {
          for (final s in splits) {
            final Map<String, dynamic> sm = s as Map<String, dynamic>;
            final int cid = sm['cat'] as int;
            catTotals[cid] = (catTotals[cid] ?? 0.0) + (sm['amt'] as num).toDouble();
          }
        } else {
          final int cid = r['cat'] as int;
          catTotals[cid] = (catTotals[cid] ?? 0.0) + amt;
        }
      }
    }

    final int elapsedDays = (DateTime.now().year == year && DateTime.now().month == month)
        ? DateTime.now().day.clamp(1, 31)
        : DateTime(year, month + 1, 0).day;
    final double velocity = expense / elapsedDays;

    final String insight = expense == 0
        ? 'No expenses recorded yet for this month.'
        : (income > expense
            ? 'Net positive by ${(income - expense).toStringAsFixed(0)} this month. Avg daily spend: ${velocity.toStringAsFixed(0)}.'
            : 'Spending exceeds income by ${(expense - income).toStringAsFixed(0)}. Avg daily spend: ${velocity.toStringAsFixed(0)}.');

    return SpendingInsightsSummary(
      monthIncome: income,
      monthExpense: expense,
      dailyVelocity: velocity,
      categoryTotals: catTotals,
      dailyExpenses: daily,
      topInsight: insight,
    );
  }

  @override
  Future<Either<Failure, int>> importMappedCsv({
    required List<MappedCsvRow> rows,
    required int accountId,
    required int fallbackCategoryId,
    bool skipDuplicates = true,
  }) async {
    int imported = 0;
    final int userId = await _currentUserId();
    for (final row in rows) {
      if (skipDuplicates) {
        final dups = await findPotentialDuplicates(
          amount: row.amount,
          accountId: accountId,
          timestamp: row.timestamp,
        );
        if (dups.isNotEmpty) continue;
      }
      final rule = await matchRuleForTitle(row.title);
      final res = await saveTransaction(TransactionModel(
        userId: userId,
        title: row.title,
        amount: row.amount,
        type: row.type,
        timestamp: row.timestamp,
        accountId: rule?.targetAccountId ?? accountId,
        categoryId: rule?.targetCategoryId ?? fallbackCategoryId,
        labelIds: rule?.targetLabelIds ?? const [],
        reimbursementStatus: (rule?.markReimbursable ?? false)
            ? ReimbursementStatus.pending
            : ReimbursementStatus.none,
      ));
      if (res.isRight()) imported++;
    }
    return Right(imported);
  }

  @override
  Future<Either<Failure, String>> exportTransactionsCsv() async {
    final txs = await _loadTransactions();
    final List<List<dynamic>> rows = [
      ['ID', 'Date', 'Title', 'Type', 'Amount', 'Currency', 'AccountID', 'CategoryID', 'Reimbursement', 'Notes'],
      for (final t in txs)
        [
          t.id,
          t.timestamp.toIso8601String(),
          t.title,
          t.type.name,
          t.amount,
          t.currencyCode,
          t.accountId,
          t.categoryId ?? '',
          t.reimbursementStatus.name,
          t.description,
        ],
    ];
    return Right(const ListToCsvConverter().convert(rows));
  }

  @override
  Future<Either<Failure, String>> exportJsonBackup({String? passphrase}) async {
    try {
      final db = await _dbService.db;
      const List<String> tables = [
        'users',
        'accounts',
        'categories',
        'transactions',
        'transaction_splits',
        'budgets',
        'goals',
        'loans',
        'recurring_items',
        'peoples',
        'places',
        'labels',
        'assets',
        'bill_splitters',
        'bill_participants',
        'transaction_templates',
        'categorization_rules',
        'smart_views',
        'app_settings',
      ];
      final Map<String, dynamic> dump = {'schemaVersion': 1, 'exportedAt': DateTime.now().toIso8601String()};
      for (final t in tables) {
        dump[t] = await db.query(t);
      }
      final String jsonStr = jsonEncode(dump);
      if (passphrase != null && passphrase.isNotEmpty) {
        return Right(CryptoBackupCipher.encryptJson(jsonStr, passphrase));
      }
      return Right(jsonStr);
    } catch (e) {
      return Left(BackupFailure('Export failed: $e'));
    }
  }

  @override
  Future<Either<Failure, Unit>> restoreJsonBackup(
    String rawPayload, {
    String? passphrase,
  }) async {
    try {
      String jsonText = rawPayload.trim();
      if (jsonText.contains(CryptoBackupCipher.magicHeader)) {
        if (passphrase == null || passphrase.isEmpty) {
          return const Left(BackupFailure('Passphrase required for encrypted backup'));
        }
        jsonText = CryptoBackupCipher.decryptJson(jsonText, passphrase);
      }
      final Map<String, dynamic> dump = jsonDecode(jsonText) as Map<String, dynamic>;
      final db = await _dbService.db;
      const List<String> clearOrder = [
        'transaction_splits',
        'bill_participants',
        'transactions',
        'bill_splitters',
        'budgets',
        'goals',
        'loans',
        'recurring_items',
        'transaction_templates',
        'categorization_rules',
        'draft_transactions',
        'smart_views',
        'peoples',
        'places',
        'labels',
        'assets',
        'categories',
        'accounts',
        'users',
        'app_settings',
      ];
      await db.transaction((txn) async {
        for (final t in clearOrder) {
          await txn.delete(t);
        }
        for (final t in clearOrder.reversed) {
          final List<dynamic>? rows = dump[t] as List<dynamic>?;
          if (rows == null) continue;
          for (final r in rows) {
            await txn.insert(t, Map<String, Object?>.from(r as Map));
          }
        }
      });
      _dbService.notifyChange('all');
      return const Right(unit);
    } catch (e) {
      return Left(BackupFailure('Restore failed: $e'));
    }
  }

  @override
  Future<String?> getSetting(String key) async {
    final db = await _dbService.db;
    final rows = await db.query('app_settings', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  @override
  Future<void> setSetting(String key, String value) async {
    final db = await _dbService.db;
    await db.insert(
      'app_settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _dbService.notifyChange('settings');
  }

  // ---------------------------------------------------------------------------
  // Period Helpers
  // ---------------------------------------------------------------------------
  _PeriodRange _periodRangeFor(BudgetPeriod period, DateTime ref) {
    return switch (period) {
      BudgetPeriod.daily => _PeriodRange(
          DateTime(ref.year, ref.month, ref.day),
          DateTime(ref.year, ref.month, ref.day + 1),
        ),
      BudgetPeriod.weekly => () {
          final DateTime monday = DateTime(ref.year, ref.month, ref.day - (ref.weekday - 1));
          return _PeriodRange(monday, monday.add(const Duration(days: 7)));
        }(),
      BudgetPeriod.monthly => _PeriodRange(
          DateTime(ref.year, ref.month, 1),
          DateTime(ref.year, ref.month + 1, 1),
        ),
      BudgetPeriod.yearly => _PeriodRange(
          DateTime(ref.year, 1, 1),
          DateTime(ref.year + 1, 1, 1),
        ),
    };
  }

  _PeriodRange _previousPeriodRangeFor(BudgetPeriod period, DateTime currentStart) {
    return switch (period) {
      BudgetPeriod.daily => _PeriodRange(
          currentStart.subtract(const Duration(days: 1)),
          currentStart,
        ),
      BudgetPeriod.weekly => _PeriodRange(
          currentStart.subtract(const Duration(days: 7)),
          currentStart,
        ),
      BudgetPeriod.monthly => _PeriodRange(
          DateTime(currentStart.year, currentStart.month - 1, 1),
          currentStart,
        ),
      BudgetPeriod.yearly => _PeriodRange(
          DateTime(currentStart.year - 1, 1, 1),
          currentStart,
        ),
    };
  }
}

class _PeriodRange {
  const _PeriodRange(this.start, this.end);
  final DateTime start;
  final DateTime end;
}

class _BalanceAccumulator {
  _BalanceAccumulator({required this.name, this.personId});
  final String name;
  final int? personId;
  double billOwedToMe = 0.0;
  double loanNetToMe = 0.0;
  double reimbursementOwedToMe = 0.0;
}
