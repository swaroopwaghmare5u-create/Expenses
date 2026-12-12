import 'dart:convert';
import 'package:equatable/equatable.dart';
import 'package:paisa_lite/core/enum/enums.dart';

class UserProfile extends Equatable {
  const UserProfile({
    this.id,
    required this.name,
    this.currencyCode = 'INR',
    this.isCurrent = false,
  });

  final int? id;
  final String name;
  final String currencyCode;
  final bool isCurrent;

  factory UserProfile.fromMap(Map<String, Object?> m) => UserProfile(
        id: m['id'] as int?,
        name: m['name'] as String,
        currencyCode: (m['currency_code'] as String?) ?? 'INR',
        isCurrent: (m['is_current'] as int? ?? 0) == 1,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'currency_code': currencyCode,
        'is_current': isCurrent ? 1 : 0,
      };

  @override
  List<Object?> get props => [id, name, currencyCode, isCurrent];
}

class AccountModel extends Equatable {
  const AccountModel({
    this.id,
    required this.userId,
    required this.name,
    this.bankName = '',
    this.accountType = AccountType.bank,
    this.currencyCode = 'INR',
    this.initialBalance = 0.0,
    this.computedBalance = 0.0,
    this.isDefault = false,
    this.isExcluded = false,
    this.sortOrder = 0,
    this.cardLast4,
    this.creditLimit,
    this.billingCycleDay,
    this.dueDay,
    this.colorValue = 0xFF006E1C,
    this.iconCode = 0xe040,
  });

  final int? id;
  final int userId;
  final String name;
  final String bankName;
  final AccountType accountType;
  final String currencyCode;
  final double initialBalance;
  final double computedBalance;
  final bool isDefault;
  final bool isExcluded;
  final int sortOrder;
  final String? cardLast4;
  final double? creditLimit;
  final int? billingCycleDay;
  final int? dueDay;
  final int colorValue;
  final int iconCode;

  /// For credit cards, computedBalance is negative when spent; utilization = |spent| / limit.
  double? get cardUtilizationPct {
    if (accountType != AccountType.card || creditLimit == null || creditLimit! <= 0) {
      return null;
    }
    final double used = computedBalance < 0 ? -computedBalance : 0.0;
    return ((used / creditLimit!) * 100).clamp(0.0, 999.0);
  }

  factory AccountModel.fromMap(Map<String, Object?> m, {double? balance}) =>
      AccountModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        name: m['name'] as String,
        bankName: (m['bank_name'] as String?) ?? '',
        accountType: AccountType.values.byName(
          (m['account_type'] as String?) ?? 'bank',
        ),
        currencyCode: (m['currency_code'] as String?) ?? 'INR',
        initialBalance: (m['initial_balance'] as num?)?.toDouble() ?? 0.0,
        computedBalance: balance ?? (m['initial_balance'] as num?)?.toDouble() ?? 0.0,
        isDefault: (m['is_default'] as int? ?? 0) == 1,
        isExcluded: (m['is_excluded'] as int? ?? 0) == 1,
        sortOrder: (m['sort_order'] as int?) ?? 0,
        cardLast4: m['card_last4'] as String?,
        creditLimit: (m['credit_limit'] as num?)?.toDouble(),
        billingCycleDay: m['billing_cycle_day'] as int?,
        dueDay: m['due_day'] as int?,
        colorValue: (m['color_value'] as int?) ?? 0xFF006E1C,
        iconCode: (m['icon_code'] as int?) ?? 0xe040,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'name': name,
        'bank_name': bankName,
        'account_type': accountType.name,
        'currency_code': currencyCode,
        'initial_balance': initialBalance,
        'is_default': isDefault ? 1 : 0,
        'is_excluded': isExcluded ? 1 : 0,
        'sort_order': sortOrder,
        'card_last4': cardLast4,
        'credit_limit': creditLimit,
        'billing_cycle_day': billingCycleDay,
        'due_day': dueDay,
        'color_value': colorValue,
        'icon_code': iconCode,
      };

  @override
  List<Object?> get props => [
        id,
        userId,
        name,
        bankName,
        accountType,
        currencyCode,
        initialBalance,
        computedBalance,
        isDefault,
        isExcluded,
        sortOrder,
        cardLast4,
        creditLimit,
        billingCycleDay,
        dueDay,
      ];
}

