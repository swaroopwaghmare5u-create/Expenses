import 'dart:async';

import 'package:collection/collection.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/services/csv_smart_mapper.dart';
import 'package:paisa_lite/core/services/notification_service.dart';
import 'package:paisa_lite/core/utils/nl_transaction_parser.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/domain/repositories/finance_repository.dart';
import 'package:paisa_theme/paisa_theme.dart';

class AppState extends Equatable {
  const AppState({
    this.isLoading = true,
    this.themeMode = AppThemeSurfaceMode.amoledBlack,
    this.useDynamicColor = true,
    this.seedColorValue = 0xFF006E1C,
    this.hideBalances = false,
    this.biometricEnabled = false,
    this.dailyDigestEnabled = false,
    this.budgetAlertsEnabled = true,
    this.reduceMotion = false,
    this.users = const [],
    this.currentUser,
    this.accounts = const [],
    this.categories = const [],
    this.transactions = const [],
    this.budgets = const [],
    this.goals = const [],
    this.loans = const [],
    this.recurring = const [],
    this.people = const [],
    this.places = const [],
    this.labels = const [],
    this.assets = const [],
    this.bills = const [],
    this.personBalances = const [],
    this.templates = const [],
    this.rules = const [],
    this.pendingDrafts = const [],
    this.smartViews = const [],
    this.monthlyInsights,
  });

  final bool isLoading;
  final AppThemeSurfaceMode themeMode;
  final bool useDynamicColor;
  final int seedColorValue;
  final bool hideBalances;
  final bool biometricEnabled;
  final bool dailyDigestEnabled;
  final bool budgetAlertsEnabled;
  final bool reduceMotion;
  final List<UserProfile> users;
  final UserProfile? currentUser;
  final List<AccountModel> accounts;
  final List<CategoryModel> categories;
  final List<TransactionModel> transactions;
  final List<BudgetStatusSnapshot> budgets;
  final List<GoalModel> goals;
  final List<LoanModel> loans;
  final List<RecurringModel> recurring;
  final List<PersonModel> people;
  final List<PlaceModel> places;
  final List<LabelModel> labels;
  final List<AssetModel> assets;
  final List<BillSplitterModel> bills;
  final List<PersonNetBalance> personBalances;
  final List<TransactionTemplateModel> templates;
  final List<CategorizationRuleModel> rules;
  final List<DraftTransactionModel> pendingDrafts;
  final List<SmartViewModel> smartViews;
  final SpendingInsightsSummary? monthlyInsights;

  double get netWorth {
    final double acctTotal = accounts
        .where((a) => !a.isExcluded)
        .fold(0.0, (s, a) => s + a.computedBalance);
    final double assetTotal = assets.fold(0.0, (s, a) => s + a.currentValue);
    return acctTotal + assetTotal;
  }

  double get totalDailySafeToSpend {
    if (budgets.isEmpty) return 0.0;
    return budgets.fold(0.0, (s, b) => s + b.dailySafeToSpend);
  }

