import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:math_expressions/math_expressions.dart';
import 'package:paisa_lite/core/di/service_locator.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/services/receipt_ocr_service.dart';
import 'package:paisa_lite/core/utils/fx_converter.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';

class AddTransactionPage extends StatefulWidget {
  const AddTransactionPage({super.key, this.existing});

  final TransactionModel? existing;

  @override
  State<AddTransactionPage> createState() => _AddTransactionPageState();
}

class _AddTransactionPageState extends State<AddTransactionPage> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();

  late TransactionType _type;
  late DateTime _timestamp;
  int? _accountId;
  int? _toAccountId;
  int? _categoryId;
  int? _personId;
  int? _goalId;
  int? _loanId;
  List<int> _labelIds = [];
  String _currency = 'INR';
  ReimbursementStatus _reimburseStatus = ReimbursementStatus.none;
  String? _imagePath;
  List<TransactionSplitModel> _splits = [];
  bool _ruleMatched = false;

  @override
  void initState() {
    super.initState();
    final tx = widget.existing;
    if (tx != null) {
      _titleCtrl.text = tx.title;
      _amountCtrl.text = tx.amount.toStringAsFixed(2);
      _descCtrl.text = tx.description;
      _type = tx.type;
      _timestamp = tx.timestamp;
      _accountId = tx.accountId;
      _toAccountId = tx.toAccountId;
      _categoryId = tx.categoryId;
      _personId = tx.personId;
      _goalId = tx.goalId;
      _loanId = tx.loanId;
      _labelIds = List.of(tx.labelIds);
      _currency = tx.currencyCode;
      _reimburseStatus = tx.reimbursementStatus;
      _imagePath = tx.imagePath;
      _splits = List.of(tx.splits);
    } else {
      _type = TransactionType.expense;
      _timestamp = DateTime.now();
      final state = context.read<AppCubit>().state;
      _accountId = state.accounts.where((a) => a.isDefault).firstOrNull?.id ??
          state.accounts.firstOrNull?.id;
      _categoryId = state.categories.firstOrNull?.id;
      _currency = state.currentUser?.currencyCode ?? 'INR';
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _onTitleChanged(String value) async {
    if (widget.existing != null) return;
    final cubit = context.read<AppCubit>();
    final rule = await cubit.repo.matchRuleForTitle(value);
    if (rule == null || !mounted) return;
    setState(() {
      if (rule.targetCategoryId != null) _categoryId = rule.targetCategoryId;
      if (rule.targetAccountId != null) _accountId = rule.targetAccountId;
      if (rule.targetLabelIds.isNotEmpty) {
        _labelIds = {..._labelIds, ...rule.targetLabelIds}.toList();
      }
      if (rule.markReimbursable) _reimburseStatus = ReimbursementStatus.pending;
      _ruleMatched = true;
    });
  }

  void _evaluateMathInAmount() {
    final raw = _amountCtrl.text.trim();
    if (raw.isEmpty) return;
    try {
      final exp = ShuntingYardParser().parse(raw);
      final val = (exp.evaluate(EvaluationType.REAL, ContextModel()) as num).toDouble();
      if (!val.isNaN && !val.isInfinite) {
        setState(() => _amountCtrl.text = val.toStringAsFixed(2));
      }
    } catch (_) {}
  }

  Future<void> _pickReceiptAndOcr() async {
    final picker = ImagePicker();
    final XFile? file = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (file == null || !mounted) return;
    setState(() => _imagePath = file.path);

    final ocr = getIt<ReceiptOcrService>();
    final fields = await ocr.scanImageFile(file.path);
    if (fields != null && mounted) {
      setState(() {
        if (fields.totalAmount != null) {
          _amountCtrl.text = fields.totalAmount!.toStringAsFixed(2);
        }
        if (fields.merchantName != null && _titleCtrl.text.trim().isEmpty) {
          _titleCtrl.text = fields.merchantName!;
        }
      });
    }
  }

  Future<void> _addSplitRow(List<CategoryModel> categories) async {
    if (categories.isEmpty) return;
    int selectedCat = categories.first.id!;
    final amtCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Add Split Category'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: selectedCat,
                items: categories
                    .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                    .toList(),
                onChanged: (v) => setDlg(() => selectedCat = v ?? selectedCat),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amtCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Split Amount'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add')),
          ],
        ),
      ),
    );
    if (ok == true) {
      final double? v = double.tryParse(amtCtrl.text.trim());
      if (v != null && v > 0) {
        setState(() => _splits.add(TransactionSplitModel(categoryId: selectedCat, amount: v)));
      }
    }
  }

  Future<void> _save() async {
    _evaluateMathInAmount();
    final double? amount = double.tryParse(_amountCtrl.text.trim());
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid amount (supports math like 120+45)')),
      );
      return;
    }

    final cubit = context.read<AppCubit>();
    final int acctId = _accountId ?? 0;

    // Duplicate Detection Guard before saving new entry
    if (widget.existing == null && acctId > 0) {
      final dups = await cubit.repo.findPotentialDuplicates(
        amount: amount,
        accountId: acctId,
        timestamp: _timestamp,
      );
      if (dups.isNotEmpty && mounted) {
        final bool? proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Possible Duplicate'),
            content: Text(
              'Found ${dups.length} existing transaction(s) for ${amount.toStringAsFixed(2)} on this account within 24 hours (${dups.first.title}). Save anyway?',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save Anyway')),
            ],
          ),
        );
        if (proceed != true) return;
      }
    }

    final fx = getIt<FxConverter>();
    final tx = TransactionModel(
      id: widget.existing?.id,
      userId: cubit.state.currentUser?.id ?? 1,
      title: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim(),
      amount: amount,
      currencyCode: _currency,
      fxRateToBase: fx.rateFor(_currency),
      type: _type,
      timestamp: _timestamp,
      accountId: acctId,
      toAccountId: _type == TransactionType.transfer ? _toAccountId : null,
      categoryId: _type == TransactionType.transfer ? null : _categoryId,
      personId: _personId,
      goalId: _goalId,
      loanId: _loanId,
      labelIds: _labelIds,
      imagePath: _imagePath,
      reimbursementStatus: _reimburseStatus,
      splits: _splits,
    );

    final res = await cubit.repo.saveTransaction(tx);
    if (!mounted) return;
    res.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(f.message))),
      (_) => context.pop(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppCubit>().state;
    final fx = getIt<FxConverter>();

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'New Transaction' : 'Edit Transaction'),
        actions: [
          IconButton(
            tooltip: 'Attach Receipt / OCR',
            icon: const Icon(Icons.document_scanner_outlined),
            onPressed: _pickReceiptAndOcr,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton(onPressed: _save, child: const Text('Save')),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<TransactionType>(
            segments: TransactionType.values
                .map((t) => ButtonSegment(value: t, label: Text(t.label)))
                .toList(),
            selected: {_type},
            onSelectionChanged: (s) => setState(() => _type = s.first),
          ),
          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.text,
                  decoration: InputDecoration(
                    labelText: 'Amount (supports + - * /)',
                    prefixText: '${FxConverter.symbolFor(_currency)} ',
                    suffixIcon: IconButton(
                      tooltip: 'Calculate',
                      icon: const Icon(Icons.calculate_outlined),
                      onPressed: _evaluateMathInAmount,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: DropdownButtonFormField<String>(
                  value: _currency,
                  decoration: const InputDecoration(labelText: 'Currency'),
                  items: fx.rates.keys
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setState(() => _currency = v ?? 'INR'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          TextField(
            controller: _titleCtrl,
            onChanged: _onTitleChanged,
            decoration: InputDecoration(
              labelText: 'Title / Merchant',
              helperText: _ruleMatched ? 'Auto-categorized by smart rule' : null,
            ),
          ),
          const SizedBox(height: 12),

          DropdownButtonFormField<int>(
            value: _accountId,
            decoration: InputDecoration(
              labelText: _type == TransactionType.transfer ? 'From Account' : 'Account',
            ),
            items: state.accounts
                .map((a) => DropdownMenuItem(value: a.id, child: Text('${a.name} (${a.currencyCode})')))
                .toList(),
            onChanged: (v) => setState(() => _accountId = v),
          ),
          if (_type == TransactionType.transfer) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: _toAccountId,
              decoration: const InputDecoration(labelText: 'To Account'),
              items: state.accounts
                  .map((a) => DropdownMenuItem(value: a.id, child: Text(a.name)))
                  .toList(),
              onChanged: (v) => setState(() => _toAccountId = v),
            ),
          ],

          if (_type != TransactionType.transfer) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              value: _categoryId,
              decoration: const InputDecoration(labelText: 'Category'),
              items: state.categories
                  .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                  .toList(),
              onChanged: (v) => setState(() => _categoryId = v),
            ),
          ],

          const SizedBox(height: 12),
          ListTile(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            tileColor: Theme.of(context).colorScheme.surfaceContainerLow,
            leading: const Icon(Icons.calendar_today_rounded),
            title: Text(DateFormat('EEE, d MMM yyyy · hh:mm a').format(_timestamp)),
            onTap: () async {
              final d = await showDatePicker(
                context: context,
                initialDate: _timestamp,
                firstDate: DateTime(2015),
                lastDate: DateTime(2100),
              );
              if (d != null && mounted) {
                setState(() => _timestamp = DateTime(
                      d.year,
                      d.month,
                      d.day,
                      _timestamp.hour,
                      _timestamp.minute,
                    ));
              }
            },
          ),

          // Split Categories Section
          if (_type == TransactionType.expense) ...[
            const SizedBox(height: 16),
            PaisaFilledCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Split Across Categories', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                      TextButton.icon(
                        onPressed: () => _addSplitRow(state.categories),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Add Split'),
                      ),
                    ],
                  ),
                  if (_splits.isEmpty)
                    Text(
                      'Optional: itemize a single receipt across multiple categories.',
                      style: Theme.of(context).textTheme.bodySmall,
                    )
                  else
                    ..._splits.asMap().entries.map((entry) {
                      final catName = state.categories
                              .where((c) => c.id == entry.value.categoryId)
                              .firstOrNull
                              ?.name ??
                          'Category';
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(catName),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(entry.value.amount.toStringAsFixed(2)),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () => setState(() => _splits.removeAt(entry.key)),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              tileColor: Theme.of(context).colorScheme.surfaceContainerLow,
              title: const Text('Mark as Reimbursable'),
              subtitle: const Text('Track until refunded; excludes net spend once settled'),
              value: _reimburseStatus == ReimbursementStatus.pending,
              onChanged: (v) => setState(
                () => _reimburseStatus = v ? ReimbursementStatus.pending : ReimbursementStatus.none,
              ),
            ),
          ],

          const SizedBox(height: 12),
          DropdownButtonFormField<int?>(
            value: _personId,
            decoration: const InputDecoration(labelText: 'Person (optional)'),
            items: [
              const DropdownMenuItem<int?>(value: null, child: Text('None')),
              ...state.people.map((p) => DropdownMenuItem<int?>(value: p.id, child: Text(p.name))),
            ],
            onChanged: (v) => setState(() => _personId = v),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Notes / Description'),
          ),
          if (_imagePath != null) ...[
            const SizedBox(height: 8),
            Text('Receipt attached: $_imagePath', style: Theme.of(context).textTheme.bodySmall),
          ],
        ],
      ),
    );
  }
}
