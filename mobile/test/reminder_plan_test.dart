import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pillguard/reminder_plan.dart';

void main() {
  test(
    'refresh preserves due alarms and removes only obsolete dose reminders',
    () {
      final now = DateTime.utc(2026, 11, 18, 12);
      final due = now.subtract(const Duration(minutes: 1));
      final future = now.add(const Duration(hours: 1));
      final change = planReminders(
        [
          {
            '_id': 'a',
            'status': 'pending',
            'scheduledAt': due.toIso8601String(),
          },
          {
            '_id': 'b',
            'status': 'pending',
            'scheduledAt': future.toIso8601String(),
          },
          {
            '_id': 'c',
            'status': 'taken',
            'scheduledAt': future.toIso8601String(),
          },
        ],
        [
          PendingNotificationRequest(
            1,
            null,
            null,
            'dose/a/${due.millisecondsSinceEpoch}',
          ),
          PendingNotificationRequest(
            2,
            null,
            null,
            'dose/c/${future.millisecondsSinceEpoch}',
          ),
          const PendingNotificationRequest(3, null, null, 'care-alert'),
        ],
        now,
      );
      expect(change.cancel, [2]);
      expect(change.add.single.id, 4);
      expect(change.add.single.time, future);
    },
  );
}
