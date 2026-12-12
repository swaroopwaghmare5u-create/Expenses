import 'package:flutter/services.dart';

class ExtractedReceiptFields {
  const ExtractedReceiptFields({
    required this.rawText,
    this.totalAmount,
    this.merchantName,
    this.date,
  });

  final String rawText;
  final double? totalAmount;
  final String? merchantName;
  final DateTime? date;
}

/// On-demand receipt text parser + Android native TextRecognizer channel hook.
/// Runs only when the user explicitly scans a receipt (0 background CPU/battery).
class ReceiptOcrService {
  static const MethodChannel _channel = MethodChannel('com.paisa.lite/receipt_ocr');

  Future<ExtractedReceiptFields?> scanImageFile(String imagePath) async {
    try {
      final String? text = await _channel.invokeMethod<String>(
        'recognizeText',
        {'path': imagePath},
      );
      if (text == null || text.trim().isEmpty) return null;
      return parseReceiptText(text);
    } on MissingPluginException {
      return null;
    }
  }

  static ExtractedReceiptFields parseReceiptText(String rawText) {
    final List<String> lines = rawText
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final String? merchant = lines.isNotEmpty ? lines.first : null;
    double? total;

    final RegExp totalLine = RegExp(
      r'(?:grand\s*total|total\s*amount|net\s*payable|amount\s*due|total)\s*[:\-]?\s*(?:rs\.?|inr|₹|\$)?\s*([\d,]+(?:\.\d{1,2})?)',
      caseSensitive: false,
    );

    for (final line in lines.reversed) {
      final RegExpMatch? m = totalLine.firstMatch(line);
      if (m != null) {
        total = double.tryParse(m.group(1)!.replaceAll(',', ''));
        if (total != null) break;
      }
    }

    if (total == null) {
      final RegExp anyCurrency = RegExp(r'(?:rs\.?|inr|₹|\$)\s*([\d,]+(?:\.\d{1,2})?)', caseSensitive: false);
      double best = 0;
      for (final m in anyCurrency.allMatches(rawText)) {
        final double val = double.tryParse(m.group(1)!.replaceAll(',', '')) ?? 0;
        if (val > best) best = val;
      }
      if (best > 0) total = best;
    }

    return ExtractedReceiptFields(
      rawText: rawText,
      totalAmount: total,
      merchantName: merchant,
    );
  }
}
