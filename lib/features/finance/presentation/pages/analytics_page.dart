import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:paisa_lite/core/utils/fx_converter.dart';
import 'package:paisa_lite/core/widgets/charts_painter.dart';
import 'package:paisa_lite/features/finance/presentation/cubit/app_cubit.dart';
import 'package:paisa_theme/paisa_theme.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class AnalyticsPage extends StatelessWidget {
  const AnalyticsPage({super.key});

  Future<void> _exportPdf(BuildContext context, AppState state) async {
    final insights = state.monthlyInsights;
    if (insights == null) return;
    final doc = pw.Document();
    final sym = state.currentUser?.currencyCode ?? 'INR';

    doc.addPage(
      pw.Page(
        build: (pw.Context _) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('Paisa Lite Monthly Financial Report',
                style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 10),
            pw.Text('Profile: ${state.currentUser?.name ?? "Personal"}'),
            pw.Text('Income: $sym ${insights.monthIncome.toStringAsFixed(2)}'),
            pw.Text('Expense: $sym ${insights.monthExpense.toStringAsFixed(2)}'),
            pw.Text('Daily Velocity: $sym ${insights.dailyVelocity.toStringAsFixed(2)}/day'),
            pw.SizedBox(height: 14),
            pw.Text('Category Breakdown:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
            ...insights.categoryTotals.entries.map((e) {
              final cat = state.categories.where((c) => c.id == e.key).firstOrNull?.name ?? 'Uncategorized';
              return pw.Text('• $cat: $sym ${e.value.toStringAsFixed(2)}');
            }),
          ],
        ),
      ),
    );
    await Printing.layoutPdf(onLayout: (_) async => doc.save());
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppCubit>().state;
    final insights = state.monthlyInsights;
    final sym = FxConverter.symbolFor(state.currentUser?.currencyCode ?? 'INR');
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;

    final List<DonutSlice> slices = (insights?.categoryTotals.entries ?? const Iterable<MapEntry<int, double>>.empty())
        .map((e) {
      final cat = state.categories.where((c) => c.id == e.key).firstOrNull;
      return DonutSlice(
        label: cat?.name ?? 'General',
        value: e.value,
        color: Color(cat?.colorValue ?? Theme.of(context).colorScheme.primary.toARGB32()),
      );
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Isolate Analytics & Reports'),
        actions: [
          IconButton(
            tooltip: 'Export PDF Report',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => _exportPdf(context, state),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          PaisaFilledCard(
            child: Column(
              children: [
                CategoryDonutChart(slices: slices),
                const SizedBox(height: 14),
                if (slices.isEmpty)
                  const Text('No expense data for this month yet.')
                else
                  ...slices.map((s) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Container(width: 12, height: 12, decoration: BoxDecoration(color: s.color, shape: BoxShape.circle)),
                            const SizedBox(width: 8),
                            Expanded(child: Text(s.label)),
                            Text('$sym${s.value.toStringAsFixed(0)}', style: const TextStyle(fontWeight: FontWeight.w700)),
                          ],
                        ),
                      )),
              ],
            ),
          ),
          const SizedBox(height: 14),
          PaisaFilledCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Daily Spending Velocity', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                SpendingTrendChart(
                  dailyTotals: insights?.dailyExpenses ?? const {},
                  daysInMonth: daysInMonth,
                  accentColor: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 8),
                Text(insights?.topInsight ?? ''),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
