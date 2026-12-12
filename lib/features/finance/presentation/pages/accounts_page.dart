import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/utils/fx_converter.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';

class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  Future<void> _showAddAccountDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final bankCtrl = TextEditingController();
    final initBalCtrl = TextEditingController(text: '0');
    final last4Ctrl = TextEditingController();
    final limitCtrl = TextEditingController();
    final dueDayCtrl = TextEditingController();
    AccountType type = AccountType.bank;
    const String currency = 'INR';
    final cubit = context.read<AppCubit>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Add Account / Card'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Account Name')),
                const SizedBox(height: 8),
                TextField(controller: bankCtrl, decoration: const InputDecoration(labelText: 'Bank / Wallet Name')),
                const SizedBox(height: 8),
                DropdownButtonFormField<AccountType>(
                  value: type,
                  items: AccountType.values
                      .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                      .toList(),
                  onChanged: (v) => setDlg(() => type = v ?? type),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: initBalCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  decoration: const InputDecoration(labelText: 'Opening Balance'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: last4Ctrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Last 4 digits (for SMS match, optional)'),
                ),
                if (type == AccountType.card) ...[
                  const SizedBox(height: 8),
                  TextField(
                    controller: limitCtrl,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'Credit Limit'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: dueDayCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Due Day of Month (1-28)'),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true) return;

    await cubit.repo.saveAccount(AccountModel(
      userId: cubit.state.currentUser?.id ?? 1,
      name: nameCtrl.text.trim(),
      bankName: bankCtrl.text.trim(),
      accountType: type,
      currencyCode: currency,
      initialBalance: double.tryParse(initBalCtrl.text.trim()) ?? 0.0,
      cardLast4: last4Ctrl.text.trim().isEmpty ? null : last4Ctrl.text.trim(),
      creditLimit: double.tryParse(limitCtrl.text.trim()),
      dueDay: int.tryParse(dueDayCtrl.text.trim()),
    ));
  }

  Future<void> _reconcileDialog(BuildContext context, AccountModel acct) async {
    final ctrl = TextEditingController(text: acct.computedBalance.toStringAsFixed(2));
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reconcile ${acct.name}'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
          decoration: const InputDecoration(
            labelText: 'Actual Bank / Wallet Balance',
            helperText: 'Creates an automatic Balance Reconciliation entry for any difference.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reconcile')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final double? actual = double.tryParse(ctrl.text.trim());
    if (actual == null) return;
    final err = await context.read<AppCubit>().reconcileAccount(acct.id!, actual);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err ?? 'Balance reconciled')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppCubit>().state;
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Accounts & Cards'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _showAddAccountDialog(context),
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: state.accounts.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, idx) {
          final acct = state.accounts[idx];
          final sym = FxConverter.symbolFor(acct.currencyCode);
          final util = acct.cardUtilizationPct;

          return PaisaFilledCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            acct.name,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                          ),
                          Text(
                            '${acct.accountType.label}${acct.cardLast4 != null ? " ••${acct.cardLast4}" : ""} · ${acct.currencyCode}',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '$sym${acct.computedBalance.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 17,
                        color: acct.computedBalance < 0 ? scheme.error : scheme.primary,
                      ),
                    ),
                  ],
                ),
                if (util != null) ...[
                  const SizedBox(height: 10),
                  PaisaLinearProgress(
                    value: util / 100.0,
                    color: util > 30 ? scheme.error : scheme.primary,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Credit Utilization: ${util.toStringAsFixed(1)}% of $sym${acct.creditLimit!.toStringAsFixed(0)}${acct.dueDay != null ? " · Due day ${acct.dueDay}" : ""}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton.icon(
                      onPressed: () => _reconcileDialog(context, acct),
                      icon: const Icon(Icons.balance_rounded, size: 18),
                      label: const Text('Reconcile Balance'),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
