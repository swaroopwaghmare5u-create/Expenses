import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_lite/features/finance/presentation/pages/home_shell_page.dart';
import 'package:paisa_theme/paisa_theme.dart';

class TransactionsTab extends StatefulWidget {
  const TransactionsTab({super.key});

  @override
  State<TransactionsTab> createState() => _TransactionsTabState();
}

class _TransactionsTabState extends State<TransactionsTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  TransactionType? _typeFilter;
  bool _reimbursableOnly = false;
  int? _activeSmartViewId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveCurrentAsSmartView(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final String? name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save Smart View'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(hintText: 'e.g. Work Reimbursements'),
          autofocus: true,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, nameCtrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    final cubit = context.read<AppCubit>();
    await cubit.repo.saveSmartView(SmartViewModel(
      userId: cubit.state.currentUser?.id ?? 1,
      name: name,
      queryText: _searchCtrl.text.trim(),
      transactionType: _typeFilter,
      reimbursementOnly: _reimbursableOnly,
    ));
  }

  Future<void> _linkRefundDialog(BuildContext context, TransactionModel tx) async {
    final cubit = context.read<AppCubit>();
    final amtCtrl = TextEditingController(text: tx.amount.toStringAsFixed(0));
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Log Reimbursement / Refund'),
        content: TextField(
          controller: amtCtrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(labelText: 'Refund Amount'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Link Refund')),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final double? val = double.tryParse(amtCtrl.text.trim());
    if (val == null || val <= 0 || tx.id == null) return;
    await cubit.repo.linkRefund(
      originalTxId: tx.id!,
      refundAmount: val,
      accountId: tx.accountId,
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Refund linked & budget updated')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final String query = _searchCtrl.text.trim().toLowerCase();
        final List<TransactionModel> filtered = state.transactions.where((t) {
          if (_typeFilter != null && t.type != _typeFilter) return false;
          if (_reimbursableOnly && t.reimbursementStatus != ReimbursementStatus.pending) {
            return false;
          }
          if (query.isNotEmpty) {
            final bool matchTitle = t.title.toLowerCase().contains(query);
            final bool matchDesc = t.description.toLowerCase().contains(query);
            if (!matchTitle && !matchDesc) return false;
          }
          return true;
        }).toList(growable: false);

        return SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => setState(() => _activeSmartViewId = null),
                        decoration: InputDecoration(
                          hintText: 'Search transactions, notes...',
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _searchCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () => setState(() => _searchCtrl.clear()),
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      tooltip: 'Pin as Smart View',
                      icon: const Icon(Icons.bookmark_add_outlined),
                      onPressed: () => _saveCurrentAsSmartView(context),
                    ),
                  ],
                ),
              ),

              // Saved Smart Views & Filter Chips
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  children: [
                    PaisaPillChip(
                      label: 'All',
                      selected: _typeFilter == null && !_reimbursableOnly && _activeSmartViewId == null,
                      onTap: () => setState(() {
                        _typeFilter = null;
                        _reimbursableOnly = false;
                        _activeSmartViewId = null;
                        _searchCtrl.clear();
                      }),
                    ),
                    const SizedBox(width: 8),
                    ...TransactionType.values.map((t) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: PaisaPillChip(
                            label: t.label,
                            selected: _typeFilter == t && _activeSmartViewId == null,
                            onTap: () => setState(() {
                              _typeFilter = _typeFilter == t ? null : t;
                              _activeSmartViewId = null;
                            }),
                          ),
                        )),
                    PaisaPillChip(
                      label: 'Reimbursable',
                      selected: _reimbursableOnly,
                      onTap: () => setState(() {
                        _reimbursableOnly = !_reimbursableOnly;
                        _activeSmartViewId = null;
                      }),
                    ),
                    ...state.smartViews.map((sv) => Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: PaisaPillChip(
                            icon: Icons.bookmark_rounded,
                            label: sv.name,
                            selected: _activeSmartViewId == sv.id,
                            onTap: () => setState(() {
                              _activeSmartViewId = sv.id;
                              _searchCtrl.text = sv.queryText;
                              _typeFilter = sv.transactionType;
                              _reimbursableOnly = sv.reimbursementOnly;
                            }),
                          ),
                        )),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              Expanded(
                child: filtered.isEmpty
                    ? const PaisaEmptyWidget(
                        icon: Icons.filter_alt_off_rounded,
                        title: 'No matching transactions',
                        subtitle: 'Try adjusting your search or filter chips.',
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, index) {
                          final tx = filtered[index];
                          return Dismissible(
                            key: ValueKey('tx_${tx.id}'),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.errorContainer,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                color: Theme.of(context).colorScheme.onErrorContainer,
                              ),
                            ),
                            onDismissed: (_) {
                              if (tx.id != null) {
                                context.read<AppCubit>().repo.deleteTransaction(tx.id!);
                              }
                            },
                            child: Column(
                              children: [
                                TransactionTile(tx: tx, state: state),
                                if (tx.reimbursementStatus == ReimbursementStatus.pending)
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: TextButton.icon(
                                      onPressed: () => _linkRefundDialog(context, tx),
                                      icon: const Icon(Icons.reply_rounded, size: 16),
                                      label: const Text('Mark Refunded'),
                                    ),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
