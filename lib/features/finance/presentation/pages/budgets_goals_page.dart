import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/utils/fx_converter.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';

class PlanBudgetsTab extends StatelessWidget {
  const PlanBudgetsTab({super.key});

  Future<void> _showAddBudgetDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final limitCtrl = TextEditingController();
    BudgetPeriod period = BudgetPeriod.monthly;
    bool rollover = true;
    final cubit = context.read<AppCubit>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('New Budget'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Budget Name')),
              const SizedBox(height: 10),
              TextField(
                controller: limitCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Limit Amount'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<BudgetPeriod>(
                value: period,
                items: BudgetPeriod.values
                    .map((p) => DropdownMenuItem(value: p, child: Text(p.label)))
                    .toList(),
                onChanged: (v) => setDlg(() => period = v ?? period),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Rollover unspent budget'),
                value: rollover,
                onChanged: (v) => setDlg(() => rollover = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final double? limit = double.tryParse(limitCtrl.text.trim());
    if (limit == null || limit <= 0) return;
    await cubit.repo.saveBudget(BudgetModel(
      userId: cubit.state.currentUser?.id ?? 1,
      name: nameCtrl.text.trim().isEmpty ? 'Monthly Budget' : nameCtrl.text.trim(),
      limitAmount: limit,
      period: period,
      rolloverEnabled: rollover,
    ));
  }

  Future<void> _showAddGoalDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    final cubit = context.read<AppCubit>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Savings Goal'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Goal Name')),
            const SizedBox(height: 10),
            TextField(
              controller: targetCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Target Amount'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
        ],
      ),
    );
    if (ok != true) return;
    final double? target = double.tryParse(targetCtrl.text.trim());
    if (target == null || target <= 0) return;
    await cubit.repo.saveGoal(GoalModel(
      userId: cubit.state.currentUser?.id ?? 1,
      name: nameCtrl.text.trim().isEmpty ? 'Savings Goal' : nameCtrl.text.trim(),
      targetAmount: target,
    ));
  }

  Future<void> _showAddRecurringDialog(BuildContext context) async {
    final cubit = context.read<AppCubit>();
    if (cubit.state.accounts.isEmpty) return;
    final nameCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    RecurringPeriod period = RecurringPeriod.monthly;
    int accountId = cubit.state.accounts.first.id!;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('New Recurring Payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Bill / Subscription')),
              const SizedBox(height: 10),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Amount'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<RecurringPeriod>(
                value: period,
                items: RecurringPeriod.values
                    .map((p) => DropdownMenuItem(value: p, child: Text(p.label)))
                    .toList(),
                onChanged: (v) => setDlg(() => period = v ?? period),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<int>(
                value: accountId,
                items: cubit.state.accounts
                    .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
                    .toList(),
                onChanged: (v) => setDlg(() => accountId = v ?? accountId),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;
    final double? amt = double.tryParse(amtCtrl.text.trim());
    if (amt == null || amt <= 0) return;
    await cubit.repo.saveRecurring(RecurringModel(
      userId: cubit.state.currentUser?.id ?? 1,
      name: nameCtrl.text.trim(),
      amount: amt,
      type: TransactionType.expense,
      accountId: accountId,
      period: period,
      nextDueDate: DateTime.now(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final String sym = FxConverter.symbolFor(state.currentUser?.currencyCode ?? 'INR');
        final ColorScheme scheme = Theme.of(context).colorScheme;

        return SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
            children: [
              PaisaSectionTitle(
                title: 'Budgets & Daily Safe-to-Spend',
                padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
                trailing: FilledButton.tonalIcon(
                  onPressed: () => _showAddBudgetDialog(context),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Budget'),
                ),
              ),
              if (state.budgets.isEmpty)
                const PaisaEmptyWidget(
                  icon: Icons.pie_chart_outline_rounded,
                  title: 'No budgets yet',
                  subtitle: 'Create a budget to track daily safe-to-spend & rollover.',
                )
              else
                ...state.budgets.map((snap) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PaisaFilledCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${snap.budget.name} (${snap.budget.period.label})',
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                                  ),
                                ),
                                Text(
                                  '$sym${snap.dailySafeToSpend.toStringAsFixed(0)} / day left',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: snap.isOverBudget ? scheme.error : scheme.primary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            PaisaLinearProgress(
                              value: snap.spentPct / 100.0,
                              color: snap.isOverBudget ? scheme.error : scheme.primary,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Spent $sym${snap.spentAmount.toStringAsFixed(0)} of $sym${snap.effectiveLimit.toStringAsFixed(0)} · ${snap.daysRemaining}d left${snap.rolloverCarry > 0 ? " (+${snap.rolloverCarry.toStringAsFixed(0)} rollover)" : ""}',
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    )),

              PaisaSectionTitle(
                title: 'Savings Goals',
                padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
                trailing: FilledButton.tonalIcon(
                  onPressed: () => _showAddGoalDialog(context),
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: const Text('Goal'),
                ),
              ),
              if (state.goals.isEmpty)
                const Text('No goals added yet.')
              else
                ...state.goals.map((g) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PaisaFilledCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(g.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                ),
                                Text('$sym${g.savedAmount.toStringAsFixed(0)} / $sym${g.targetAmount.toStringAsFixed(0)}'),
                              ],
                            ),
                            const SizedBox(height: 8),
                            PaisaLinearProgress(value: g.progress),
                          ],
                        ),
                      ),
                    )),

              PaisaSectionTitle(
                title: 'Recurring Bills',
                padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
                trailing: FilledButton.tonalIcon(
                  onPressed: () => _showAddRecurringDialog(context),
                  icon: const Icon(Icons.repeat_rounded, size: 18),
                  label: const Text('Recurring'),
                ),
              ),
              if (state.recurring.isEmpty)
                const Text('No recurring bills added yet.')
              else
                ...state.recurring.map((r) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: PaisaFilledCard(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  Text(
                                    '${r.period.label} · Due ${DateFormat('d MMM').format(r.nextDueDate)} · $sym${r.amount.toStringAsFixed(0)}',
                                    style: Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.tonal(
                              onPressed: () async {
                                await context.read<AppCubit>().repo.logRecurringPayment(r.id!);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(content: Text('Logged payment for ${r.name}')),
                                  );
                                }
                              },
                              child: const Text('Pay Now'),
                            ),
                          ],
                        ),
                      ),
                    )),
            ],
          ),
        );
      },
    );
  }
}
