import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api.dart';
import '../data.dart';
import '../load_pane.dart';
import '../ui.dart';
import 'prescription_editor.dart';

class CarePlan extends StatelessWidget {
  const CarePlan({super.key, required this.patientId});
  final String patientId;

  Future<List<dynamic>> _load() => Future.wait([
    Api.get('/patients/$patientId'),
    Api.get('/prescriptions?patientId=$patientId'),
    Api.get('/doses/adherence/$patientId?range=7d'),
  ]);

  @override
  Widget build(BuildContext context) => LoadPane<List<dynamic>>(
    load: _load,
    content: (data, refresh) {
      final p = (data[0] is Map<String, dynamic>)
          ? data[0] as Json
          : <String, dynamic>{};
      final prescriptions = records(data[1]);
      final adherence = (data[2] is Map<String, dynamic>)
          ? data[2] as Json
          : <String, dynamic>{};
      final thresholds = (p['thresholds'] is Map<String, dynamic>)
          ? p['thresholds'] as Json
          : <String, dynamic>{};
      final doctor = Api.role == 'doctor';

      Future<void> editRx([Json? rx]) async {
        final changed = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (_) =>
                PrescriptionEditor(patientId: patientId, rx: rx),
          ),
        );
        if (changed == true) await refresh();
      }

      Future<void> manage(Json rx, String action) async {
        if (action == 'edit') {
          await editRx(rx);
          return;
        }
        final delete = action == 'delete';
        final next = rx['status'] == 'active' ? 'completed' : 'active';
        final label = delete
            ? 'Delete'
            : next == 'active'
            ? 'Reactivate'
            : 'Complete';
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('$label prescription?'),
            content: Text(
              delete
                  ? 'This removes the prescription and its pending doses. Recorded dose history is kept.'
                  : next == 'active'
                  ? 'Doses within this prescription’s dates will appear on the schedule again.'
                  : 'Pending doses from this prescription will be removed from the schedule.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(label),
              ),
            ],
          ),
        );
        if (ok != true || !context.mounted) return;
        try {
          final path = "/prescriptions/${rx['_id']}";
          if (delete) {
            await Api.delete(path);
          } else {
            await Api.put(path, {'status': next});
          }
          await refresh();
        } catch (e) {
          if (context.mounted) toast(context, '$e');
        }
      }

      return [
        _Adherence(adherence),
        const Heading('Prescriptions'),
        if (doctor)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FilledButton.icon(
              onPressed: editRx,
              icon: const Icon(Icons.add),
              label: const Text('New prescription'),
            ),
          ),
        if (prescriptions.isEmpty)
          const Notice('No prescriptions on this plan yet.'),
        for (final rx in prescriptions)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    StatusTag('${rx['status'] ?? 'active'}'),
                    const Spacer(),
                    if (doctor && rx['doctorId']?.toString() == Api.userId)
                      PopupMenuButton<String>(
                        tooltip: 'Manage prescription',
                        onSelected: (s) => manage(rx, s),
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit prescription'),
                          ),
                          PopupMenuItem(
                            value: 'status',
                            child: Text(
                              rx['status'] == 'active'
                                  ? 'Complete'
                                  : 'Reactivate',
                            ),
                          ),
                          const PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                  ],
                ),
                for (final d in records(rx['drugs']))
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  drugLabel(d),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              if (d['pillsRemaining'] != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: mint,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    '📦 ${d['pillsRemaining']} left',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: teal,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (d['color'] != null || d['shape'] != null || d['form'] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '💊 ${d['color'] ?? ''} ${d['shape'] ?? ''} ${d['form'] ?? 'tablet'}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: teal,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          if (d['times'] is List && (d['times'] as List).isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '⏰ Scheduled: ${(d['times'] as List).join('  ·  ')}',
                                style: const TextStyle(color: muted, fontSize: 13),
                              ),
                            ),
                          if ((d['purpose'] ?? '').toString().trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                '🎯 Purpose: ${d['purpose']}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: teal,
                                ),
                              ),
                            ),
                          if ((d['instructions'] ?? '').toString().trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                '📝 Instructions: ${d['instructions']}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: ink,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                if ((rx['notes'] ?? '').toString().trim().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(rx['notes'].toString()),
                  ),
                if (rx['endDate'] != null)
                  Builder(
                    builder: (_) {
                      final raw = rx['endDate'].toString();
                      final formatted =
                      raw.length >= 10 ? raw.substring(0, 10) : raw;
                      return Text(
                        'Through $formatted',
                        style: const TextStyle(color: muted),
                      );
                    },
                  ),
              ],
            ),
          ),
        const Heading('Care team'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text("Doctor · ${p['doctor']?['name'] ?? 'Unassigned (${p['doctor']?['email'] ?? 'No email linked'})'}"),
              const SizedBox(height: 6),
              Text(
                "Caregivers · ${records(p['caregivers']).isEmpty ? 'None linked' : records(p['caregivers']).map((c) => c['name'] ?? '').where((n) => n.toString().isNotEmpty).join(', ')}",
              ),
              if (Api.role == 'patient') ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.badge_outlined),
                      label: const Text('Link doctor'),
                      onPressed: () async {
                        final saved = await showDialog<bool>(
                          context: context,
                          builder: (_) => _PlanDialog(patientId: patientId, isDoctor: true),
                        );
                        if (saved == true) await refresh();
                      },
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.person_add_alt),
                      label: const Text('Link caregiver'),
                      onPressed: () async {
                        final saved = await showDialog<bool>(
                          context: context,
                          builder: (_) => _PlanDialog(patientId: patientId),
                        );
                        if (saved == true) await refresh();
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const Heading('Saved alert limits'),
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Glucose · ${thresholds['glucoseMin'] ?? '—'}–${thresholds['glucoseMax'] ?? '—'} mg/dL",
              ),
              const SizedBox(height: 6),
              Text(
                "Blood pressure upper limits · ${thresholds['sysMax'] ?? '—'}/${thresholds['diaMax'] ?? '—'} mmHg",
              ),
              if (doctor)
                TextButton.icon(
                  icon: const Icon(Icons.tune),
                  label: const Text('Edit alert limits'),
                  onPressed: () async {
                    final saved = await showDialog<bool>(
                      context: context,
                      builder: (_) => _PlanDialog(
                        patientId: patientId,
                        thresholds: thresholds,
                      ),
                    );
                    if (saved == true) await refresh();
                  },
                ),
            ],
          ),
        ),
      ];
    },
  );
}