class CategoryModel extends Equatable {
  const CategoryModel({
    this.id,
    required this.userId,
    required this.name,
    this.categoryType = CategoryType.expense,
    this.parentId,
    this.iconCode = 0xe532,
    this.colorValue = 0xFFE65100,
    this.isDefault = false,
  });

  final int? id;
  final int userId;
  final String name;
  final CategoryType categoryType;
  final int? parentId;
  final int iconCode;
  final int colorValue;
  final bool isDefault;

  factory CategoryModel.fromMap(Map<String, Object?> m) => CategoryModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        name: m['name'] as String,
        categoryType: CategoryType.values.byName(
          (m['category_type'] as String?) ?? 'expense',
        ),
        parentId: m['parent_id'] as int?,
        iconCode: (m['icon_code'] as int?) ?? 0xe532,
        colorValue: (m['color_value'] as int?) ?? 0xFFE65100,
        isDefault: (m['is_default'] as int? ?? 0) == 1,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'name': name,
        'category_type': categoryType.name,
        'parent_id': parentId,
        'icon_code': iconCode,
        'color_value': colorValue,
        'is_default': isDefault ? 1 : 0,
      };

  @override
  List<Object?> get props => [id, userId, name, categoryType, parentId, iconCode, colorValue];
}

class TransactionSplitModel extends Equatable {
  const TransactionSplitModel({
    this.id,
    this.transactionId,
    required this.categoryId,
    required this.amount,
    this.note = '',
  });

  final int? id;
  final int? transactionId;
  final int categoryId;
  final double amount;
  final String note;

  factory TransactionSplitModel.fromMap(Map<String, Object?> m) =>
      TransactionSplitModel(
        id: m['id'] as int?,
        transactionId: m['transaction_id'] as int?,
        categoryId: m['category_id'] as int,
        amount: (m['amount'] as num).toDouble(),
        note: (m['note'] as String?) ?? '',
      );

  Map<String, Object?> toMap(int txId) => {
        if (id != null) 'id': id,
        'transaction_id': txId,
        'category_id': categoryId,
        'amount': amount,
        'note': note,
      };

  @override
  List<Object?> get props => [id, transactionId, categoryId, amount, note];
}

class TransactionModel extends Equatable {
  const TransactionModel({
    this.id,
    required this.userId,
    required this.title,
    this.description = '',
    required this.amount,
    this.currencyCode = 'INR',
    this.fxRateToBase = 1.0,
    required this.type,
    required this.timestamp,
    required this.accountId,
    this.toAccountId,
    this.categoryId,
    this.budgetId,
    this.goalId,
    this.loanId,
    this.personId,
    this.placeId,
    this.labelIds = const [],
    this.imagePath,
    this.reimbursementStatus = ReimbursementStatus.none,
    this.refundOfTransactionId,
    this.isReconciled = false,
    this.splits = const [],
  });

  final int? id;
  final int userId;
  final String title;
  final String description;
  final double amount;
  final String currencyCode;
  final double fxRateToBase;
  final TransactionType type;
  final DateTime timestamp;
  final int accountId;
  final int? toAccountId;
  final int? categoryId;
  final int? budgetId;
  final int? goalId;
  final int? loanId;
  final int? personId;
  final int? placeId;
  final List<int> labelIds;
  final String? imagePath;
  final ReimbursementStatus reimbursementStatus;
  final int? refundOfTransactionId;
  final bool isReconciled;
  final List<TransactionSplitModel> splits;

  double get baseAmount => amount * fxRateToBase;

  /// Effective spend counted toward budgets/analytics (0 once reimbursed).
  double get effectiveAnalyticsBaseAmount {
    if (reimbursementStatus == ReimbursementStatus.reimbursed) return 0.0;
    return baseAmount;
  }

