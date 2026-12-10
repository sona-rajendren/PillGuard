import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../api.dart';
import '../data.dart';
import '../ui.dart';
import 'lock_gate.dart';

Future<XFile?> choosePhoto(BuildContext context) async {
  final source = kIsWeb
      ? ImageSource.gallery
      : await showModalBottomSheet<ImageSource>(
          context: context,
          showDragHandle: true,
          builder: (ctx) => SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: const Text('Take a photo'),
                  onTap: () => Navigator.pop(ctx, ImageSource.camera),
                ),
                ListTile(
                  leading: const Icon(Icons.photo_library_outlined),
                  title: const Text('Choose a photo'),
                  onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                ),
              ],
            ),
          ),
        );
  if (source == null) return null;
  LockGate.pickingPhoto = true;
  try {
    return await ImagePicker().pickImage(
      source: source,
      imageQuality: 75,
      maxWidth: 1280,
    );
  } finally {
    LockGate.pickingPhoto = false;
  }
}

class ToolsTab extends StatefulWidget {
  const ToolsTab({super.key, required this.patientId});
  final String patientId;
  @override
  State<ToolsTab> createState() => _ToolsTabState();
}

class _ToolsTabState extends State<ToolsTab> {
  final _medicine = TextEditingController();
  Json? _interaction, _vision;
  String? _error;
  bool _busy = false;
  @override
  void dispose() {
    _medicine.dispose();
    super.dispose();
  }

  Future<void> _run(bool photo) async {
    if (_busy) return;
    final name = _medicine.text.trim();
    if (!photo && name.isEmpty) {
      setState(() => _error = 'Enter the medicine name.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      if (photo) {
        _vision = null;
      } else {
        _interaction = null;
      }
    });
    try {
      if (photo) {
        final image = await choosePhoto(context);
        if (image == null || !mounted) return;
        final r = await Api.upload(
          '/ai/identify-pill',
          'image',
          image,
          patientId: widget.patientId,
        ) as Json;
        if (mounted) setState(() => _vision = r);
      } else {
        final rxs = records(
          await Api.get('/prescriptions?patientId=${widget.patientId}'),
        );
        final meds = {
          for (final rx in rxs.where((rx) => rx['status'] == 'active'))
            for (final d in records(rx['drugs'])) d['name'] as String,
        };
        final r = await Api.post('/ai/interaction-check', {
          'existingMeds': meds.toList(),
          'newMed': name,
        }) as Json;
        if (mounted) setState(() => _interaction = r);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PageList(
    children: [
      if (Api.demo)
        const Notice(
          'Live sign-in enables medicine checks. Sample profiles use fictional records and keep photos on your device.',
        ),
      if (_error != null) Notice(_error!, isError: true),
      const Heading('PillGuard Vision'),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Compare a photo with the medicines on this care plan. The server sends your selected photo to its configured AI provider.',
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: Api.demo || _busy ? null : () => _run(true),
              icon: const Icon(Icons.document_scanner_outlined),
              label: const Text('Select photo for review'),
            ),
            if (_vision case final r?) ...[
              const Divider(height: 24),
              Text(r['description']?.toString() ?? 'No description returned.'),
              Text("Model suggestion: ${r['likelyDrug'] ?? 'Unknown'}"),
              Text(
                "Prescription comparison: ${switch (r['matchesPrescription']) {
                  true => 'Possible match',
                  false => 'Possible mismatch',
                  _ => 'Uncertain',
                }}",
              ),
              const SizedBox(height: 6),
              const Text(
                'A photo cannot confirm a medicine’s identity. Check the labelled packaging with your pharmacist.',
                style: TextStyle(color: muted),
              ),
            ],
          ],
        ),
      ),
      const Heading('Interaction check'),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _medicine,
              enabled: !Api.demo && !_busy,
              decoration: const InputDecoration(
                labelText: 'Medicine to compare',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: Api.demo || _busy ? null : () => _run(false),
              icon: const Icon(Icons.manage_search),
              label: const Text('Check against care plan'),
            ),
            if (_interaction case final r?) ...[
              const Divider(height: 24),
              Text(
                "Reported severity: ${r['severity'] ?? 'unknown'}",
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              Text(r['summary']?.toString() ?? ''),
              for (final d in (r['details'] as List? ?? [])) Text('• $d'),
              const SizedBox(height: 6),
              Text(
                "Source: ${r['source'] ?? 'Server'}",
                style: const TextStyle(color: muted),
              ),
              if (r['disclaimer'] != null)
                Text(
                  r['disclaimer'].toString(),
                  style: const TextStyle(color: muted),
                ),
            ],
          ],
        ),
      ),
      if (_busy) const LinearProgressIndicator(),
    ],
  );
}
