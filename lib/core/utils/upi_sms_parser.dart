import 'package:paisa_lite/core/enum/enums.dart';

class ParsedBankAlert {
  const ParsedBankAlert({
    required this.amount,
    required this.type,
    required this.merchant,
    required this.rawText,
    this.accountLast4,
    this.paymentMethodHint,
    this.isCard = false,
  });

  final double amount;
  final TransactionType type;
  final String merchant;
  final String rawText;
  final String? accountLast4;
  final String? paymentMethodHint;
  final bool isCard;
}

/// Pure offline SMS / UPI / Bank notification parser.
/// Handles common Indian & international bank/UPI alert formats without network calls.
class UpiSmsParser {
  UpiSmsParser._();

  static final RegExp _amountRegex = RegExp(
    r'(?:rs\.?|inr|₹|\$|usd|eur|€)\s*([\d,]+(?:\.\d{1,2})?)',
    caseSensitive: false,
  );
  static final RegExp _acctLast4Regex = RegExp(
    r'(?:a/c|acct|account|card|xx+|ending(?:\s+with)?)\s*(?:no\.?\s*)?[x*]*(\d{4})',
    caseSensitive: false,
  );
  static final RegExp _merchantRegex = RegExp(
    r'(?:\bto\b|\bat\b|\bvia\b|\bpaid to\b|\bmerchant\b|\bvpa\b)\s+([A-Za-z0-9@._\- &]{2,40})',
    caseSensitive: false,
  );

  static ParsedBankAlert? parse(String rawText) {
    final String text = rawText.trim();
    if (text.isEmpty) return null;

    final RegExpMatch? amtMatch = _amountRegex.firstMatch(text);
    if (amtMatch == null) return null;

    final double? amount = double.tryParse(amtMatch.group(1)!.replaceAll(',', ''));
    if (amount == null || amount <= 0) return null;

    final String lower = text.toLowerCase();

    // Ignore OTPs / balance-only alerts / declined messages
    if (lower.contains('otp') ||
        lower.contains('one time password') ||
        lower.contains('declined') ||
        lower.contains('failed')) {
      return null;
    }

    final bool isCredit = lower.contains('credited') ||
        lower.contains('received') ||
        lower.contains('deposited') ||
        lower.contains('refund');
    final bool isDebit = lower.contains('debited') ||
        lower.contains('spent') ||
        lower.contains('paid') ||
        lower.contains('withdrawn') ||
        lower.contains('sent') ||
        lower.contains('purchase');

    if (!isCredit && !isDebit) return null;

    final TransactionType type =
        isCredit && !isDebit ? TransactionType.income : TransactionType.expense;

    final String? last4 = _acctLast4Regex.firstMatch(text)?.group(1);
    final bool isCard = lower.contains('card') || lower.contains('credit card');
    final String? methodHint = lower.contains('upi')
        ? 'UPI'
        : (isCard ? 'Card' : (lower.contains('netbanking') ? 'Bank' : null));

    String merchant = _extractMerchant(text) ?? (type == TransactionType.income ? 'Bank Credit' : 'UPI / Card Spend');
    merchant = merchant.replaceAll(RegExp(r'\s+'), ' ').trim();

    return ParsedBankAlert(
      amount: amount,
      type: type,
      merchant: merchant,
      rawText: text,
      accountLast4: last4,
      paymentMethodHint: methodHint,
      isCard: isCard,
    );
  }

  static String? _extractMerchant(String text) {
    final RegExpMatch? m = _merchantRegex.firstMatch(text);
    if (m == null) return null;
    String raw = m.group(1)!.trim();
    for (final stop in [' on ', ' ref ', ' uti', ' utr', ' avl ', ' bal ', '.', ',']) {
      final int idx = raw.toLowerCase().indexOf(stop);
      if (idx > 1) {
        raw = raw.substring(0, idx).trim();
      }
    }
    return raw.isEmpty ? null : raw;
  }
}