  factory TransactionModel.fromMap(
    Map<String, Object?> m, {
    List<TransactionSplitModel> splits = const [],
  }) {
    final List<dynamic> rawLabels =
        jsonDecode((m['label_ids_json'] as String?) ?? '[]') as List<dynamic>;
    return TransactionModel(
      id: m['id'] as int?,
      userId: m['user_id'] as int,
      title: m['title'] as String,
      description: (m['description'] as String?) ?? '',
      amount: (m['amount'] as num).toDouble(),
      currencyCode: (m['currency_code'] as String?) ?? 'INR',
      fxRateToBase: (m['fx_rate_to_base'] as num?)?.toDouble() ?? 1.0,
      type: TransactionType.values.byName(m['transaction_type'] as String),
      timestamp: DateTime.fromMillisecondsSinceEpoch(m['timestamp_ms'] as int),
      accountId: m['account_id'] as int,
      toAccountId: m['to_account_id'] as int?,
      categoryId: m['category_id'] as int?,
      budgetId: m['budget_id'] as int?,
      goalId: m['goal_id'] as int?,
      loanId: m['loan_id'] as int?,
      personId: m['person_id'] as int?,
      placeId: m['place_id'] as int?,
      labelIds: rawLabels.map((e) => e as int).toList(growable: false),
      imagePath: m['image_path'] as String?,
      reimbursementStatus: ReimbursementStatus.values.byName(
        (m['reimbursement_status'] as String?) ?? 'none',
      ),
      refundOfTransactionId: m['refund_of_transaction_id'] as int?,
      isReconciled: (m['is_reconciled'] as int? ?? 0) == 1,
      splits: splits,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'title': title,
        'description': description,
        'amount': amount,
        'currency_code': currencyCode,
        'fx_rate_to_base': fxRateToBase,
        'transaction_type': type.name,
        'timestamp_ms': timestamp.millisecondsSinceEpoch,
        'account_id': accountId,
        'to_account_id': toAccountId,
        'category_id': categoryId,
        'budget_id': budgetId,
        'goal_id': goalId,
        'loan_id': loanId,
        'person_id': personId,
        'place_id': placeId,
        'label_ids_json': jsonEncode(labelIds),
        'image_path': imagePath,
        'reimbursement_status': reimbursementStatus.name,
        'refund_of_transaction_id': refundOfTransactionId,
        'is_reconciled': isReconciled ? 1 : 0,
      };

  @override
  List<Object?> get props => [
        id,
        userId,
        title,
        amount,
        currencyCode,
        fxRateToBase,
        type,
        timestamp,
        accountId,
        toAccountId,
        categoryId,
        reimbursementStatus,
        refundOfTransactionId,
        splits,
      ];
}

class BudgetModel extends Equatable {
  const BudgetModel({
    this.id,
    required this.userId,
    required this.name,
    required this.limitAmount,
    this.period = BudgetPeriod.monthly,
    this.categoryIds = const [],
    this.excludeMode = false,
    this.rolloverEnabled = false,
    this.alertThresholdPct = 85.0,
    this.colorValue = 0xFF006E1C,
  });

  final int? id;
  final int userId;
  final String name;
  final double limitAmount;
  final BudgetPeriod period;
  final List<int> categoryIds;
  final bool excludeMode;
  final bool rolloverEnabled;
  final double alertThresholdPct;
  final int colorValue;

