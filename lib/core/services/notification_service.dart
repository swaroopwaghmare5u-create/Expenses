import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Zero-polling notification wrapper: schedules OS-native alarms only when
/// explicitly enabled by the user (daily digest, recurring bills, card due dates).
class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tz.initializeTimeZones();
    const AndroidInitializationSettings androidInit =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings initSettings =
        InitializationSettings(android: androidInit);
    await _plugin.initialize(initSettings);
    _initialized = true;
  }

  Future<void> showBudgetPaceAlert({
    required int id,
    required String budgetName,
    required double spentPct,
  }) async {
    await init();
    const AndroidNotificationDetails details = AndroidNotificationDetails(
      'paisa_budget_alerts',
      'Budget Pace Alerts',
      channelDescription: 'Alerts when spending crosses your configured threshold',
      importance: Importance.high,
      priority: Priority.high,
    );
    await _plugin.show(
      id,
      'Budget Alert: $budgetName',
      'You have used ${spentPct.toStringAsFixed(0)}% of this budget period.',
      const NotificationDetails(android: details),
    );
  }

  Future<void> scheduleDailyDigest({
    required int hour,
    required int minute,
    required String summaryBody,
  }) async {
    await init();
    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime scheduled =
        tz.TZDateTime(tz.local, now.year, now.month, now.day, hour, minute);
    if (scheduled.isBefore(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }

    const AndroidNotificationDetails details = AndroidNotificationDetails(
      'paisa_daily_digest',
      'Daily Spending Digest',
      channelDescription: 'Optional daily spending & safe-to-spend summary',
      importance: Importance.defaultImportance,
    );

    await _plugin.zonedSchedule(
      9001,
      'Daily Paisa Summary',
      summaryBody,
      scheduled,
      const NotificationDetails(android: details),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> scheduleRecurringReminder({
    required int id,
    required String title,
    required DateTime dueDate,
  }) async {
    await init();
    final tz.TZDateTime target = tz.TZDateTime.from(dueDate, tz.local);
    if (target.isBefore(tz.TZDateTime.now(tz.local))) return;

    const AndroidNotificationDetails details = AndroidNotificationDetails(
      'paisa_recurring',
      'Recurring & Card Due Reminders',
      channelDescription: 'Reminders for upcoming bills and credit card due dates',
      importance: Importance.defaultImportance,
    );

    await _plugin.zonedSchedule(
      id,
      'Due Reminder: $title',
      'Tap to review and log this scheduled payment.',
      target,
      const NotificationDetails(android: details),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  Future<void> cancelNotification(int id) async {
    if (!_initialized) return;
    await _plugin.cancel(id);
  }

  Future<void> cancelAll() async {
    if (!_initialized) return;
    await _plugin.cancelAll();
  }
}
