import 'data.dart';

/// Synthetic profiles share one in-memory record for the duration of a demo.
class DemoStore {
  DemoStore({DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    final today = _clock();
    _prescriptions.add({
      '_id': 'rx-1',
      'patientId': patientId,
      'doctorId': 'doctor-1',
      'status': 'active',
      'startDate': today.subtract(const Duration(days: 14)).toIso8601String(),
      'drugs': [
        {
          'name': 'Metformin',
          'dose': '500 mg',
          'times': ['08:00', '20:00'],
        },
        {
          'name': 'Amlodipine',
          'dose': '5 mg',
          'times': ['09:00'],
        },
      ],
      'notes': '',
    });
    for (var i = 6; i >= 0; i--) {
      final day = DateTime(today.year, today.month, today.day - i);
      _generate(day);
      final readingsAt = day.add(const Duration(hours: 7, minutes: 30));
      _vitals.addAll([
        {
          'type': 'glucose',
          'value': 118 + i * 3,
          'recordedAt': readingsAt.toIso8601String(),
        },
        {
          'type': 'bp',
          'systolic': 128 + i,
          'diastolic': 80 + i,
          'recordedAt': readingsAt.toIso8601String(),
        },
      ]);
      final rows = _dayRows(day);
      for (var j = 0; j < rows.length; j++) {
        rows[j]['status'] = i == 0 && j == 2
            ? 'pending'
            : j == 1 && i % 3 == 0
            ? 'missed'
            : 'taken';
      }
    }
    _newAlert(
      'missed_dose',
      'warning',
      'Ramesh Kumar has a missed morning dose.',
    );
  }

  static const patientId = 'patient-1';
  static const users = <String, Json>{
    'patient': {
      '_id': patientId,
      'name': 'Ramesh Kumar',
      'email': 'patient@demo.com',
      'role': 'patient',
    },
    'caregiver': {
      '_id': 'caregiver-1',
      'name': 'Anita Kumar',
      'email': 'caregiver@demo.com',
      'role': 'caregiver',
    },
    'doctor': {
      '_id': 'doctor-1',
      'name': 'Dr. Meera Rao',
      'email': 'doctor@demo.com',
      'role': 'doctor',
    },
  };
  final DateTime Function() _clock;
  final List<Json> _prescriptions = [], _doses = [], _vitals = [], _alerts = [];
  final Json _thresholds = {
    'glucoseMin': 70,
    'glucoseMax': 180,
    'sysMax': 160,
    'diaMax': 100,
  };
  int _sequence = 0;
  String _id(String prefix) => '$prefix-${++_sequence}';
  String _key(DateTime day) => day.toIso8601String().substring(0, 10);
  List<Json> _dayRows(DateTime day) =>
      _doses
          .where((d) => (d['scheduledAt'] as String).startsWith(_key(day)))
          .toList()
        ..sort(
          (a, b) => (a['scheduledAt'] as String).compareTo(
            b['scheduledAt'] as String,
          ),
        );

  void _generate(DateTime day) {
    for (final rx in _prescriptions.where((r) => r['status'] == 'active')) {
      if ((rx['startDate'] as String).substring(0, 10).compareTo(_key(day)) >
          0) {
        continue;
      }
      if (rx['endDate'] != null &&
          (rx['endDate'] as String).substring(0, 10).compareTo(_key(day)) < 0) {
        continue;
      }
      for (final drug in records(rx['drugs'])) {
        for (final time in (drug['times'] as List).cast<String>()) {
          final at = '${_key(day)}T$time:00';
          if (DateTime.parse(at).isBefore(DateTime.parse(rx['startDate']))) {
            continue;
          }
          final exists = _doses.any(
            (d) =>
                d['prescriptionId'] == rx['_id'] &&
                d['drugName'] == drug['name'] &&
                d['scheduledAt'] == at,
          );
          if (!exists) {
            _doses.add({
              '_id': _id('dose'),
              'prescriptionId': rx['_id'],
              'drugName': drug['name'],
              'dose': drug['dose'],
              'scheduledAt': at,
              'status': 'pending',
            });
          }
        }
      }
    }
  }

  Json _adherence(int range) {
    final now = _clock();
    final days = <Json>[];
    var taken = 0;
    var total = 0;
    for (var i = range - 1; i >= 0; i--) {
      final day = DateTime(now.year, now.month, now.day - i);
      final counts = {'taken': 0, 'skipped': 0, 'missed': 0};
      for (final d in _dayRows(day)) {
        final status = d['status'] as String;
        if (counts.containsKey(status)) counts[status] = counts[status]! + 1;
      }
      taken += counts['taken']!;
      total += counts.values.fold(0, (n, value) => n + value);
      days.add({'date': _key(day), ...counts});
    }
    return {
      'percent': total == 0 ? null : (taken * 100 / total).round(),
      'days': days,
    };
  }

  void _newAlert(String type, String severity, String message) {
    _alerts.insert(0, {
      '_id': _id('alert'),
      'patientId': {'_id': patientId, 'name': users['patient']!['name']},
      'type': type,
      'severity': severity,
      'message': message,
      'createdAt': _clock().toIso8601String(),
      'acknowledged': false,
    });
  }

  dynamic request(
    String role,
    String method,
    String path, [
    Json body = const {},
  ]) {
    final uri = Uri.parse(path);
    final parts = uri.pathSegments;
    final now = _clock();
    _generate(now);
    void require(String wanted) {
      if (role != wanted) {
        throw const ApiException('This action belongs to another role.');
      }
    }

    final profile = {
      'age': 68,
      'conditions': ['Type 2 Diabetes', 'Hypertension'],
      'thresholds': _thresholds,
    };
    if (method == 'GET') {
      switch (parts.first) {
        case 'patients':
          if (parts.length == 2) {
            return {
              ...users['patient']!,
              ...profile,
              'doctor': users['doctor'],
              'caregivers': [users['caregiver']],
            };
          }
          return [
            {
              ...users['patient']!,
              'profile': profile,
              'adherence': _adherence(7)['percent'],
              'openAlerts': _alerts
                  .where((a) => a['acknowledged'] == false)
                  .length,
            },
          ];
        case 'doses':
          if (parts[1] == 'today') return _dayRows(now);
          final days =
              int.tryParse(
                (uri.queryParameters['range'] ?? '30').replaceAll('d', ''),
              ) ??
              30;
          return _adherence(days.clamp(1, 90));
        case 'vitals':
          final cutoff = now.subtract(
            Duration(
              days: int.tryParse(uri.queryParameters['days'] ?? '') ?? 30,
            ),
          );
          return _vitals
              .where(
                (v) =>
                    DateTime.parse(v['recordedAt']).isAfter(cutoff) &&
                    (uri.queryParameters['type'] == null ||
                        uri.queryParameters['type'] == v['type']),
              )
              .toList()
            ..sort(
              (a, b) => (a['recordedAt'] as String).compareTo(
                b['recordedAt'] as String,
              ),
            );
        case 'alerts':
          return _alerts
              .where(
                (a) =>
                    uri.queryParameters['acknowledged'] == null ||
                    a['acknowledged'].toString() ==
                        uri.queryParameters['acknowledged'],
              )
              .toList();
        case 'prescriptions':
          return _prescriptions.reversed.toList();
      }
    }
    if (method == 'POST' && parts.first == 'doses') {
      require('patient');
      final dose = _doses.firstWhere((d) => d['_id'] == parts[1]);
      if (dose['status'] == 'taken' || dose['status'] == 'skipped') {
        throw const ApiException('This dose has already been recorded.');
      }
      dose['status'] = parts.last == 'skip' ? 'skipped' : 'taken';
      return dose;
    }
    if (method == 'POST' && parts.first == 'vitals') {
      require('patient');
      final reading = {...body, 'recordedAt': now.toIso8601String()};
      _vitals.add(reading);
      final glucose = body['type'] == 'glucose';
      final outside = glucose
          ? body['value'] < _thresholds['glucoseMin'] ||
                body['value'] > _thresholds['glucoseMax']
          : body['systolic'] > _thresholds['sysMax'] ||
                body['diastolic'] > _thresholds['diaMax'];
      if (outside) {
        final critical = glucose
            ? body['value'] < _thresholds['glucoseMin'] ||
                  body['value'] > _thresholds['glucoseMax'] * 1.5
            : body['systolic'] > _thresholds['sysMax'] + 40;
        final value = glucose
            ? "${body['value']} mg/dL"
            : "${body['systolic']}/${body['diastolic']} mmHg";
        _newAlert(
          'threshold',
          critical ? 'critical' : 'warning',
          'Ramesh Kumar recorded $value outside the saved limits.',
        );
      }
      return {'vital': reading, 'alert': outside ? _alerts.first : null};
    }
    if (method == 'PUT' && parts.first == 'alerts') {
      final alert = _alerts.firstWhere((a) => a['_id'] == parts[1]);
      alert['acknowledged'] = true;
      return alert;
    }
    if (method == 'POST' && parts.last == 'caregivers') {
      require('patient');
      if (body['email'].toString().toLowerCase() !=
          users['caregiver']!['email']) {
        throw const ApiException('The sample caregiver is caregiver@demo.com.');
      }
      return {'caregiver': users['caregiver']};
    }
    if (method == 'PUT' && parts.last == 'thresholds') {
      require('doctor');
      _thresholds.addAll(body);
      return _thresholds;
    }
    if (parts.first == 'prescriptions') {
      require('doctor');
      if (method == 'POST') {
        final rx = {
          '_id': _id('rx'),
          ...body,
          'doctorId': users['doctor']!['_id'],
          'status': 'active',
          'startDate': now.toIso8601String(),
        };
        _prescriptions.add(rx);
        return {'prescription': rx, 'interaction': null};
      }
      final rx = _prescriptions.firstWhere((r) => r['_id'] == parts[1]);
      if (method == 'PUT') rx.addAll(body);
      if (method == 'DELETE') _prescriptions.remove(rx);
      _doses.removeWhere(
        (d) => d['prescriptionId'] == rx['_id'] && d['status'] == 'pending',
      );
      return rx;
    }
    throw const ApiException('Connect to a live server to use this feature.');
  }
}