  factory BudgetModel.fromMap(Map<String, Object?> m) {
    final List<dynamic> cats =
        jsonDecode((m['category_ids_json'] as String?) ?? '[]') as List<dynamic>;
    return BudgetModel(
      id: m['id'] as int?,
      userId: m['user_id'] as int,
      name: m['name'] as String,
      limitAmount: (m['limit_amount'] as num).toDouble(),
      period: BudgetPeriod.values.byName((m['period'] as String?) ?? 'monthly'),
      categoryIds: cats.map((e) => e as int).toList(growable: false),
      excludeMode: (m['exclude_mode'] as int? ?? 0) == 1,
      rolloverEnabled: (m['rollover_enabled'] as int? ?? 0) == 1,
      alertThresholdPct: (m['alert_threshold_pct'] as num?)?.toDouble() ?? 85.0,
      colorValue: (m['color_value'] as int?) ?? 0xFF006E1C,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'name': name,
        'limit_amount': limitAmount,
        'period': period.name,
        'category_ids_json': jsonEncode(categoryIds),
        'exclude_mode': excludeMode ? 1 : 0,
        'rollover_enabled': rolloverEnabled ? 1 : 0,
        'alert_threshold_pct': alertThresholdPct,
        'color_value': colorValue,
      };

  @override
  List<Object?> get props => [
        id,
        userId,
        name,
        limitAmount,
        period,
        categoryIds,
        excludeMode,
        rolloverEnabled,
        alertThresholdPct,
      ];
}

class BudgetStatusSnapshot extends Equatable {
  const BudgetStatusSnapshot({
    required this.budget,
    required this.spentAmount,
    required this.rolloverCarry,
    required this.effectiveLimit,
    required this.remaining,
    required this.dailySafeToSpend,
    required this.daysRemaining,
    required this.spentPct,
  });

  final BudgetModel budget;
  final double spentAmount;
  final double rolloverCarry;
  final double effectiveLimit;
  final double remaining;
  final double dailySafeToSpend;
  final int daysRemaining;
  final double spentPct;

  bool get isOverBudget => spentAmount > effectiveLimit;
  bool get isAlertTriggered => spentPct >= budget.alertThresholdPct;

  @override
  List<Object?> get props => [
        budget,
        spentAmount,
        rolloverCarry,
        effectiveLimit,
        remaining,
        dailySafeToSpend,
        daysRemaining,
        spentPct,
      ];
}

class GoalModel extends Equatable {
  const GoalModel({
    this.id,
    required this.userId,
    required this.name,
    required this.targetAmount,
    this.savedAmount = 0.0,
    this.accountId,
    this.targetDate,
    this.colorValue = 0xFF0277BD,
    this.iconCode = 0xe557,
  });

  final int? id;
  final int userId;
  final String name;
  final double targetAmount;
  final double savedAmount;
  final int? accountId;
  final DateTime? targetDate;
  final int colorValue;
  final int iconCode;

  double get progress =>
      targetAmount <= 0 ? 0.0 : (savedAmount / targetAmount).clamp(0.0, 1.0);

  factory GoalModel.fromMap(Map<String, Object?> m) => GoalModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        name: m['name'] as String,
        targetAmount: (m['target_amount'] as num).toDouble(),
        savedAmount: (m['saved_amount'] as num?)?.toDouble() ?? 0.0,
        accountId: m['account_id'] as int?,
        targetDate: m['target_date_ms'] != null
            ? DateTime.fromMillisecondsSinceEpoch(m['target_date_ms'] as int)
            : null,
        colorValue: (m['color_value'] as int?) ?? 0xFF0277BD,
        iconCode: (m['icon_code'] as int?) ?? 0xe557,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'name': name,
        'target_amount': targetAmount,
        'saved_amount': savedAmount,
        'account_id': accountId,
        'target_date_ms': targetDate?.millisecondsSinceEpoch,
        'color_value': colorValue,
        'icon_code': iconCode,
      };

  @override
  List<Object?> get props => [id, userId, name, targetAmount, savedAmount, accountId, targetDate];
}

class LoanModel extends Equatable {
  const LoanModel({
    this.id,
    required this.userId,
    this.personId,
    required this.personName,
    required this.loanType,
    required this.principalAmount,
    this.paidAmount = 0.0,
    this.dueDate,
    this.note = '',
  });

  final int? id;
  final int userId;
  final int? personId;
  final String personName;
  final LoanType loanType;
  final double principalAmount;
  final double paidAmount;
  final DateTime? dueDate;
  final String note;

  double get remainingAmount => (principalAmount - paidAmount).clamp(0.0, double.infinity);

