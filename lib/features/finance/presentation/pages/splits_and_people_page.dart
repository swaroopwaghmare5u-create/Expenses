import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/utils/fx_converter.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';

class SplitsAndPeoplePage extends StatelessWidget {
  const SplitsAndPeoplePage({super.key});

  Future<void> _addBillDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final totalCtrl = TextEditingController();
    final friendsCtrl = TextEditingController(text: 'Rahul, Aman');
    final cubit = context.read<AppCubit>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Split a Bill Equally'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title (e.g. Dinner)')),
            const SizedBox(height: 8),
            TextField(
              controller: totalCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Total Bill Amount'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: friendsCtrl,
              decoration: const InputDecoration(labelText: 'Other participants (comma-separated)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Split')),
        ],
      ),
    );
    if (ok != true) return;
    final double? total = double.tryParse(totalCtrl.text.trim());
    final names = friendsCtrl.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
    if (total == null || total <= 0 || names.isEmpty) return;

    final double share = double.parse((total / (names.length + 1)).toStringAsFixed(2));
    await cubit.repo.saveBill(BillSplitterModel(
      userId: cubit.state.currentUser?.id ?? 1,
      title: titleCtrl.text.trim().isEmpty ? 'Shared Bill' : titleCtrl.text.trim(),
      totalAmount: total,
      createdAt: DateTime.now(),
      paidByMe: true,
      participants: names
          .map((n) => BillParticipantModel(personName: n, shareAmount: share))
          .toList(),
    ));
  }

  Future<void> _addLoanDialog(BuildContext context) async {
    final personCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    LoanType loanType = LoanType.lent;
    final cubit = context.read<AppCubit>();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Add Loan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: personCtrl, decoration: const InputDecoration(labelText: 'Person Name')),
              const SizedBox(height: 8),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Principal Amount'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<LoanType>(
                value: loanType,
                items: LoanType.values
                    .map((t) => DropdownMenuItem(value: t, child: Text(t.label)))
                    .toList(),
                onChanged: (v) => setDlg(() => loanType = v ?? loanType),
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
    if (amt == null || amt <= 0 || personCtrl.text.trim().isEmpty) return;
    await cubit.repo.saveLoan(LoanModel(
      userId: cubit.state.currentUser?.id ?? 1,
      personName: personCtrl.text.trim(),
      loanType: loanType,
      principalAmount: amt,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppCubit>().state;
    final sym = FxConverter.symbolFor(state.currentUser?.currencyCode ?? 'INR');
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Splits, Loans & Balances'),
        actions: [
          IconButton(
            tooltip: 'Split Bill',
            icon: const Icon(Icons.call_split_rounded),
            onPressed: () => _addBillDialog(context),
          ),
          IconButton(
            tooltip: 'Add Loan',
            icon: const Icon(Icons.handshake_outlined),
            onPressed: () => _addLoanDialog(context),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const PaisaSectionTitle(
            title: 'Who Owes Whom (Unified Net Ledger)',
            padding: EdgeInsets.fromLTRB(2, 0, 2, 8),
          ),
          if (state.personBalances.isEmpty)
            const PaisaEmptyWidget(
              icon: Icons.check_circle_outline_rounded,
              title: 'All settled up',
              subtitle: 'Split bills, loans, and pending reimbursements per person appear here.',
            )
          else
            ...state.personBalances.map((pb) {
              final bool owedToMe = pb.netAmountToMe >= 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: PaisaFilledCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(pb.personName, style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text(
                              'Bills: ${pb.billOwedToMe.toStringAsFixed(0)} · Loans: ${pb.loanNetToMe.toStringAsFixed(0)} · Reimb: ${pb.reimbursementOwedToMe.toStringAsFixed(0)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${owedToMe ? "Owes you " : "You owe "}$sym${pb.netAmountToMe.abs().toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: owedToMe ? Colors.green.shade400 : scheme.error,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),

          const PaisaSectionTitle(
            title: 'Shared Bills',
            padding: EdgeInsets.fromLTRB(2, 16, 2, 8),
          ),
          ...state.bills.map((bill) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PaisaFilledCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(child: Text(bill.title, style: const TextStyle(fontWeight: FontWeight.w700))),
                          Text('$sym${bill.totalAmount.toStringAsFixed(0)}'),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        children: bill.participants.map((p) {
                          return FilterChip(
                            label: Text('${p.personName}: $sym${p.shareAmount.toStringAsFixed(0)}'),
                            selected: p.isSettled,
                            onSelected: (v) {
                              if (p.id != null) {
                                context.read<AppCubit>().repo.toggleParticipantSettled(p.id!, v);
                              }
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              )),
        ],
      ),
    );
  }
}
