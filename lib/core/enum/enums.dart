enum TransactionType {
  expense,
  income,
  transfer;

  String get label => switch (this) {
        TransactionType.expense => 'Expense',
        TransactionType.income => 'Income',
        TransactionType.transfer => 'Transfer',
      };
}

enum AccountType {
  cash,
  bank,
  card,
  wallet,
  savings;

  String get label => switch (this) {
        AccountType.cash => 'Cash',
        AccountType.bank => 'Bank',
        AccountType.card => 'Credit Card',
        AccountType.wallet => 'UPI / Wallet',
        AccountType.savings => 'Savings',
      };
}

enum CategoryType {
  expense,
  income,
  both;
}

enum BudgetPeriod {
  daily,
  weekly,
  monthly,
  yearly;

  String get label => switch (this) {
        BudgetPeriod.daily => 'Daily',
        BudgetPeriod.weekly => 'Weekly',
        BudgetPeriod.monthly => 'Monthly',
        BudgetPeriod.yearly => 'Yearly',
      };
}

enum RecurringPeriod {
  daily,
  weekly,
  monthly,
  yearly;

  String get label => switch (this) {
        RecurringPeriod.daily => 'Daily',
        RecurringPeriod.weekly => 'Weekly',
        RecurringPeriod.monthly => 'Monthly',
        RecurringPeriod.yearly => 'Yearly',
      };

  DateTime nextOccurrence(DateTime from) => switch (this) {
        RecurringPeriod.daily => from.add(const Duration(days: 1)),
        RecurringPeriod.weekly => from.add(const Duration(days: 7)),
        RecurringPeriod.monthly => DateTime(
            from.year,
            from.month + 1,
            from.day,
            from.hour,
            from.minute,
          ),
        RecurringPeriod.yearly => DateTime(
            from.year + 1,
            from.month,
            from.day,
            from.hour,
            from.minute,
          ),
      };
}

enum LoanType {
  borrowed,
  lent;

  String get label => this == LoanType.lent ? 'Lent (To Receive)' : 'Borrowed (To Pay)';
}

enum ReimbursementStatus {
  none,
  pending,
  reimbursed;

  String get label => switch (this) {
        ReimbursementStatus.none => 'Normal',
        ReimbursementStatus.pending => 'Pending Reimbursement',
        ReimbursementStatus.reimbursed => 'Reimbursed',
      };
}

enum DraftSource {
  sms,
  notification,
  ocr,
  manualPaste;
}

enum MatchRuleType {
  contains,
  startsWith,
  regex;
}

enum AssetType {
  gold,
  equity,
  mutualFund,
  fixedDeposit,
  realEstate,
  crypto,
  other;

  String get label => switch (this) {
        AssetType.gold => 'Gold',
        AssetType.equity => 'Stocks',
        AssetType.mutualFund => 'Mutual Funds',
        AssetType.fixedDeposit => 'Fixed Deposit',
        AssetType.realEstate => 'Real Estate',
        AssetType.crypto => 'Crypto',
        AssetType.other => 'Other',
      };
}