  factory LoanModel.fromMap(Map<String, Object?> m) => LoanModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        personId: m['person_id'] as int?,
        personName: m['person_name'] as String,
        loanType: LoanType.values.byName(m['loan_type'] as String),
        principalAmount: (m['principal_amount'] as num).toDouble(),
        paidAmount: (m['paid_amount'] as num?)?.toDouble() ?? 0.0,
        dueDate: m['due_date_ms'] != null
            ? DateTime.fromMillisecondsSinceEpoch(m['due_date_ms'] as int)
            : null,
        note: (m['note'] as String?) ?? '',
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'person_id': personId,
        'person_name': personName,
        'loan_type': loanType.name,
        'principal_amount': principalAmount,
        'paid_amount': paidAmount,
        'due_date_ms': dueDate?.millisecondsSinceEpoch,
        'note': note,
      };

  @override
  List<Object?> get props => [id, userId, personId, personName, loanType, principalAmount, paidAmount];
}

class RecurringModel extends Equatable {
  const RecurringModel({
    this.id,
    required this.userId,
    required this.name,
    required this.amount,
    required this.type,
    required this.accountId,
    this.categoryId,
    this.period = RecurringPeriod.monthly,
    required this.nextDueDate,
    this.notifyEnabled = true,
    this.isActive = true,
  });

  final int? id;
  final int userId;
  final String name;
  final double amount;
  final TransactionType type;
  final int accountId;
  final int? categoryId;
  final RecurringPeriod period;
  final DateTime nextDueDate;
  final bool notifyEnabled;
  final bool isActive;

  bool get isDueNow => !nextDueDate.isAfter(DateTime.now());

  factory RecurringModel.fromMap(Map<String, Object?> m) => RecurringModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        name: m['name'] as String,
        amount: (m['amount'] as num).toDouble(),
        type: TransactionType.values.byName(m['transaction_type'] as String),
        accountId: m['account_id'] as int,
        categoryId: m['category_id'] as int?,
        period: RecurringPeriod.values.byName((m['period'] as String?) ?? 'monthly'),
        nextDueDate: DateTime.fromMillisecondsSinceEpoch(m['next_due_ms'] as int),
        notifyEnabled: (m['notify_enabled'] as int? ?? 1) == 1,
        isActive: (m['is_active'] as int? ?? 1) == 1,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'name': name,
        'amount': amount,
        'transaction_type': type.name,
        'account_id': accountId,
        'category_id': categoryId,
        'period': period.name,
        'next_due_ms': nextDueDate.millisecondsSinceEpoch,
        'notify_enabled': notifyEnabled ? 1 : 0,
        'is_active': isActive ? 1 : 0,
      };

  @override
  List<Object?> get props => [id, userId, name, amount, type, period, nextDueDate, isActive];
}

class PersonModel extends Equatable {
  const PersonModel({this.id, required this.userId, required this.name, this.upiId = '', this.phone = ''});

  final int? id;
  final int userId;
  final String name;
  final String upiId;
  final String phone;

  factory PersonModel.fromMap(Map<String, Object?> m) => PersonModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        name: m['name'] as String,
        upiId: (m['upi_id'] as String?) ?? '',
        phone: (m['phone'] as String?) ?? '',
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'name': name,
        'upi_id': upiId,
        'phone': phone,
      };

  @override
  List<Object?> get props => [id, userId, name, upiId, phone];
}

class PlaceModel extends Equatable {
  const PlaceModel({this.id, required this.userId, required this.name});

  final int? id;
  final int userId;
  final String name;

  factory PlaceModel.fromMap(Map<String, Object?> m) =>
      PlaceModel(id: m['id'] as int?, userId: m['user_id'] as int, name: m['name'] as String);

  Map<String, Object?> toMap() => {if (id != null) 'id': id, 'user_id': userId, 'name': name};

  @override
  List<Object?> get props => [id, userId, name];
}

class LabelModel extends Equatable {
  const LabelModel({this.id, required this.userId, required this.name, this.colorValue = 0xFF006E1C});

  final int? id;
  final int userId;
  final String name;
  final int colorValue;