  AppState copyWith({
    bool? isLoading,
    AppThemeSurfaceMode? themeMode,
    bool? useDynamicColor,
    int? seedColorValue,
    bool? hideBalances,
    bool? biometricEnabled,
    bool? dailyDigestEnabled,
    bool? budgetAlertsEnabled,
    bool? reduceMotion,
    List<UserProfile>? users,
    UserProfile? currentUser,
    List<AccountModel>? accounts,
    List<CategoryModel>? categories,
    List<TransactionModel>? transactions,
    List<BudgetStatusSnapshot>? budgets,
    List<GoalModel>? goals,
    List<LoanModel>? loans,
    List<RecurringModel>? recurring,
    List<PersonModel>? people,
    List<PlaceModel>? places,
    List<LabelModel>? labels,
    List<AssetModel>? assets,
    List<BillSplitterModel>? bills,
    List<PersonNetBalance>? personBalances,
    List<TransactionTemplateModel>? templates,
    List<CategorizationRuleModel>? rules,
    List<DraftTransactionModel>? pendingDrafts,
    List<SmartViewModel>? smartViews,
    SpendingInsightsSummary? monthlyInsights,
  }) =>
      AppState(
        isLoading: isLoading ?? this.isLoading,
        themeMode: themeMode ?? this.themeMode,
        useDynamicColor: useDynamicColor ?? this.useDynamicColor,
        seedColorValue: seedColorValue ?? this.seedColorValue,
        hideBalances: hideBalances ?? this.hideBalances,
        biometricEnabled: biometricEnabled ?? this.biometricEnabled,
        dailyDigestEnabled: dailyDigestEnabled ?? this.dailyDigestEnabled,
        budgetAlertsEnabled: budgetAlertsEnabled ?? this.budgetAlertsEnabled,
        reduceMotion: reduceMotion ?? this.reduceMotion,
        users: users ?? this.users,
        currentUser: currentUser ?? this.currentUser,
        accounts: accounts ?? this.accounts,
        categories: categories ?? this.categories,
        transactions: transactions ?? this.transactions,
        budgets: budgets ?? this.budgets,
        goals: goals ?? this.goals,
        loans: loans ?? this.loans,
        recurring: recurring ?? this.recurring,
        people: people ?? this.people,
        places: places ?? this.places,
        labels: labels ?? this.labels,
        assets: assets ?? this.assets,
        bills: bills ?? this.bills,
        personBalances: personBalances ?? this.personBalances,
        templates: templates ?? this.templates,
        rules: rules ?? this.rules,
        pendingDrafts: pendingDrafts ?? this.pendingDrafts,
        smartViews: smartViews ?? this.smartViews,
        monthlyInsights: monthlyInsights ?? this.monthlyInsights,
      );

  @override
  List<Object?> get props => [
        isLoading,
        themeMode,
        useDynamicColor,
        seedColorValue,
        hideBalances,
        biometricEnabled,
        dailyDigestEnabled,
        budgetAlertsEnabled,
        reduceMotion,
        users,
        currentUser,
        accounts,
        categories,
        transactions,
        budgets,
        goals,
        loans,
        recurring,
        people,
        places,
        labels,
        assets,
        bills,
        personBalances,
        templates,
        rules,
        pendingDrafts,
        smartViews,
        monthlyInsights,
      ];
}

class AppCubit extends Cubit<AppState> {
  AppCubit({
    required FinanceRepository repo,
    required NotificationService notifications,
  })  : _repo = repo,
        _notifications = notifications,
        super(const AppState()) {
    _bindStreams();
  }

  final FinanceRepository _repo;
  final NotificationService _notifications;
  final List<StreamSubscription<dynamic>> _subs = [];

