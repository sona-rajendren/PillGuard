import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api.dart';
import '../data.dart';
import '../load_pane.dart';
import '../notifications.dart';
import '../ui.dart';
import 'care_plan.dart';
import 'tools.dart';
import 'vitals.dart';

class PatientHome extends StatefulWidget {
  const PatientHome({super.key});
  @override
  State<PatientHome> createState() => _PatientHomeState();
}

class _PatientHomeState extends State<PatientHome> {
  int _tab = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(['Today', 'Vitals', 'Care plan', 'Medicine tools'][_tab]),
      actions: const [SessionActions()],
    ),
    body: SafeArea(
      top: false,
      child: [
        const TodayTab(),
        VitalsTab(patientId: Api.userId, canRecord: true),
        CarePlan(patientId: Api.userId),
        ToolsTab(patientId: Api.userId),
      ][_tab],
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: (v) => setState(() => _tab = v),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.today_outlined), label: 'Today'),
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

class TodayTab extends StatefulWidget {
  const TodayTab({super.key});
  @override
  State<TodayTab> createState() => _TodayTabState();
}

class _TodayTabState extends State<TodayTab> {
  Future<(List<Json>, bool)> _load() async {
    final doses = records(await Api.get('/doses/today'));
    var enabled = true;
    if (mounted && !Api.demo && nativeMobile) {
      enabled = await Notifier.scheduleDoses(doses);
    }
    return (doses, enabled);
  }

  @override
  Widget build(BuildContext context) => LoadPane<(List<Json>, bool)>(
    load: _load,
    interval: const Duration(minutes: 1),
    content: (data, refresh) {
      final (doses, reminders) = data;
      final taken = doses.where((d) => d['status'] == 'taken').length;
      final pending = doses.where((d) => d['status'] == 'pending').length;
      return [
        SummaryPanel(
          label: DateFormat('EEEE, d MMMM').format(DateTime.now()),
          title: '$taken of ${doses.length} taken',
          detail: pending == 0
              ? 'No pending doses on today’s schedule.'
              : '$pending ${pending == 1 ? 'dose still pending' : 'doses still pending'}.',
          icon: Icons.medication_outlined,
          progress: doses.isEmpty ? null : taken / doses.length,
        ),
        const Heading('Dose schedule'),
        if (!reminders)
          const Notice(
            'Device reminders are unavailable. You can still record your doses here.',
          ),
        if (doses.isEmpty)
          const Notice(
            'Your schedule is empty. Medicines from your doctor’s active prescriptions appear here.',
          ),
        for (final d in doses)
          DoseCard(key: ValueKey(d['_id']), dose: d, refresh: refresh),
        if (Api.demo)
          const Text(
            'Sample schedule · Changes are visible to the demo care team.',
            style: TextStyle(color: muted),
          ),
      ];
    },
  );
}

class DoseCard extends StatefulWidget {
  const DoseCard({super.key, required this.dose, this.refresh});
  final Json dose;
  final Future<void> Function()? refresh;
  @override
  State<DoseCard> createState() => _DoseCardState();
}

class _DoseCardState extends State<DoseCard> {
  bool _busy = false;
  Future<void> _record(String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final id = widget.dose['_id'];
      if (action == 'photo') {
        final image = await choosePhoto(context);
        if (!mounted || image == null) return;
        await Api.upload('/doses/$id/confirm', 'photo', image);
      } else {
        await Api.post(
          '/doses/$id/${action == 'skip' ? 'skip' : 'confirm'}',
          {},
        );
      }
      if (mounted) {
        toast(
          context,
          action == 'skip'
              ? 'Dose marked as skipped.'
              : 'Dose recorded as taken.',
        );
        await widget.refresh?.call();
      }
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.dose;
    final status = d['status'] as String;
    final canLog =
        widget.refresh != null && {'pending', 'missed'}.contains(status);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.schedule, color: muted, size: 17),
              const SizedBox(width: 6),
              Expanded(
                child: Text(doseTime(d), style: const TextStyle(color: muted)),
              ),
              StatusTag(status),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            drugLabel(d),
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
          ),
          if (canLog) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                OutlinedButton(
                  onPressed: _busy ? null : () => _record('taken'),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.check, size: 18),
                      SizedBox(width: 6),
                      Text('Mark taken'),
                    ],
                  ),
                ),
                if (!Api.demo)
                  IconButton(
                    onPressed: _busy ? null : () => _record('photo'),
                    tooltip: 'Record with blister photo',
                    icon: const Icon(Icons.photo_camera_outlined),
                  ),
                if (status == 'pending')
                  TextButton(
                    onPressed: _busy ? null : () => _record('skip'),
                    child: const Text('Skip'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
