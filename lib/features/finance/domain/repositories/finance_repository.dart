import 'package:dartz/dartz.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/error/failures.dart';
import 'package:paisa_lite/core/services/csv_smart_mapper.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';

abstract class FinanceRepository {
  Future<void> init();

  // Users
  Stream<List<UserProfile>> watchUsers();
  Future<UserProfile> getCurrentUser();
  Future<Either<Failure, int>> saveUser(UserProfile user);
  Future<Either<Failure, Unit>> switchUser(int userId);

  // Accounts & Reconciliation
  Stream<List<AccountModel>> watchAccounts();
  Future<Either<Failure, int>> saveAccount(AccountModel account);
  Future<Either<Failure, Unit>> deleteAccount(int accountId);
  Future<Either<Failure, int>> reconcileAccountBalance({
    required int accountId,
    required double actualBalance,
  });

  // Categories
  Stream<List<CategoryModel>> watchCategories();
  Future<Either<Failure, int>> saveCategory(CategoryModel category);
  Future<Either<Failure, Unit>> deleteCategory(int categoryId);

  // Transactions, Splits, Reimbursements, Duplicates
  Stream<List<TransactionModel>> watchTransactions();
  Future<List<TransactionModel>> findPotentialDuplicates({
    required double amount,
    required int accountId,
    required DateTime timestamp,
    int? excludeId,
  });
  Future<Either<Failure, int>> saveTransaction(TransactionModel tx);
  Future<Either<Failure, Unit>> deleteTransaction(int txId);
  Future<Either<Failure, int>> linkRefund({
    required int originalTxId,
    required double refundAmount,
    required int accountId,
  });

  // Budgets & Safe-to-Spend
  Stream<List<BudgetStatusSnapshot>> watchBudgetSnapshots();
  Future<Either<Failure, int>> saveBudget(BudgetModel budget);
  Future<Either<Failure, Unit>> deleteBudget(int budgetId);

  // Goals, Loans, Recurring
  Stream<List<GoalModel>> watchGoals();
  Future<Either<Failure, int>> saveGoal(GoalModel goal);
  Future<Either<Failure, Unit>> deleteGoal(int goalId);

  Stream<List<LoanModel>> watchLoans();
  Future<Either<Failure, int>> saveLoan(LoanModel loan);
  Future<Either<Failure, Unit>> deleteLoan(int loanId);

  Stream<List<RecurringModel>> watchRecurring();
  Future<Either<Failure, int>> saveRecurring(RecurringModel item);
  Future<Either<Failure, int>> logRecurringPayment(int recurringId);
  Future<Either<Failure, Unit>> deleteRecurring(int recurringId);

  // People, Places, Labels, Assets, Bill Splitter & Who Owes Whom
  Stream<List<PersonModel>> watchPeople();
  Future<Either<Failure, int>> savePerson(PersonModel person);

  Stream<List<PlaceModel>> watchPlaces();
  Future<Either<Failure, int>> savePlace(PlaceModel place);

  Stream<List<LabelModel>> watchLabels();
  Future<Either<Failure, int>> saveLabel(LabelModel label);

  Stream<List<AssetModel>> watchAssets();
  Future<Either<Failure, int>> saveAsset(AssetModel asset);
  Future<Either<Failure, Unit>> deleteAsset(int assetId);

  Stream<List<BillSplitterModel>> watchBills();
  Future<Either<Failure, int>> saveBill(BillSplitterModel bill);
  Future<Either<Failure, Unit>> toggleParticipantSettled(int participantId, bool settled);
  Stream<List<PersonNetBalance>> watchPersonNetBalances();

  // Quick Templates, Smart Rules, Draft Auto-Capture, Smart Views
  Stream<List<TransactionTemplateModel>> watchTemplates();
  Future<Either<Failure, int>> saveTemplate(TransactionTemplateModel template);
  Future<Either<Failure, int>> applyTemplate(int templateId, {double? overrideAmount});
  Future<Either<Failure, Unit>> deleteTemplate(int templateId);

  Stream<List<CategorizationRuleModel>> watchRules();
  Future<Either<Failure, int>> saveRule(CategorizationRuleModel rule);
  Future<Either<Failure, Unit>> deleteRule(int ruleId);
  Future<CategorizationRuleModel?> matchRuleForTitle(String title);

  Stream<List<DraftTransactionModel>> watchPendingDrafts();
  Future<Either<Failure, int>> ingestRawAlert({
    required String rawText,
    required DraftSource source,
  });
  Future<Either<Failure, int>> confirmDraft({
    required int draftId,
    int? overrideAccountId,
    int? overrideCategoryId,
  });
  Future<Either<Failure, Unit>> dismissDraft(int draftId);

  Stream<List<SmartViewModel>> watchSmartViews();
  Future<Either<Failure, int>> saveSmartView(SmartViewModel view);
  Future<Either<Failure, Unit>> deleteSmartView(int viewId);

  // Analytics, CSV Import/Export, Encrypted Backup
  Future<SpendingInsightsSummary> computeMonthlyInsights({DateTime? month});
  Future<Either<Failure, int>> importMappedCsv({
    required List<MappedCsvRow> rows,
    required int accountId,
    required int fallbackCategoryId,
    bool skipDuplicates = true,
  });
  Future<Either<Failure, String>> exportTransactionsCsv();
  Future<Either<Failure, String>> exportJsonBackup({String? passphrase});
  Future<Either<Failure, Unit>> restoreJsonBackup(String rawPayload, {String? passphrase});

  // Settings (zero-telemetry, local preferences)
  Future<String?> getSetting(String key);
  Future<void> setSetting(String key, String value);
}