  Future<void> _bindStreams() async {
    final String? themeStr = await _repo.getSetting('theme_mode');
    final String? dynStr = await _repo.getSetting('use_dynamic_color');
    final String? bioStr = await _repo.getSetting('biometric_enabled');
    final String? digestStr = await _repo.getSetting('daily_digest_enabled');
    final String? alertStr = await _repo.getSetting('budget_alerts_enabled');
    final String? motionStr = await _repo.getSetting('reduce_motion');
    final UserProfile current = await _repo.getCurrentUser();

    emit(state.copyWith(
      isLoading: false,
      currentUser: current,
      themeMode: themeStr != null
          ? AppThemeSurfaceMode.values.byName(themeStr)
          : AppThemeSurfaceMode.amoledBlack,
      useDynamicColor: dynStr != 'false',
      biometricEnabled: bioStr == 'true',
      dailyDigestEnabled: digestStr == 'true',
      budgetAlertsEnabled: alertStr != 'false',
      reduceMotion: motionStr == 'true',
    ));

    _subs.add(_repo.watchUsers().listen((v) async {
      final cur = await _repo.getCurrentUser();
      emit(state.copyWith(users: v, currentUser: cur));
    }));
    _subs.add(_repo.watchAccounts().listen((v) => emit(state.copyWith(accounts: v))));
    _subs.add(_repo.watchCategories().listen((v) => emit(state.copyWith(categories: v))));
    _subs.add(_repo.watchTransactions().listen((v) async {
      final insights = await _repo.computeMonthlyInsights();
      emit(state.copyWith(transactions: v, monthlyInsights: insights));
    }));
    _subs.add(_repo.watchBudgetSnapshots().listen((v) => emit(state.copyWith(budgets: v))));
    _subs.add(_repo.watchGoals().listen((v) => emit(state.copyWith(goals: v))));
    _subs.add(_repo.watchLoans().listen((v) => emit(state.copyWith(loans: v))));
    _subs.add(_repo.watchRecurring().listen((v) => emit(state.copyWith(recurring: v))));
    _subs.add(_repo.watchPeople().listen((v) => emit(state.copyWith(people: v))));
    _subs.add(_repo.watchPlaces().listen((v) => emit(state.copyWith(places: v))));
    _subs.add(_repo.watchLabels().listen((v) => emit(state.copyWith(labels: v))));
    _subs.add(_repo.watchAssets().listen((v) => emit(state.copyWith(assets: v))));
    _subs.add(_repo.watchBills().listen((v) => emit(state.copyWith(bills: v))));
    _subs.add(_repo.watchPersonNetBalances().listen((v) => emit(state.copyWith(personBalances: v))));
    _subs.add(_repo.watchTemplates().listen((v) => emit(state.copyWith(templates: v))));
    _subs.add(_repo.watchRules().listen((v) => emit(state.copyWith(rules: v))));
    _subs.add(_repo.watchPendingDrafts().listen((v) => emit(state.copyWith(pendingDrafts: v))));
    _subs.add(_repo.watchSmartViews().listen((v) => emit(state.copyWith(smartViews: v))));
  }

  // Preferences
  Future<void> setThemeMode(AppThemeSurfaceMode mode) async {
    emit(state.copyWith(themeMode: mode));
    await _repo.setSetting('theme_mode', mode.name);
  }

  Future<void> setUseDynamicColor(bool value) async {
    emit(state.copyWith(useDynamicColor: value));
    await _repo.setSetting('use_dynamic_color', '$value');
  }

  Future<void> toggleHideBalances() async {
    emit(state.copyWith(hideBalances: !state.hideBalances));
  }

  Future<void> setBiometricEnabled(bool value) async {
    emit(state.copyWith(biometricEnabled: value));
    await _repo.setSetting('biometric_enabled', '$value');
  }

  Future<void> setReduceMotion(bool value) async {
    emit(state.copyWith(reduceMotion: value));
    await _repo.setSetting('reduce_motion', '$value');
  }

  Future<void> setBudgetAlertsEnabled(bool value) async {
    emit(state.copyWith(budgetAlertsEnabled: value));
    await _repo.setSetting('budget_alerts_enabled', '$value');
  }

  Future<void> setDailyDigestEnabled(bool value) async {
    emit(state.copyWith(dailyDigestEnabled: value));
    await _repo.setSetting('daily_digest_enabled', '$value');
    if (value) {
      final double safe = state.totalDailySafeToSpend;
      await _notifications.scheduleDailyDigest(
        hour: 21,
        minute: 0,
        summaryBody: safe > 0
            ? 'Review today\'s spending. Daily safe-to-spend: ${safe.toStringAsFixed(0)}'
            : 'Take 10 seconds to review today\'s expenses in Paisa Lite.',
      );
    } else {
      await _notifications.cancelNotification(9001);
    }
  }

