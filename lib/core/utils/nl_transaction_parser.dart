import 'package:math_expressions/math_expressions.dart';
import 'package:paisa_lite/core/enum/enums.dart';

class ParsedQuickTransaction {
  const ParsedQuickTransaction({
    required this.amount,
    required this.title,
    required this.type,
    this.accountHint,
    this.categoryHint,
    this.tags = const [],
    this.personHint,
    this.isReimbursable = false,
  });

  final double amount;
  final String title;
  final TransactionType type;
  final String? accountHint;
  final String? categoryHint;
  final List<String> tags;
  final String? personHint;
  final bool isReimbursable;
}

/// Offline natural-language & inline math quick-entry parser.
/// Examples:
/// - "250 lunch gpay #office"
/// - "+45000 salary hdfc"
/// - "120+80 coffee @rahul reimbursable"
class NlTransactionParser {
  NlTransactionParser._();

  static final RegExp _tagRegex = RegExp(r'#([A-Za-z0-9_\-]+)');
  static final RegExp _personRegex = RegExp(r'@([A-Za-z0-9_\-]+)');
  static final RegExp _leadingExprRegex = RegExp(r'^([+\-]?\d[\d.,+\-*/()]*)\s*(.*)$');

  static ParsedQuickTransaction? parse(String rawInput) {
    final String trimmed = rawInput.trim();
    if (trimmed.isEmpty) return null;

    TransactionType type = TransactionType.expense;
    String working = trimmed;

    if (working.startsWith('+')) {
      type = TransactionType.income;
      working = working.substring(1).trim();
    } else if (working.toLowerCase().startsWith('xfer ') ||
        working.toLowerCase().startsWith('transfer ')) {
      type = TransactionType.transfer;
      working = working.replaceFirst(RegExp(r'^(xfer|transfer)\s+', caseSensitive: false), '');
    }

    final RegExpMatch? match = _leadingExprRegex.firstMatch(working);
    if (match == null) return null;

    final String exprToken = match.group(1)!.replaceAll(',', '');
    String rest = (match.group(2) ?? '').trim();

    final double? amount = _evaluateExpression(exprToken);
    if (amount == null || amount <= 0) return null;

    final List<String> tags = _tagRegex
        .allMatches(rest)
        .map((m) => m.group(1)!)
        .toList(growable: false);
    rest = rest.replaceAll(_tagRegex, '').trim();

    String? personHint;
    final RegExpMatch? personMatch = _personRegex.firstMatch(rest);
    if (personMatch != null) {
      personHint = personMatch.group(1);
      rest = rest.replaceFirst(_personRegex, '').trim();
    }

    bool isReimbursable = false;
    if (RegExp(r'\b(reimburse|reimbursable|claim)\b', caseSensitive: false).hasMatch(rest)) {
      isReimbursable = true;
      rest = rest
          .replaceAll(RegExp(r'\b(reimburse|reimbursable|claim)\b', caseSensitive: false), '')
          .trim();
    }

    final List<String> words =
        rest.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    String? accountHint;
    if (words.length >= 2) {
      final String last = words.last.toLowerCase();
      const Set<String> commonAccountTokens = {
        'cash',
        'gpay',
        'upi',
        'phonepe',
        'paytm',
        'hdfc',
        'sbi',
        'icici',
        'axis',
        'kotak',
        'card',
        'credit',
        'bank',
        'wallet',
      };
      if (commonAccountTokens.contains(last)) {
        accountHint = words.removeLast();
      }
    }

    final String title = words.isEmpty
        ? (type == TransactionType.income ? 'Income' : 'Quick Expense')
        : words.join(' ');

    return ParsedQuickTransaction(
      amount: amount,
      title: _capitalizeWords(title),
      type: type,
      accountHint: accountHint,
      tags: tags,
      personHint: personHint,
      isReimbursable: isReimbursable,
    );
  }

  static double? _evaluateExpression(String raw) {
    try {
      final double? direct = double.tryParse(raw);
      if (direct != null) return direct;
      final ShuntingYardParser p = ShuntingYardParser();
      final Expression exp = p.parse(raw);
      final double evaluated = (exp.evaluate(EvaluationType.REAL, ContextModel()) as num).toDouble();
      if (evaluated.isNaN || evaluated.isInfinite) return null;
      return double.parse(evaluated.toStringAsFixed(2));
    } catch (_) {
      return null;
    }
  }

  static String _capitalizeWords(String s) {
    return s
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }
}
