import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:paisa_lite/core/services/csv_smart_mapper.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';
import 'package:share_plus/share_plus.dart';

class BackupAndCsvPage extends StatefulWidget {
  const BackupAndCsvPage({super.key});

  @override
  State<BackupAndCsvPage> createState() => _BackupAndCsvPageState();
}

class _BackupAndCsvPageState extends State<BackupAndCsvPage> {
  final TextEditingController _passCtrl = TextEditingController();

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _exportBackup() async {
    final cubit = context.read<AppCubit>();
    final res = await cubit.repo.exportJsonBackup(
      passphrase: _passCtrl.text.trim().isEmpty ? null : _passCtrl.text.trim(),
    );
    await res.fold(
      (f) async {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(f.message)));
        }
      },
      (payload) async {
        final dir = await getTemporaryDirectory();
        final file = File(p.join(dir.path, 'paisa_lite_backup_${DateTime.now().millisecondsSinceEpoch}.json'));
        await file.writeAsString(payload);
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], text: 'Paisa Lite Backup'),
        );
      },
    );
  }

  Future<void> _restoreBackup() async {
    final picked = await FilePicker.pickFiles(type: FileType.any);
    if (picked == null || picked.files.isEmpty || picked.files.first.path == null || !mounted) return;
    final content = await File(picked.files.first.path!).readAsString();
    if (!mounted) return;
    final res = await context.read<AppCubit>().repo.restoreJsonBackup(
          content,
          passphrase: _passCtrl.text.trim().isEmpty ? null : _passCtrl.text.trim(),
        );
    if (!mounted) return;
    res.fold(
      (f) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(f.message))),
      (_) => ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Backup restored!'))),
    );
  }

  Future<void> _exportCsv() async {
    final res = await context.read<AppCubit>().repo.exportTransactionsCsv();
    await res.fold(
      (_) async {},
      (csvText) async {
        final dir = await getTemporaryDirectory();
        final file = File(p.join(dir.path, 'paisa_transactions.csv'));
        await file.writeAsString(csvText);
        await SharePlus.instance.share(
          ShareParams(files: [XFile(file.path)], text: 'Transactions CSV'),
        );
      },
    );
  }

  Future<void> _smartCsvImport() async {
    final cubit = context.read<AppCubit>();
    if (cubit.state.accounts.isEmpty || cubit.state.categories.isEmpty) return;
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['csv']);
    if (picked == null || picked.files.isEmpty || picked.files.first.path == null || !mounted) return;
    final raw = await File(picked.files.first.path!).readAsString();
    final rows = CsvSmartMapper.parseRaw(raw);
    if (rows.length < 2 || !mounted) return;

    int dateCol = 0;
    int titleCol = 1;
    int amtCol = 2;
    bool skipDups = true;
    final int acctId = cubit.state.accounts.first.id!;
    final int catId = cubit.state.categories.first.id!;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Smart CSV Column Mapper'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Detected ${rows.length - 1} rows. Map columns (0-based):'),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: dateCol,
                decoration: const InputDecoration(labelText: 'Date Column'),
                items: List.generate(rows.first.length, (i) => DropdownMenuItem(value: i, child: Text('Col $i: ${rows.first[i]}'))),
                onChanged: (v) => setDlg(() => dateCol = v ?? 0),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: titleCol,
                decoration: const InputDecoration(labelText: 'Description / Merchant Column'),
                items: List.generate(rows.first.length, (i) => DropdownMenuItem(value: i, child: Text('Col $i: ${rows.first[i]}'))),
                onChanged: (v) => setDlg(() => titleCol = v ?? 1),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: amtCol,
                decoration: const InputDecoration(labelText: 'Amount Column'),
                items: List.generate(rows.first.length, (i) => DropdownMenuItem(value: i, child: Text('Col $i: ${rows.first[i]}'))),
                onChanged: (v) => setDlg(() => amtCol = v ?? 2),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Skip duplicate transactions'),
                value: skipDups,
                onChanged: (v) => setDlg(() => skipDups = v),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Import')),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;

    final mapped = CsvSmartMapper.mapRows(
      rows,
      CsvColumnMapping(dateCol: dateCol, titleCol: titleCol, amountCol: amtCol),
    );
    final msg = await cubit.importMappedCsv(
      rows: mapped,
      accountId: acctId,
      fallbackCategoryId: catId,
      skipDuplicates: skipDups,
    );
    if (mounted && msg != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Encrypted Backup & Smart CSV')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PaisaFilledCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Local JSON Backup (Optional Encryption)', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                TextField(
                  controller: _passCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Passphrase (leave blank for plain JSON)',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _exportBackup,
                        icon: const Icon(Icons.upload_file_rounded),
                        label: const Text('Export'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: _restoreBackup,
                        icon: const Icon(Icons.restore_rounded),
                        label: const Text('Restore'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          PaisaFilledCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Bank / Card CSV Tools', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: _smartCsvImport,
                        icon: const Icon(Icons.table_chart_outlined),
                        label: const Text('Smart CSV Import'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: _exportCsv,
                        icon: const Icon(Icons.download_rounded),
                        label: const Text('Export CSV'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
