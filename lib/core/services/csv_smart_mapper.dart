import 'package:csv/csv.dart';
import 'package:paisa_lite/core/enum/enums.dart';

class CsvColumnMapping {
  const CsvColumnMapping({
    required this.dateCol,
    required this.titleCol,
    required this.amountCol,
    this.typeCol,
    this.debitCol,
    this.creditCol,
    this.hasHeaderRow = true,
  });

  final int dateCol;
  final int titleCol;
  final int amountCol;
  final int? typeCol;
  final int? debitCol;
  final int? creditCol;
  final bool hasHeaderRow;
}

class MappedCsvRow {
  const MappedCsvRow({
    required this.title,
    required this.amount,
    required this.type,
    required this.timestamp,
  });

  final String title;
  final double amount;
  final TransactionType type;
  final DateTime timestamp;
}

/// Smart bank/card CSV parser with flexible column mapping and separate Debit/Credit support.
class CsvSmartMapper {
  CsvSmartMapper._();

  static List<List<dynamic>> parseRaw(String csvContent) {
    return const CsvToListConverter(eol: '\n', shouldParseNumbers: false)
        .convert(csvContent.replaceAll('\r\n', '\n'));
  }

  static List<MappedCsvRow> mapRows(
    List<List<dynamic>> rows,
    CsvColumnMapping mapping,
  ) {
    final int start = mapping.hasHeaderRow ? 1 : 0;
    final List<MappedCsvRow> out = [];

    for (int i = start; i < rows.length; i++) {
      final List<dynamic> row = rows[i];
      if (row.isEmpty) continue;

      final String title = _cell(row, mapping.titleCol).trim();
      final DateTime? date = _parseDate(_cell(row, mapping.dateCol).trim());
      if (title.isEmpty || date == null) continue;

      double? amount;
      TransactionType type = TransactionType.expense;

      if (mapping.debitCol != null && mapping.creditCol != null) {
        final double? debit = _parseAmount(_cell(row, mapping.debitCol!));
        final double? credit = _parseAmount(_cell(row, mapping.creditCol!));
        if (debit != null && debit > 0) {
          amount = debit;
          type = TransactionType.expense;
        } else if (credit != null && credit > 0) {
          amount = credit;
          type = TransactionType.income;
        }
      } else {
        final double? rawAmt = _parseAmount(_cell(row, mapping.amountCol));
        if (rawAmt != null && rawAmt != 0) {
          amount = rawAmt.abs();
          if (mapping.typeCol != null) {
            final String typeStr = _cell(row, mapping.typeCol!).toLowerCase();
            if (typeStr.contains('cr') ||
                typeStr.contains('credit') ||
                typeStr.contains('inc') ||
                typeStr.contains('deposit')) {
              type = TransactionType.income;
            }
          } else if (rawAmt > 0 && _cell(row, mapping.amountCol).trim().startsWith('+')) {
            type = TransactionType.income;
          }
        }
      }

      if (amount == null || amount <= 0) continue;
      out.add(MappedCsvRow(
        title: title,
        amount: amount,
        type: type,
        timestamp: date,
      ));
    }

    return out;
  }

  static String _cell(List<dynamic> row, int idx) {
    if (idx < 0 || idx >= row.length) return '';
    return '${row[idx] ?? ''}';
  }

  static double? _parseAmount(String raw) {
    final String cleaned = raw.replaceAll(RegExp(r'[₹$,\s]'), '');
    if (cleaned.isEmpty) return null;
    return double.tryParse(cleaned);
  }

  static DateTime? _parseDate(String raw) {
    if (raw.isEmpty) return null;
    final DateTime? iso = DateTime.tryParse(raw);
    if (iso != null) return iso;

    // dd/MM/yyyy or dd-MM-yyyy
    final RegExpMatch? m =
        RegExp(r'^(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})$').firstMatch(raw);
    if (m != null) {
      final int d = int.parse(m.group(1)!);
      final int mo = int.parse(m.group(2)!);
      int y = int.parse(m.group(3)!);
      if (y < 100) y += 2000;
      return DateTime(y, mo, d);
    }
    return null;
  }
}
