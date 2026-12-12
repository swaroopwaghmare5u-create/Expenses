import 'package:flutter_test/flutter_test.dart';
import 'package:paisa_lite/core/enum/enums.dart';
import 'package:paisa_lite/core/services/csv_smart_mapper.dart';
import 'package:paisa_lite/core/services/receipt_ocr_service.dart';
import 'package:paisa_lite/core/utils/crypto_backup.dart';
import 'package:paisa_lite/core/utils/fx_converter.dart';
import 'package:paisa_lite/core/utils/nl_transaction_parser.dart';
import 'package:paisa_lite/core/utils/upi_sms_parser.dart';
import 'package:paisa_lite/features/finance/domain/entities/models.dart';

void main() {
  group('NlTransactionParser', () {
    test('parses expense with math expression, account hint, person, tag & reimbursable', () {
      final parsed = NlTransactionParser.parse('120+80 lunch @rahul #office reimbursable gpay');
      expect(parsed, isNotNull);
      expect(parsed!.amount, 200.0);
      expect(parsed.type, TransactionType.expense);
      expect(parsed.title, 'Lunch');
      expect(parsed.accountHint, 'gpay');
      expect(parsed.personHint, 'rahul');
      expect(parsed.tags, ['office']);
      expect(parsed.isReimbursable, isTrue);
    });

    test('parses income with leading plus', () {
      final parsed = NlTransactionParser.parse('+50000 salary hdfc');
      expect(parsed, isNotNull);
      expect(parsed!.amount, 50000.0);
      expect(parsed.type, TransactionType.income);
      expect(parsed.accountHint, 'hdfc');
    });
  });

  group('UpiSmsParser', () {
    test('parses UPI debit alert and extracts amount, last4 & merchant', () {
      final alert = UpiSmsParser.parse(
        'Rs. 349.50 debited from A/c XX4821 via UPI to SWIGGY on 12-12-26. Ref 123456.',
      );
      expect(alert, isNotNull);
      expect(alert!.amount, 349.50);
      expect(alert.type, TransactionType.expense);
      expect(alert.accountLast4, '4821');
      expect(alert.paymentMethodHint, 'UPI');
      expect(alert.merchant.toUpperCase(), contains('SWIGGY'));
    });

    test('ignores OTP messages', () {
      final alert = UpiSmsParser.parse('Your OTP for Rs. 500 transaction is 123456');
      expect(alert, isNull);
    });
  });

  group('CsvSmartMapper', () {
    test('maps flexible columns cleanly', () {
      final rows = CsvSmartMapper.parseRaw('Date,Merchant,Amount\n2026-12-01,Uber,-180\n2026-12-02,Salary,+45000');
      final mapped = CsvSmartMapper.mapRows(
        rows,
        const CsvColumnMapping(dateCol: 0, titleCol: 1, amountCol: 2),
      );
      expect(mapped.length, 2);
      expect(mapped[0].type, TransactionType.expense);
      expect(mapped[0].amount, 180.0);
      expect(mapped[1].type, TransactionType.income);
      expect(mapped[1].amount, 45000.0);
    });
  });

  group('CryptoBackupCipher', () {
    test('encrypts and decrypts JSON with integrity check', () {
      const sample = '{"accounts":[{"name":"HDFC","balance":1200}]}';
      final enc = CryptoBackupCipher.encryptJson(sample, 'my-secret-pass');
      expect(enc, contains(CryptoBackupCipher.magicHeader));
      final dec = CryptoBackupCipher.decryptJson(enc, 'my-secret-pass');
      expect(dec, sample);
      expect(
        () => CryptoBackupCipher.decryptJson(enc, 'wrong-pass'),
        throwsFormatException,
      );
    });
  });

  group('ReceiptOcrService & FxConverter & Rules', () {
    test('extracts merchant and grand total from OCR text', () {
      final parsed = ReceiptOcrService.parseReceiptText('DMart Supermarket\nMilk 60\nGrand Total: Rs. 645.00');
      expect(parsed.merchantName, 'DMart Supermarket');
      expect(parsed.totalAmount, 645.0);
    });

    test('converts currencies cleanly', () {
      final fx = FxConverter(baseCurrency: 'INR');
      expect(fx.toBase(10, 'USD'), 845.0);
    });

    test('matches contains and regex rules', () {
      const rule = CategorizationRuleModel(
        userId: 1,
        pattern: 'swiggy',
        matchType: MatchRuleType.contains,
      );
      expect(rule.matches('SWIGGY INSTAMART'), isTrue);
    });
  });
}