  // Quick Natural-Language Add
  Future<String?> quickAddFromText(String rawText) async {
    final ParsedQuickTransaction? parsed = NlTransactionParser.parse(rawText);
    if (parsed == null) {
      return 'Could not parse input. Try e.g. "250 lunch gpay #office"';
    }

    int? accountId = state.accounts
        .where((a) =>
            parsed.accountHint != null &&
            (a.name.toLowerCase().contains(parsed.accountHint!.toLowerCase()) ||
                a.bankName.toLowerCase().contains(parsed.accountHint!.toLowerCase()) ||
                a.accountType.name == parsed.accountHint!.toLowerCase()))
        .firstOrNull
        ?.id;
    accountId ??= state.accounts.where((a) => a.isDefault).firstOrNull?.id ??
        state.accounts.firstOrNull?.id;
    if (accountId == null) return 'Create an account first';

    final CategorizationRuleModel? rule = await _repo.matchRuleForTitle(parsed.title);
    int? personId;
    if (parsed.personHint != null) {
      final existingPerson = state.people
          .where((p) => p.name.toLowerCase() == parsed.personHint!.toLowerCase())
          .firstOrNull;
      if (existingPerson != null) {
        personId = existingPerson.id;
      } else {
        final created = await _repo.savePerson(
          PersonModel(userId: state.currentUser?.id ?? 1, name: parsed.personHint!),
        );
        personId = created.fold((_) => null, (id) => id);
      }
    }

    final List<int> labelIds = [];
    for (final tag in parsed.tags) {
      final existing = state.labels
          .where((l) => l.name.toLowerCase() == tag.toLowerCase())
          .firstOrNull;
      if (existing?.id != null) {
        labelIds.add(existing!.id!);
      } else {
        final res = await _repo.saveLabel(
          LabelModel(userId: state.currentUser?.id ?? 1, name: tag),
        );
        res.fold((_) {}, (id) => labelIds.add(id));
      }
    }

    final res = await _repo.saveTransaction(TransactionModel(
      userId: state.currentUser?.id ?? 1,
      title: parsed.title,
      amount: parsed.amount,
      type: parsed.type,
      timestamp: DateTime.now(),
      accountId: rule?.targetAccountId ?? accountId,
      categoryId: rule?.targetCategoryId ?? state.categories.firstOrNull?.id,
      personId: personId,
      labelIds: {...labelIds, ...?rule?.targetLabelIds}.toList(),
      reimbursementStatus: (parsed.isReimbursable || (rule?.markReimbursable ?? false))
          ? ReimbursementStatus.pending
          : ReimbursementStatus.none,
    ));

    return res.fold((f) => f.message, (_) => null);
  }

  // Direct Repository Pass-throughs
  FinanceRepository get repo => _repo;

  Future<String?> applyTemplate(int templateId, {double? overrideAmount}) async {
    final res = await _repo.applyTemplate(templateId, overrideAmount: overrideAmount);
    return res.fold((f) => f.message, (_) => null);
  }

  Future<String?> ingestRawAlert(String rawText, DraftSource source) async {
    final res = await _repo.ingestRawAlert(rawText: rawText, source: source);
    return res.fold((f) => f.message, (_) => null);
  }

  Future<String?> confirmDraft(int draftId, {int? accountId, int? categoryId}) async {
    final res = await _repo.confirmDraft(
      draftId: draftId,
      overrideAccountId: accountId,
      overrideCategoryId: categoryId,
    );
    return res.fold((f) => f.message, (_) => null);
  }

  Future<void> dismissDraft(int draftId) => _repo.dismissDraft(draftId);

  Future<String?> reconcileAccount(int accountId, double actualBalance) async {
    final res = await _repo.reconcileAccountBalance(
      accountId: accountId,
      actualBalance: actualBalance,
    );
    return res.fold((f) => f.message, (_) => null);
  }

  Future<String?> importMappedCsv({
    required List<MappedCsvRow> rows,
    required int accountId,
    required int fallbackCategoryId,
    bool skipDuplicates = true,
  }) async {
    final res = await _repo.importMappedCsv(
      rows: rows,
      accountId: accountId,
      fallbackCategoryId: fallbackCategoryId,
      skipDuplicates: skipDuplicates,
    );
    return res.fold((f) => f.message, (count) => 'Imported $count transactions');
  }

  ThemeMode get materialThemeMode => switch (state.themeMode) {
        AppThemeSurfaceMode.light => ThemeMode.light,
        AppThemeSurfaceMode.dark || AppThemeSurfaceMode.amoledBlack => ThemeMode.dark,
        AppThemeSurfaceMode.system => ThemeMode.system,
      };

  bool get isAmoled => state.themeMode == AppThemeSurfaceMode.amoledBlack;

  @override
  Future<void> close() async {
    for (final s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
