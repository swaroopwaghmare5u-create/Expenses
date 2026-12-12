import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/utils/fx_converter.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';

class DraftsAndRulesPage extends StatefulWidget {
  const DraftsAndRulesPage({super.key});

  @override
  State<DraftsAndRulesPage> createState() => _DraftsAndRulesPageState();
}

class _DraftsAndRulesPageState extends State<DraftsAndRulesPage> {
  final TextEditingController _smsTestCtrl = TextEditingController();

  @override
  void dispose() {
    _smsTestCtrl.dispose();
    super.dispose();
  }

  Future<void> _parsePastedAlert() async {
    final text = _smsTestCtrl.text.trim();
    if (text.isEmpty) return;
    final err = await context.read<AppCubit>().ingestRawAlert(text, DraftSource.manualPaste);
    if (!mounted) return;
    if (err == null) _smsTestCtrl.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'Parsed into Draft Inbox!')),
    );
  }

  Future<void> _addRuleDialog() async {
    final cubit = context.read<AppCubit>();
    if (cubit.state.categories.isEmpty) return;
    final patternCtrl = TextEditingController();
    int catId = cubit.state.categories.first.id!;
    MatchRuleType matchType = MatchRuleType.contains;
    bool reimbursable = false;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('New Auto-Categorization Rule'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: patternCtrl,
                decoration: const InputDecoration(labelText: 'Merchant / Keyword (e.g. amazon, metro)'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<MatchRuleType>(
                value: matchType,
                items: MatchRuleType.values
                    .map((m) => DropdownMenuItem(value: m, child: Text(m.name)))
                    .toList(),
                onChanged: (v) => setDlg(() => matchType = v ?? matchType),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: catId,
                items: cubit.state.categories
                    .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                    .toList(),
                onChanged: (v) => setDlg(() => catId = v ?? catId),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Auto-mark Reimbursable'),
                value: reimbursable,
                onChanged: (v) => setDlg(() => reimbursable = v),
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
    await cubit.repo.saveRule(CategorizationRuleModel(
      userId: cubit.state.currentUser?.id ?? 1,
      pattern: patternCtrl.text.trim(),
      matchType: matchType,
      targetCategoryId: catId,
      markReimbursable: reimbursable,
    ));
  }

  Future<void> _addTemplateDialog() async {
    final cubit = context.read<AppCubit>();
    if (cubit.state.accounts.isEmpty) return;
    final nameCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    int acctId = cubit.state.accounts.first.id!;
    final int? catId = cubit.state.categories.firstOrNull?.id;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('New Quick Template'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Chip Label (e.g. Tea)')),
              const SizedBox(height: 8),
              TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Transaction Title')),
              const SizedBox(height: 8),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Preset Amount'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: acctId,
                items: cubit.state.accounts
                    .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
                    .toList(),
                onChanged: (v) => setDlg(() => acctId = v ?? acctId),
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
    await cubit.repo.saveTemplate(TransactionTemplateModel(
      userId: cubit.state.currentUser?.id ?? 1,
      name: nameCtrl.text.trim(),
      title: titleCtrl.text.trim().isEmpty ? nameCtrl.text.trim() : titleCtrl.text.trim(),
      amount: amt,
      type: TransactionType.expense,
      accountId: acctId,
      categoryId: catId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppCubit>().state;
    final sym = FxConverter.symbolFor(state.currentUser?.currencyCode ?? 'INR');

    return Scaffold(
      appBar: AppBar(title: const Text('Auto-Capture, Rules & Templates')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PaisaFilledCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Capture Bank / UPI Alert Text', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                TextField(
                  controller: _smsTestCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Paste SMS/notification e.g. "Rs. 240.00 debited from A/c XX1234 via UPI to SWIGGY"',
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: _parsePastedAlert,
                    icon: const Icon(Icons.bolt_rounded),
                    label: const Text('Parse to Draft'),
                  ),
                ),
              ],
            ),
          ),

          const PaisaSectionTitle(title: 'Pending Drafts', padding: EdgeInsets.fromLTRB(2, 18, 2, 8)),
          if (state.pendingDrafts.isEmpty)
            const Text('No pending drafts. Captured UPI/SMS notifications appear here for 1-tap approval.')
          else
            ...state.pendingDrafts.map((d) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PaisaFilledCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${d.title} · $sym${d.amount.toStringAsFixed(0)}',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(d.rawText, maxLines: 2, overflow: TextOverflow.ellipsis),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Dismiss',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => context.read<AppCubit>().dismissDraft(d.id!),
                        ),
                        FilledButton(
                          onPressed: () async {
                            final err = await context.read<AppCubit>().confirmDraft(d.id!);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(err ?? 'Draft confirmed & synced')),
                              );
                            }
                          },
                          child: const Text('Confirm'),
                        ),
                      ],
                    ),
                  ),
                )),

          PaisaSectionTitle(
            title: 'Smart Categorization Rules',
            padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
            trailing: FilledButton.tonalIcon(
              onPressed: _addRuleDialog,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Rule'),
            ),
          ),
          ...state.rules.map((r) {
            final catName = state.categories.where((c) => c.id == r.targetCategoryId).firstOrNull?.name ?? 'Any';
            return ListTile(
              title: Text('"${r.pattern}" (${r.matchType.name}) -> $catName'),
              trailing: IconButton(
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => context.read<AppCubit>().repo.deleteRule(r.id!),
              ),
            );
          }),

          PaisaSectionTitle(
            title: 'Quick Entry Templates',
            padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
            trailing: FilledButton.tonalIcon(
              onPressed: _addTemplateDialog,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Template'),
            ),
          ),
          ...state.templates.map((t) => ListTile(
                title: Text('${t.name} (${t.title}) · $sym${t.amount.toStringAsFixed(0)}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => context.read<AppCubit>().repo.deleteTemplate(t.id!),
                ),
              )),
        ],
      ),
    );
  }
}
