import 'package:get_it/get_it.dart';
import 'package:paisa_lite/core/services/database_service.dart';
import 'package:paisa_lite/core/services/notification_service.dart';
import 'package:paisa_lite/core/services/receipt_ocr_service.dart';
import 'package:paisa_lite/core/utils/fx_converter.dart';
import 'package:paisa_lite/features/finance/data/repositories/sqlite_finance_repository.dart';
import 'package:paisa_lite/features/finance/domain/repositories/finance_repository.dart';

final GetIt getIt = GetIt.instance;

Future<void> setupServiceLocator({DatabaseService? overrideDb}) async {
  if (getIt.isRegistered<FinanceRepository>()) return;

  final dbService = overrideDb ?? DatabaseService();
  final notificationService = NotificationService();
  final fxConverter = FxConverter();
  final ocrService = ReceiptOcrService();

  getIt.registerSingleton<DatabaseService>(dbService);
  getIt.registerSingleton<NotificationService>(notificationService);
  getIt.registerSingleton<FxConverter>(fxConverter);
  getIt.registerSingleton<ReceiptOcrService>(ocrService);

  final repo = SqliteFinanceRepository(
    databaseService: dbService,
    notificationService: notificationService,
  );
  await repo.init();

  getIt.registerSingleton<FinanceRepository>(repo);
}
