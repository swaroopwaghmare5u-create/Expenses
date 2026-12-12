import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/utils/fx_converter.dart';
import 'package:paisa_lite/core/widgets/charts_painter.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';

class HomeShellPage extends StatelessWidget {
  const HomeShellPage({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      floatingActionButton: navigationShell.currentIndex <= 1
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/add-transaction'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: (idx) => navigationShell.goBranch(
          idx,
          initialLocation: idx == navigationShell.currentIndex,
        ),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Activity',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline_rounded),
            selectedIcon: Icon(Icons.pie_chart_rounded),
            label: 'Plan',
          ),
          NavigationDestination(
            icon: Icon(Icons.grid_view_outlined),
            selectedIcon: Icon(Icons.grid_view_rounded),
            label: 'Tools',
          ),
        ],
      ),
    );
  }
}

class SummaryHomeTab extends StatefulWidget {
  const SummaryHomeTab({super.key});

  @override
  State<SummaryHomeTab> createState() => _SummaryHomeTabState();
}

class _SummaryHomeTabState extends State<SummaryHomeTab> {
  final TextEditingController _quickCtrl = TextEditingController();

  @override
  void dispose() {
    _quickCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitQuickAdd(BuildContext context) async {
    final String text = _quickCtrl.text.trim();
    if (text.isEmpty) return;
    final String? err = await context.read<AppCubit>().quickAddFromText(text);
    if (!context.mounted) return;
    if (err == null) {
      _quickCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logged transaction')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final ColorScheme scheme = Theme.of(context).colorScheme;
        final String sym = FxConverter.symbolFor(state.currentUser?.currencyCode ?? 'INR');
        final String masked = '••••••';
        final insights = state.monthlyInsights;
        final now = DateTime.now();
        final int daysInMonth = DateTime(now.year, now.month + 1, 0).day;

        return SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverAppBar(
                floating: true,
                title: Row(
                  children: [
                    Icon(Icons.account_balance_wallet_rounded, color: scheme.primary),
                    const SizedBox(width: 10),
                    Text(state.currentUser?.name ?? 'Paisa Lite'),
                  ],
                ),
                actions: [
                  IconButton(
                    tooltip: state.hideBalances ? 'Show balances' : 'Hide balances',
                    icon: Icon(
                      state.hideBalances ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    ),
                    onPressed: () => context.read<AppCubit>().toggleHideBalances(),
                  ),
                  IconButton(
                    tooltip: 'Draft Inbox & Rules',
                    icon: Badge.count(
                      isLabelVisible: state.pendingDrafts.isNotEmpty,
                      count: state.pendingDrafts.length,
                      child: const Icon(Icons.mark_email_unread_outlined),
                    ),
                    onPressed: () => context.push('/drafts'),
                  ),
                  IconButton(
                    tooltip: 'Settings & Profiles',
                    icon: const Icon(Icons.tune_rounded),
                    onPressed: () => context.push('/settings'),
                  ),
                ],
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                sliver: SliverList.list(
                  children: [
                    // Pending Auto-Captured Drafts Banner
                    if (state.pendingDrafts.isNotEmpty) ...[
                      PaisaFilledCard(
                        color: scheme.tertiaryContainer.withValues(alpha: 0.7),
                        onTap: () => context.push('/drafts'),
                        child: Row(
                          children: [
                            Icon(Icons.bolt_rounded, color: scheme.onTertiaryContainer),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '${state.pendingDrafts.length} captured SMS/UPI draft(s) ready to confirm',
                                style: TextStyle(
                                  color: scheme.onTertiaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded, color: scheme.onTertiaryContainer),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    // Net Worth & Monthly Summary Card
                    PaisaFilledCard(
                      color: scheme.primaryContainer.withValues(alpha: 0.55),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Total Net Worth',
                            style: Theme.of(context)
                                .textTheme
                                .labelLarge
                                ?.copyWith(color: scheme.onPrimaryContainer),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            state.hideBalances
                                ? masked
                                : '$sym${state.netWorth.toStringAsFixed(2)}',
                            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: scheme.onPrimaryContainer,
                                ),
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: _MiniStat(
                                  label: 'This Month In',
                                  value: state.hideBalances
                                      ? masked
                                      : '$sym${(insights?.monthIncome ?? 0).toStringAsFixed(0)}',
                                  color: Colors.green.shade400,
                                ),
                              ),
                              Expanded(
                                child: _MiniStat(
                                  label: 'This Month Out',
                                  value: state.hideBalances
                                      ? masked
                                      : '$sym${(insights?.monthExpense ?? 0).toStringAsFixed(0)}',
                                  color: scheme.error,
                                ),
                              ),
                              Expanded(
                                child: _MiniStat(
                                  label: 'Safe / Day',
                                  value: state.hideBalances
                                      ? masked
                                      : (state.budgets.isEmpty
                                          ? 'No Budget'
                                          : '$sym${state.totalDailySafeToSpend.toStringAsFixed(0)}'),
                                  color: scheme.primary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Natural-Language / Quick Math Bar
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _quickCtrl,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submitQuickAdd(context),
                            decoration: InputDecoration(
                              hintText: 'Quick add: "250 lunch gpay #office"',
                              prefixIcon: const Icon(Icons.flash_on_rounded),
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.send_rounded),
                                onPressed: () => _submitQuickAdd(context),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // 1-Tap Quick Templates
                    if (state.templates.isNotEmpty) ...[
                      const PaisaSectionTitle(
                        title: '1-Tap Quick Templates',
                        padding: EdgeInsets.fromLTRB(2, 16, 2, 8),
                      ),
                      SizedBox(
                        height: 44,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: state.templates.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final tpl = state.templates[index];
                            return ActionChip(
                              avatar: const Icon(Icons.bolt_rounded, size: 16),
                              label: Text('${tpl.name} · $sym${tpl.amount.toStringAsFixed(0)}'),
                              onPressed: () async {
                                final err = await context.read<AppCubit>().applyTemplate(tpl.id!);
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(err ?? 'Logged "${tpl.title}"'),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],

                    // Daily Spending Trend Chart + Heatmap
                    const PaisaSectionTitle(
                      title: 'Spending Pace & Heatmap',
                      padding: EdgeInsets.fromLTRB(2, 18, 2, 8),
                    ),
                    PaisaFilledCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (insights != null)
                            Text(
                              insights.topInsight,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          const SizedBox(height: 10),
                          SpendingTrendChart(
                            dailyTotals: insights?.dailyExpenses ?? const {},
                            daysInMonth: daysInMonth,
                            accentColor: scheme.primary,
                          ),
                          const SizedBox(height: 14),
                          TransactionHeatmapGrid(
                            dailyTotals: insights?.dailyExpenses ?? const {},
                            daysInMonth: daysInMonth,
                            baseColor: scheme.primary,
                          ),
                        ],
                      ),
                    ),

                    // Recent Activity
                    PaisaSectionTitle(
                      title: 'Recent Activity',
                      padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
                      trailing: TextButton(
                        onPressed: () => context.go('/activity'),
                        child: const Text('See all'),
                      ),
                    ),
                    if (state.transactions.isEmpty)
                      const PaisaEmptyWidget(
                        icon: Icons.receipt_long_rounded,
                        title: 'No transactions yet',
                        subtitle: 'Use Quick Add above or tap + Add to log your first expense.',
                      )
                    else
                      ...state.transactions.take(6).map((tx) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: TransactionTile(tx: tx, state: state),
                          )),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: color),
        ),
      ],
    );
  }
}

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.tx,
    required this.state,
    this.onTap,
  });

  final TransactionModel tx;
  final AppState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AccountModel? acct =
        state.accounts.where((a) => a.id == tx.accountId).firstOrNull;
    final CategoryModel? cat =
        state.categories.where((c) => c.id == tx.categoryId).firstOrNull;
    final String sym = FxConverter.symbolFor(tx.currencyCode);
    final String prefix = switch (tx.type) {
      TransactionType.expense => '-',
      TransactionType.income => '+',
      TransactionType.transfer => '⇄ ',
    };
    final Color amtColor = switch (tx.type) {
      TransactionType.expense => scheme.error,
      TransactionType.income => Colors.green.shade400,
      TransactionType.transfer => scheme.primary,
    };

    return RepaintBoundary(
      child: PaisaFilledCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        borderRadius: 18,
        onTap: onTap ?? () => context.push('/add-transaction', extra: tx),
        child: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: Color(cat?.colorValue ?? scheme.primary.toARGB32())
                  .withValues(alpha: 0.16),
              child: Icon(
                tx.splits.isNotEmpty
                    ? Icons.call_split_rounded
                    : (tx.type == TransactionType.transfer
                        ? Icons.swap_horiz_rounded
                        : Icons.payments_outlined),
                size: 20,
                color: Color(cat?.colorValue ?? scheme.primary.toARGB32()),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          tx.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (tx.reimbursementStatus == ReimbursementStatus.pending) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: scheme.tertiaryContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Reimburse',
                            style: TextStyle(fontSize: 10, color: scheme.onTertiaryContainer),
                          ),
                        ),
                      ] else if (tx.reimbursementStatus == ReimbursementStatus.reimbursed) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Refunded',
                            style: TextStyle(fontSize: 10, color: Colors.green),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${tx.splits.isNotEmpty ? "Split (${tx.splits.length})" : (cat?.name ?? "General")} · ${acct?.name ?? "Account"} · ${DateFormat('d MMM').format(tx.timestamp)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              state.hideBalances ? '••••' : '$prefix$sym${tx.amount.toStringAsFixed(0)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: amtColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