class _Adherence extends StatelessWidget {
  const _Adherence(this.data);
  final Json data;

  @override
  Widget build(BuildContext context) {
    final days = records(data['days']);
    final percent = data['percent'];
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '7-day adherence',
            style: TextStyle(color: muted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            percent == null ? 'No recorded doses' : '$percent% taken',
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.bold,
              color: ink,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Taken doses as a share of taken, missed and skipped doses.',
            style: TextStyle(color: muted),
          ),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final d in days)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Builder(
                      builder: (_) {
                        final t = (d['taken'] as num?)?.toInt() ?? 0;
                        final missed = (d['missed'] as num?)?.toInt() ?? 0;
                        final skipped = (d['skipped'] as num?)?.toInt() ?? 0;
                        final total = t + missed + skipped;
                        final parsedDate =
                        DateTime.tryParse(d['date']?.toString() ?? '');
                        final label = parsedDate != null
                            ? DateFormat('EEE, d MMM').format(parsedDate)
                            : (d['date']?.toString() ?? '');
                        final dayInitial = parsedDate != null
                            ? DateFormat('EE')
                            .format(parsedDate)
                            .substring(0, 1)
                            : '-';
                        final ratio =
                        total == 0 ? 0.0 : (t / total).clamp(0.0, 1.0);

                        return Tooltip(
                          message: '$label · $t of $total taken',
                          child: Semantics(
                            label: '$label, $t of $total taken',
                            child: Column(
                              children: [
                                Container(
                                  height: 44,
                                  alignment: Alignment.bottomCenter,
                                  decoration: BoxDecoration(
                                    color: canvas,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: FractionallySizedBox(
                                    widthFactor: 1,
                                    heightFactor: ratio,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: teal,
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  dayInitial,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PlanDialog extends StatefulWidget {
  const _PlanDialog({required this.patientId, this.thresholds, this.isDoctor = false});
  final String patientId;
  final Json? thresholds;
  final bool isDoctor;

  @override
  State<_PlanDialog> createState() => _PlanDialogState();
}

class _PlanDialogState extends State<_PlanDialog> {
  static const _limits = {
    'glucoseMin': ('Glucose minimum (mg/dL)', 20, 200),
    'glucoseMax': ('Glucose maximum (mg/dL)', 80, 600),
    'sysMax': ('Systolic maximum (mmHg)', 90, 250),
    'diaMax': ('Diastolic maximum (mmHg)', 60, 150),
  };
  late final Map<String, TextEditingController> fields;
  String? error;
  bool busy = false;

  @override
  void initState() {
    super.initState();
    fields = widget.thresholds == null
        ? {'email': TextEditingController()}
        : {
      for (final k in _limits.keys)
        k: TextEditingController(
          text: (widget.thresholds![k] ?? '').toString(),
        ),
    };
  }

  @override
  void dispose() {
    for (final f in fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final path = '/patients/${widget.patientId}';
      if (widget.thresholds == null) {
        final email = fields['email']!.text.trim();
        if (!email.contains('@')) {
          throw ApiException(
            widget.isDoctor ? 'Enter the registered doctor’s email.' : 'Enter the registered caregiver’s email.',
          );
        }
        await Api.post('$path/${widget.isDoctor ? 'doctor' : 'caregivers'}', {'email': email});
      } else {
        final body = <String, num>{};
        for (final e in _limits.entries) {
          final v = num.tryParse(fields[e.key]!.text.trim());
          final (label, min, max) = e.value;
          if (v == null || !v.isFinite || v < min || v > max) {
            throw ApiException('$label must be between $min and $max.');
          }
          body[e.key] = v;
        }
        if (body['glucoseMin']! >= body['glucoseMax']!) {
          throw const ApiException(
            'Glucose maximum must be greater than the minimum.',
          );
        }
        await Api.put('$path/thresholds', body);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => error = '$e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.thresholds == null
          ? (widget.isDoctor ? 'Link doctor' : 'Link caregiver')
          : 'Edit alert limits',
    ),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in fields.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: TextField(
                controller: e.value,
                keyboardType: e.key == 'email'
                    ? TextInputType.emailAddress
                    : const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: _limits[e.key]?.$1 ??
                      (widget.isDoctor ? 'Doctor email' : 'Caregiver email'),
                ),
              ),
            ),
          if (error != null)
            Text(error!, style: const TextStyle(color: red)),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: busy ? null : _save,
        child: Text(busy ? 'Saving…' : 'Save'),
      ),
    ],
  );
}