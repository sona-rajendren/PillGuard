import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api.dart';
import '../data.dart';
import '../ui.dart';

class _DrugFields {
  _DrugFields([Json? rx])
    : name = TextEditingController(text: rx?['name']),
      dose = TextEditingController(text: rx?['dose']),
      times = TextEditingController(text: (rx?['times'] as List?)?.join(', ')),
      purpose = TextEditingController(text: rx?['purpose']),
      instructions = TextEditingController(text: rx?['instructions']),
      form = TextEditingController(text: rx?['form'] ?? 'tablet'),
      color = TextEditingController(text: rx?['color'] ?? 'White'),
      pillsRemaining = TextEditingController(
        text: rx?['pillsRemaining']?.toString() ?? '30',
      );

  final TextEditingController name,
      dose,
      times,
      purpose,
      instructions,
      form,
      color,
      pillsRemaining;

  void dispose() {
    for (final field in [
      name,
      dose,
      times,
      purpose,
      instructions,
      form,
      color,
      pillsRemaining,
    ]) {
      field.dispose();
    }
  }
}

class PrescriptionEditor extends StatefulWidget {
  const PrescriptionEditor({super.key, required this.patientId, this.rx});
  final String patientId;
  final Json? rx;
  @override
  State<PrescriptionEditor> createState() => _PrescriptionEditorState();
}

class _PrescriptionEditorState extends State<PrescriptionEditor> {
  late final List<_DrugFields> _drugs;
  late final TextEditingController _notes;
  DateTime? _end;
  String? _error;
  bool _busy = false;
  final _timePattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');
  @override
  void initState() {
    super.initState();
    final rx = widget.rx;
    _drugs = rx == null
        ? [_DrugFields()]
        : records(rx['drugs']).map(_DrugFields.new).toList();
    _notes = TextEditingController(text: rx?['notes']);
    if (rx?['endDate'] != null) {
      _end = DateTime.parse((rx!['endDate'] as String).substring(0, 10));
    }
  }

  @override
  void dispose() {
    for (final d in _drugs) {
      d.dispose();
    }
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final drugs = <Json>[];
      for (final row in _drugs) {
        final name = row.name.text.trim(), dose = row.dose.text.trim();
        final times =
            row.times.text.split(',').map((t) => t.trim()).toSet().toList()
              ..sort();
        if (name.isEmpty || dose.isEmpty) {
          throw const ApiException(
            'Enter the medicine name and prescribed dose for each row.',
          );
        }
        if (times.any((t) => !_timePattern.hasMatch(t))) {
          throw const ApiException('Use 24-hour times, such as 08:00, 20:00.');
        }
        if (drugs.any(
          (d) => (d['name'] as String).toLowerCase() == name.toLowerCase(),
        )) {
          throw const ApiException(
            'Combine the times for the same medicine in one row.',
          );
        }
        final pillsCount = int.tryParse(row.pillsRemaining.text.trim());
        drugs.add({
          'name': name,
          'dose': dose,
          'times': times,
          'purpose': row.purpose.text.trim(),
          'instructions': row.instructions.text.trim(),
          'form': row.form.text.trim(),
          'color': row.color.text.trim(),
          'pillsRemaining': pillsCount,
          'totalPills': pillsCount,
        });
      }
      final body = <String, dynamic>{
        'drugs': drugs,
        'notes': _notes.text.trim(),
        'endDate': _end == null ? null : DateFormat('yyyy-MM-dd').format(_end!),
      };
      String message = 'Prescription saved.';
      if (widget.rx == null) {
        final response = await Api.post('/prescriptions', {
          ...body,
          'patientId': widget.patientId,
        });
        if (response['interaction']?['summary'] != null) {
          message = "Prescription saved. ${response['interaction']['summary']}";
        }
      } else {
        await Api.put("/prescriptions/${widget.rx!['_id']}", body);
      }
      if (mounted) {
        toast(context, message);
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.rx == null ? 'New prescription' : 'Edit prescription'),
    ),
    body: SafeArea(
      child: PageList(
        children: [
          for (final row in _drugs)
            Panel(
              key: ObjectKey(row),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Medicine details',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      if (_drugs.length > 1)
                        IconButton(
                          tooltip: 'Remove medicine',
                          icon: const Icon(Icons.remove_circle_outline),
                          onPressed: _busy
                              ? null
                              : () {
                                  setState(() => _drugs.remove(row));
                                  row.dispose();
                                },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: row.name,
                    decoration: const InputDecoration(
                      labelText: 'Medicine name (e.g. Metformin)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: row.dose,
                    decoration: const InputDecoration(
                      labelText: 'Prescribed dose (e.g. 500 mg)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: row.times,
                    decoration: const InputDecoration(
                      labelText: 'Daily times (24h)',
                      helperText: 'e.g. 08:00, 20:00',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: row.purpose,
                    decoration: const InputDecoration(
                      labelText: 'Purpose / Condition (e.g. Diabetes / BP)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: row.instructions,
                    decoration: const InputDecoration(
                      labelText: 'Instructions (e.g. Take after meals)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: row.color,
                          decoration: const InputDecoration(
                            labelText: 'Color / Shape',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: row.pillsRemaining,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Initial pill count',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _busy
                  ? null
                  : () => setState(() => _drugs.add(_DrugFields())),
              icon: const Icon(Icons.add),
              label: const Text('Add medicine'),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notes,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Notes (optional)'),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            children: [
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () async {
                        final now = DateUtils.dateOnly(DateTime.now());
                        final start = widget.rx == null
                            ? now
                            : DateUtils.dateOnly(
                                DateTime.parse(widget.rx!['startDate'])
                                    .toLocal(),
                              );
                        final first = _end != null && _end!.isBefore(start)
                            ? _end!
                            : start;
                        final initial =
                            _end ?? (now.isBefore(first) ? first : now);
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: initial,
                          firstDate: first,
                          lastDate: DateTime(initial.year + 30, 12, 31),
                        );
                        if (picked != null && mounted) {
                          setState(() => _end = picked);
                        }
                      },
                icon: const Icon(Icons.event_outlined),
                label: Text(
                  _end == null
                      ? 'Set end date'
                      : DateFormat.yMMMd().format(_end!),
                ),
              ),
              if (_end != null)
                TextButton(
                  onPressed: _busy ? null : () => setState(() => _end = null),
                  child: const Text('Clear date'),
                ),
            ],
          ),
          if (_error != null) Notice(_error!, isError: true),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(_busy ? 'Saving…' : 'Save prescription'),
          ),
        ],
      ),
    ),
  );
}
