import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/presentation/pages/accounts_page.dart';
import 'package:paisa_lite/features/finance/presentation/pages/add_transaction_page.dart';
import 'package:paisa_lite/features/finance/presentation/pages/analytics_page.dart';
import 'package:paisa_lite/features/finance/presentation/pages/backup_page.dart';
import 'package:paisa_lite/features/finance/presentation/pages/budgets_goals_page.dart';
import 'package:paisa_lite/features/finance/presentation/pages/drafts_and_rules_page.dart';
import 'package:paisa_lite/features/finance/presentation/pages/home_shell_page.dart';
import 'package:paisa_lite/features/finance/presentation/pages/settings_page.dart';
import 'package:paisa_lite/features/finance/presentation/pages/splits_and_people_page.dart';
import 'package:paisa_lite/features/finance/presentation/pages/tools_hub_page.dart';
import 'package:paisa_lite/features/finance/presentation/pages/transactions_page.dart';

final GlobalKey<NavigatorState> _rootNavKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavKey,
  initialLocation: '/home',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) =>
          HomeShellPage(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/home',
              builder: (_, __) => const SummaryHomeTab(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/activity',
              builder: (_, __) => const TransactionsTab(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/plan',
              builder: (_, __) => const PlanBudgetsTab(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/tools',
              builder: (_, __) => const ToolsHubTab(),
            ),
          ],
        ),
      ],
    ),
    GoRoute(
      parentNavigatorKey: _rootNavKey,
      path: '/add-transaction',
      builder: (context, state) => AddTransactionPage(
        existing: state.extra as TransactionModel?,
      ),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavKey,
      path: '/accounts',
      builder: (_, __) => const AccountsPage(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavKey,
      path: '/drafts',
      builder: (_, __) => const DraftsAndRulesPage(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavKey,
      path: '/splits-people',
      builder: (_, __) => const SplitsAndPeoplePage(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavKey,
      path: '/analytics',
      builder: (_, __) => const AnalyticsPage(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavKey,
      path: '/backup',
      builder: (_, __) => const BackupAndCsvPage(),
    ),
    GoRoute(
      parentNavigatorKey: _rootNavKey,
      path: '/settings',
      builder: (_, __) => const SettingsPage(),
    ),
  ],
);