  factory LabelModel.fromMap(Map<String, Object?> m) => LabelModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        name: m['name'] as String,
        colorValue: (m['color_value'] as int?) ?? 0xFF006E1C,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'name': name,
        'color_value': colorValue,
      };

  @override
  List<Object?> get props => [id, userId, name, colorValue];
}

class AssetModel extends Equatable {
  const AssetModel({
    this.id,
    required this.userId,
    required this.name,
    required this.assetType,
    required this.investedAmount,
    required this.currentValue,
    this.note = '',
  });

  final int? id;
  final int userId;
  final String name;
  final AssetType assetType;
  final double investedAmount;
  final double currentValue;
  final String note;

  factory AssetModel.fromMap(Map<String, Object?> m) => AssetModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        name: m['name'] as String,
        assetType: AssetType.values.byName(m['asset_type'] as String),
        investedAmount: (m['invested_amount'] as num).toDouble(),
        currentValue: (m['current_value'] as num).toDouble(),
        note: (m['note'] as String?) ?? '',
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'name': name,
        'asset_type': assetType.name,
        'invested_amount': investedAmount,
        'current_value': currentValue,
        'note': note,
      };

  @override
  List<Object?> get props => [id, userId, name, assetType, investedAmount, currentValue];
}

class BillParticipantModel extends Equatable {
  const BillParticipantModel({
    this.id,
    this.billId,
    this.personId,
    required this.personName,
    required this.shareAmount,
    this.isSettled = false,
  });

  final int? id;
  final int? billId;
  final int? personId;
  final String personName;
  final double shareAmount;
  final bool isSettled;

  factory BillParticipantModel.fromMap(Map<String, Object?> m) => BillParticipantModel(
        id: m['id'] as int?,
        billId: m['bill_id'] as int?,
        personId: m['person_id'] as int?,
        personName: m['person_name'] as String,
        shareAmount: (m['share_amount'] as num).toDouble(),
        isSettled: (m['is_settled'] as int? ?? 0) == 1,
      );

  Map<String, Object?> toMap(int parentBillId) => {
        if (id != null) 'id': id,
        'bill_id': parentBillId,
        'person_id': personId,
        'person_name': personName,
        'share_amount': shareAmount,
        'is_settled': isSettled ? 1 : 0,
      };

  @override
  List<Object?> get props => [id, billId, personId, personName, shareAmount, isSettled];
}

class BillSplitterModel extends Equatable {
  const BillSplitterModel({
    this.id,
    required this.userId,
    required this.title,
    required this.totalAmount,
    required this.createdAt,
    this.paidByMe = true,
    this.payerPersonId,
    this.participants = const [],
  });

  final int? id;
  final int userId;
  final String title;
  final double totalAmount;
  final DateTime createdAt;
  final bool paidByMe;
  final int? payerPersonId;
  final List<BillParticipantModel> participants;

  factory BillSplitterModel.fromMap(
    Map<String, Object?> m, {
    List<BillParticipantModel> participants = const [],
  }) =>
      BillSplitterModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        title: m['title'] as String,
        totalAmount: (m['total_amount'] as num).toDouble(),
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_ms'] as int),
        paidByMe: (m['paid_by_me'] as int? ?? 1) == 1,
        payerPersonId: m['payer_person_id'] as int?,
        participants: participants,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'title': title,
        'total_amount': totalAmount,
        'created_ms': createdAt.millisecondsSinceEpoch,
        'paid_by_me': paidByMe ? 1 : 0,
        'payer_person_id': payerPersonId,
      };

  @override
  List<Object?> get props => [id, userId, title, totalAmount, createdAt, participants];
}

/// Unified Who Owes Whom balance combining Bill Splitter + Loans + Reimbursements.
class PersonNetBalance extends Equatable {
  const PersonNetBalance({
    required this.personName,
    this.personId,
    required this.billOwedToMe,
    required this.loanNetToMe,
    required this.reimbursementOwedToMe,
  });

