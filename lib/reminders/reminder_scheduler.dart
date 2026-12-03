import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:lotse_core/lotse_core.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Plant lokale Benachrichtigungen. Es gibt keinen Server: Die Termine
/// liegen nur im Benachrichtigungssystem des Geräts.
abstract class ReminderScheduler {
  /// Ersetzt alle geplanten Erinnerungen durch [reminders].
  Future<void> replaceAll(List<PlannedReminder> reminders);
}

/// Für Tests: merkt sich nur den letzten Stand.
class RecordingReminderScheduler implements ReminderScheduler {
  List<PlannedReminder> current = const [];
  int calls = 0;

  @override
  Future<void> replaceAll(List<PlannedReminder> reminders) async {
    calls++;
    current = reminders;
  }
}

/// Umsetzung mit flutter_local_notifications.
class LocalNotificationScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _init;
  bool _askedPermission = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'erinnerungen',
      'Erinnerungen',
      channelDescription: 'Fristen und Einreichen bei Beihilfe und PKV',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
  );

  Future<void> _initialize() async {
    tzdata.initializeTimeZones();
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
    } catch (e) {
      debugPrint('Zeitzone nicht erkannt, nutze UTC: $e');
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Erst fragen, wenn es wirklich etwas zu erinnern gibt.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  Future<void> _requestPermission() async {
    if (_askedPermission) return;
    _askedPermission = true;
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: false, sound: true);
  }

  @override
  Future<void> replaceAll(List<PlannedReminder> reminders) async {
    await (_init ??= _initialize());
    await _plugin.cancelAllPendingNotifications();
    if (reminders.isEmpty) return;
    await _requestPermission();
    for (final r in reminders) {
      await _plugin.zonedSchedule(
        id: r.id,
        title: r.title,
        body: r.body,
        scheduledDate: tz.TZDateTime(
            tz.local, r.at.year, r.at.month, r.at.day, r.at.hour, r.at.minute),
        notificationDetails: _details,
        // Ungefähr pünktlich reicht, dafür braucht es keine Sonderrechte.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: r.personId,
      );
    }
  }
}
