import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as zones;
import 'package:timezone/timezone.dart' as tz;

import 'data.dart';
import 'reminder_plan.dart';

bool get nativeMobile =>
    !kIsWeb &&
    (defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS);

class Notifier {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<bool>? _ready;
  static Future<void> _queue = Future.value();
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'care_reminders',
      'PillGuard reminders',
      priority: Priority.high,
      importance: Importance.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  static Future<bool> _init() async {
    if (!nativeMobile) return false;
    zones.initializeTimeZones();
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(
          alert: true,
          sound: true,
          badge: true,
        ) ??
        false;
  }

  static Future<bool> _available() => _ready ??= _init();

  static Future<void> _ordered(Future<void> Function() operation) {
    final next = _queue.then((_) => operation());
    _queue = next.catchError((Object _) {});
    return next;
  }

  /// The API supplies UTC instants. The OS presents the actual local time.
  static Future<bool> scheduleDoses(List<Json> doses) async {
    if (!nativeMobile) return true;
    var enabled = true;
    try {
      await _ordered(() async {
        if (!await _available()) {
          enabled = false;
          return;
        }
        final change = planReminders(
          doses,
          await _plugin.pendingNotificationRequests(),
          DateTime.now(),
        );
        for (final id in change.cancel) {
          await _plugin.cancel(id);
        }
        for (final reminder in change.add) {
          await _plugin.zonedSchedule(
            reminder.id,
            'PillGuard reminder',
            'A dose is on your schedule. Open PillGuard to review it.',
            tz.TZDateTime.from(reminder.time, tz.UTC),
            _details,
            payload: reminder.payload,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
          );
        }
      });
    } catch (_) {
      _ready = null;
      return false;
    }
    return enabled;
  }

  static Future<void> clear() async {
    if (!nativeMobile) return;
    await _ordered(() async {
      try {
        await _plugin.cancelAll();
      } catch (_) {
        /* The session still closes if notifications are unavailable. */
      }
      _ready = null;
    });
  }

  static Future<void> showAlert(String id) async {
    if (!nativeMobile) return;
    try {
      await _ordered(() async {
        if (await _available()) {
          await _plugin.show(
            0x40000000 | (id.hashCode & 0x3fffffff),
            'New care alert',
            'Open PillGuard to review it.',
            _details,
          );
        }
      });
    } catch (_) {
      /* The alert remains in the inbox. */
    }
  }
}