  final String personName;
  final int? personId;
  final double billOwedToMe;
  final double loanNetToMe;
  final double reimbursementOwedToMe;

  double get netAmountToMe => billOwedToMe + loanNetToMe + reimbursementOwedToMe;

  @override
  List<Object?> get props => [personName, personId, billOwedToMe, loanNetToMe, reimbursementOwedToMe];
}

class TransactionTemplateModel extends Equatable {
  const TransactionTemplateModel({
    this.id,
    required this.userId,
    required this.name,
    required this.title,
    required this.amount,
    required this.type,
    required this.accountId,
    this.categoryId,
    this.labelIds = const [],
    this.usageCount = 0,
  });

  final int? id;
  final int userId;
  final String name;
  final String title;
  final double amount;
  final TransactionType type;
  final int accountId;
  final int? categoryId;
  final List<int> labelIds;
  final int usageCount;

  factory TransactionTemplateModel.fromMap(Map<String, Object?> m) {
    final List<dynamic> labels =
        jsonDecode((m['label_ids_json'] as String?) ?? '[]') as List<dynamic>;
    return TransactionTemplateModel(
      id: m['id'] as int?,
      userId: m['user_id'] as int,
      name: m['name'] as String,
      title: m['title'] as String,
      amount: (m['amount'] as num).toDouble(),
      type: TransactionType.values.byName(m['transaction_type'] as String),
      accountId: m['account_id'] as int,
      categoryId: m['category_id'] as int?,
      labelIds: labels.map((e) => e as int).toList(growable: false),
      usageCount: (m['usage_count'] as int?) ?? 0,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'name': name,
        'title': title,
        'amount': amount,
        'transaction_type': type.name,
        'account_id': accountId,
        'category_id': categoryId,
        'label_ids_json': jsonEncode(labelIds),
        'usage_count': usageCount,
      };

  @override
  List<Object?> get props => [id, userId, name, title, amount, type, accountId, categoryId, usageCount];
}

class CategorizationRuleModel extends Equatable {
  const CategorizationRuleModel({
    this.id,
    required this.userId,
    required this.pattern,
    this.matchType = MatchRuleType.contains,
    this.targetCategoryId,
    this.targetAccountId,
    this.targetLabelIds = const [],
    this.markReimbursable = false,
    this.priority = 100,
  });

  final int? id;
  final int userId;
  final String pattern;
  final MatchRuleType matchType;
  final int? targetCategoryId;
  final int? targetAccountId;
  final List<int> targetLabelIds;
  final bool markReimbursable;
  final int priority;

  bool matches(String input) {
    final String candidate = input.trim();
    if (candidate.isEmpty || pattern.trim().isEmpty) return false;
    return switch (matchType) {
      MatchRuleType.contains => candidate.toLowerCase().contains(pattern.toLowerCase()),
      MatchRuleType.startsWith => candidate.toLowerCase().startsWith(pattern.toLowerCase()),
      MatchRuleType.regex => RegExp(pattern, caseSensitive: false).hasMatch(candidate),
    };
  }

  factory CategorizationRuleModel.fromMap(Map<String, Object?> m) {
    final List<dynamic> labels =
        jsonDecode((m['target_label_ids_json'] as String?) ?? '[]') as List<dynamic>;
    return CategorizationRuleModel(
      id: m['id'] as int?,
      userId: m['user_id'] as int,
      pattern: m['pattern'] as String,
      matchType: MatchRuleType.values.byName((m['match_type'] as String?) ?? 'contains'),
      targetCategoryId: m['target_category_id'] as int?,
      targetAccountId: m['target_account_id'] as int?,
      targetLabelIds: labels.map((e) => e as int).toList(growable: false),
      markReimbursable: (m['mark_reimbursable'] as int? ?? 0) == 1,
      priority: (m['priority'] as int?) ?? 100,
    );
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'pattern': pattern,
        'match_type': matchType.name,
        'target_category_id': targetCategoryId,
        'target_account_id': targetAccountId,
        'target_label_ids_json': jsonEncode(targetLabelIds),
        'mark_reimbursable': markReimbursable ? 1 : 0,
        'priority': priority,
      };

