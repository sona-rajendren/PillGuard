import 'package:flutter/material.dart';

import '../api.dart';
import '../data.dart';
import '../load_pane.dart';
import '../notifications.dart';
import '../ui.dart';
import 'care_plan.dart';
import 'patient_home.dart' show DoseCard;
import 'tools.dart';
import 'vitals.dart';

class MonitorHome extends StatefulWidget {
  const MonitorHome({super.key});
  @override
  State<MonitorHome> createState() => _MonitorHomeState();
}

class _MonitorHomeState extends State<MonitorHome> {
  int _tab = 0;
  final _seen = <String>{};
  bool _first = true;
  Future<(List<Json>, List<Json>)> _load() async {
    final result = await Future.wait([
      Api.get('/patients'),
      Api.get('/alerts?acknowledged=false'),
    ]);
    final alerts = records(result[1]);
    if (mounted) {
      for (final a in alerts) {
        final id = a['_id'] as String;
        if (_seen.add(id) && !_first && !Api.demo) await Notifier.showAlert(id);
        if (!mounted) break;
      }
      _first = false;
    }
    return (records(result[0]), alerts);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_tab == 0 ? 'Care circle' : 'Alert inbox'),
      actions: const [SessionActions()],
    ),
    body: SafeArea(
      child: LoadPane<(List<Json>, List<Json>)>(
        load: _load,
        interval: const Duration(seconds: 45),
        content: (data, refresh) {
          final (patients, alerts) = data;
          if (_tab == 1) {
            return [
              SummaryPanel(
                label: 'Open alerts',
                title: '${alerts.length} to review',
                detail:
                    'Acknowledging an alert removes it from the shared inbox.',
                icon: Icons.notifications_outlined,
              ),
              const Heading('Attention queue'),
              if (alerts.isEmpty)
                const Notice(
                  'There are no open alerts for your linked patients.',
                ),
              for (final a in alerts)
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              cap((a['type'] as String).replaceAll('_', ' ')),
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          StatusTag(a['severity']),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(a['message']),
                      Text(
                        stamp(a['createdAt']),
                        style: const TextStyle(color: muted),
                      ),
                      TextButton.icon(
                        icon: const Icon(Icons.done),
                        label: const Text('Acknowledge'),
                        onPressed: () async {
                          try {
                            await Api.put("/alerts/${a['_id']}/ack", {});
                            await refresh();
                          } catch (e) {
                            if (context.mounted) toast(context, '$e');
                          }
                        },
                      ),
                    ],
                  ),
                ),
            ];
          }
          final pulse = alerts.any((a) => a['severity'] == 'critical')
              ? 'Attend'
              : alerts.isEmpty
              ? 'Steady'
              : 'Review';
          return [
            SummaryPanel(
              label: 'Care Pulse',
              title: pulse,
              detail:
                  "${patients.length} linked ${patients.length == 1 ? 'patient' : 'patients'} · ${alerts.length} open ${alerts.length == 1 ? 'alert' : 'alerts'}",
              icon: Icons.monitor_heart_outlined,
            ),
            if (alerts.isNotEmpty)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => setState(() => _tab = 1),
                  child: const Text('Review alerts'),
                ),
              ),
            Heading(
              Api.role == 'doctor' ? 'Assigned patients' : 'Linked patients',
            ),
            if (patients.isEmpty)
              Notice(
                Api.role == 'doctor'
                    ? 'Patients can enter your registered email when creating their account.'
                    : 'Ask a patient to link your registered email from their care plan.',
              ),
            for (final p in patients)
              Panel(
                padding: 4,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: mint,
                    foregroundColor: teal,
                    child: Text(
                      (p['name'] as String)[0].toUpperCase(),
                    ),
                  ),
                  title: Text(
                    p['name'],
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    [
                      if (((p['profile']?['conditions'] ?? []) as List).isNotEmpty)
                        ((p['profile']?['conditions'] ?? []) as List).join(', '),
                      p['adherence'] == null
                          ? 'No adherence data'
                          : "${p['adherence']}% taken in 7 days",
                    ].join('\n'),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await Navigator.push<void>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PatientDetailScreen(patient: p),
                      ),
                    );
                    if (context.mounted) await refresh();
                  },
                ),
              ),
          ];
        },
      ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: (i) => setState(() => _tab = i),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.people_outline),
          label: 'Patients',
        ),
        NavigationDestination(
          icon: Icon(Icons.notifications_outlined),
          label: 'Alerts',
        ),
      ],
    ),
  );
}

class PatientDetailScreen extends StatefulWidget {
  const PatientDetailScreen({super.key, required this.patient});
  final Json patient;
  @override
  State<PatientDetailScreen> createState() => _PatientDetailScreenState();
}

class _PatientDetailScreenState extends State<PatientDetailScreen> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) {
    final id = widget.patient['_id'] as String;
    return Scaffold(
      appBar: AppBar(title: Text(widget.patient['name'])),
      body: SafeArea(
        top: false,
        child: [
          LoadPane<List<Json>>(
            load: () async =>
                records(await Api.get('/doses/today?patientId=$id')),
            content: (rows, _) => [
              const Heading('Today’s dose schedule'),
              if (rows.isEmpty)
                const Notice('No doses are scheduled for today.'),
              for (final row in rows)
                DoseCard(key: ValueKey(row['_id']), dose: row),
            ],
          ),
          VitalsTab(patientId: id, canRecord: false),
          CarePlan(patientId: id),
          ToolsTab(patientId: id),
        ][_tab],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            label: 'Schedule',
          ),
          NavigationDestination(
            icon: Icon(Icons.monitor_heart_outlined),
            label: 'Vitals',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            label: 'Care plan',
          ),
          NavigationDestination(
            icon: Icon(Icons.document_scanner_outlined),
            label: 'Tools',
          ),
        ],
      ),
    );
  }
}
