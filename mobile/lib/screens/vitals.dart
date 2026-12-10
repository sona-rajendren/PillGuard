import 'package:flutter/material.dart';

import '../api.dart';
import '../data.dart';
import '../load_pane.dart';
import '../ui.dart';

class VitalsTab extends StatelessWidget {
  const VitalsTab({
    super.key,
    required this.patientId,
    required this.canRecord,
  });
  final String patientId;
  final bool canRecord;
  @override
  Widget build(BuildContext context) => LoadPane<List<Json>>(
    load: () async =>
        records(await Api.get('/vitals/$patientId?days=14')).reversed.toList(),
    content: (items, refresh) => [
      if (canRecord)
        FilledButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Record a reading'),
          onPressed: () async {
            final result = await showDialog<bool>(
              context: context,
              builder: (_) => const _VitalDialog(),
            );
            if (result == true && context.mounted) await refresh();
          },
        ),
      const Heading('Readings from the last 14 days'),
      if (items.isEmpty)
        const Notice('No readings have been recorded in this period.'),
      for (final v in items)
        Panel(
          child: Row(
            children: [
              Icon(
                v['type'] == 'glucose'
                    ? Icons.water_drop_outlined
                    : Icons.favorite_outline,
                color: teal,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      v['type'] == 'glucose'
                          ? 'Blood glucose'
                          : 'Blood pressure',
                      style: const TextStyle(color: muted),
                    ),
                    Text(
                      reading(v),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 19,
                      ),
                    ),
                    Text(
                      stamp(v['recordedAt']),
                      style: const TextStyle(color: muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _VitalDialog extends StatefulWidget {
  const _VitalDialog();
  @override
  State<_VitalDialog> createState() => _VitalDialogState();
}

class _VitalDialogState extends State<_VitalDialog> {
  final _first = TextEditingController(), _second = TextEditingController();
  bool _bp = false, _busy = false;
  String? _error;
  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final a = num.tryParse(_first.text.trim()),
        b = int.tryParse(_second.text.trim());
    final ok = _bp
        ? a is int && a >= 60 && a <= 260 && b != null && b >= 30 && b <= 160
        : a != null && a.isFinite && a >= 20 && a <= 700;
    if (!ok) {
      setState(
        () => _error = _bp
            ? 'Enter whole numbers. The form accepts systolic 60–260 and diastolic 30–160.'
            : 'Enter a number from 20 to 700 mg/dL.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final r = await Api.post(
        '/vitals',
        _bp
            ? {'type': 'bp', 'systolic': a, 'diastolic': b}
            : {'type': 'glucose', 'value': a},
      );
      if (mounted) {
        toast(
          context,
          r['alert'] == null
              ? 'Reading saved.'
              : 'Reading saved. A care-team alert was created.',
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Record a reading'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<bool>(
            isExpanded: true,
            value: _bp,
            decoration: const InputDecoration(labelText: 'Reading type'),
            items: const [
              DropdownMenuItem(value: false, child: Text('Blood glucose')),
              DropdownMenuItem(value: true, child: Text('Blood pressure')),
            ],
            onChanged: _busy
                ? null
                : (v) => setState(() {
                    _bp = v!;
                    _first.clear();
                    _second.clear();
                    _error = null;
                  }),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _first,
            keyboardType: TextInputType.numberWithOptions(decimal: !_bp),
            decoration: InputDecoration(
              labelText: _bp ? 'Systolic (mmHg)' : 'Glucose (mg/dL)',
            ),
          ),
          if (_bp) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _second,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Diastolic (mmHg)'),
            ),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, style: const TextStyle(color: red)),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'Saving…' : 'Save reading'),
      ),
    ],
  );
}
