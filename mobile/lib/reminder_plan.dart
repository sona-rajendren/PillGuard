import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'data.dart';

typedef DoseReminder = ({String payload, DateTime time, int id});

/// Preserve already scheduled alarms, including an inexact alarm that is due
/// but has not been delivered by the OS yet.
({List<int> cancel, List<DoseReminder> add}) planReminders(
  List<Json> doses,
  List<PendingNotificationRequest> pending,
  DateTime now,
) {
  final wanted = <String, DateTime>{};
  for (final dose in doses.where((d) => d['status'] == 'pending')) {
    final time = DateTime.parse(dose['scheduledAt']).toUtc();
    wanted["dose/${dose['_id']}/${time.millisecondsSinceEpoch}"] = time;
  }
  final cancel = <int>[];
  final used = <int>{};
  for (final item in pending) {
    used.add(item.id);
    final key = item.payload;
    if (key != null && key.startsWith('dose/') && wanted.remove(key) == null) {
      cancel.add(item.id);
    }
  }
  final add = <DoseReminder>[];
  var id = 1;
  for (final entry in wanted.entries) {
    if (!entry.value.isAfter(now)) continue;
    while (used.contains(id)) {
      id++;
    }
    add.add((payload: entry.key, time: entry.value, id: id));
    id++;
  }
  return (cancel: cancel, add: add);
}