  @override
  List<Object?> get props => [id, userId, pattern, matchType, targetCategoryId, targetAccountId, priority];
}

class DraftTransactionModel extends Equatable {
  const DraftTransactionModel({
    this.id,
    required this.userId,
    required this.rawText,
    required this.source,
    required this.title,
    required this.amount,
    required this.type,
    this.suggestedAccountId,
    this.suggestedCategoryId,
    required this.timestamp,
    this.status = 'pending',
  });

  final int? id;
  final int userId;
  final String rawText;
  final DraftSource source;
  final String title;
  final double amount;
  final TransactionType type;
  final int? suggestedAccountId;
  final int? suggestedCategoryId;
  final DateTime timestamp;
  final String status;

  factory DraftTransactionModel.fromMap(Map<String, Object?> m) => DraftTransactionModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        rawText: m['raw_text'] as String,
        source: DraftSource.values.byName((m['source'] as String?) ?? 'manualPaste'),
        title: m['title'] as String,
        amount: (m['amount'] as num).toDouble(),
        type: TransactionType.values.byName(m['transaction_type'] as String),
        suggestedAccountId: m['suggested_account_id'] as int?,
        suggestedCategoryId: m['suggested_category_id'] as int?,
        timestamp: DateTime.fromMillisecondsSinceEpoch(m['timestamp_ms'] as int),
        status: (m['status'] as String?) ?? 'pending',
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'raw_text': rawText,
        'source': source.name,
        'title': title,
        'amount': amount,
        'transaction_type': type.name,
        'suggested_account_id': suggestedAccountId,
        'suggested_category_id': suggestedCategoryId,
        'timestamp_ms': timestamp.millisecondsSinceEpoch,
        'status': status,
      };

  @override
  List<Object?> get props => [id, userId, rawText, title, amount, type, status];
}

class SmartViewModel extends Equatable {
  const SmartViewModel({
    this.id,
    required this.userId,
    required this.name,
    this.queryText = '',
    this.transactionType,
    this.accountId,
    this.categoryId,
    this.reimbursementOnly = false,
    this.pinned = true,
  });

  final int? id;
  final int userId;
  final String name;
  final String queryText;
  final TransactionType? transactionType;
  final int? accountId;
  final int? categoryId;
  final bool reimbursementOnly;
  final bool pinned;

  factory SmartViewModel.fromMap(Map<String, Object?> m) => SmartViewModel(
        id: m['id'] as int?,
        userId: m['user_id'] as int,
        name: m['name'] as String,
        queryText: (m['query_text'] as String?) ?? '',
        transactionType: m['transaction_type'] != null
            ? TransactionType.values.byName(m['transaction_type'] as String)
            : null,
        accountId: m['account_id'] as int?,
        categoryId: m['category_id'] as int?,
        reimbursementOnly: (m['reimbursement_only'] as int? ?? 0) == 1,
        pinned: (m['pinned'] as int? ?? 1) == 1,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'user_id': userId,
        'name': name,
        'query_text': queryText,
        'transaction_type': transactionType?.name,
        'account_id': accountId,
        'category_id': categoryId,
        'reimbursement_only': reimbursementOnly ? 1 : 0,
        'pinned': pinned ? 1 : 0,
      };

  @override
  List<Object?> get props => [id, userId, name, queryText, transactionType, accountId, categoryId, reimbursementOnly];
}

class SpendingInsightsSummary extends Equatable {
  const SpendingInsightsSummary({
    required this.monthIncome,
    required this.monthExpense,
    required this.dailyVelocity,
    required this.categoryTotals,
    required this.dailyExpenses,
    required this.topInsight,
  });

  final double monthIncome;
  final double monthExpense;
  final double dailyVelocity;
  final Map<int, double> categoryTotals;
  final Map<int, double> dailyExpenses;
  final String topInsight;

  @override
  List<Object?> get props => [monthIncome, monthExpense, dailyVelocity, categoryTotals, dailyExpenses, topInsight];
}
