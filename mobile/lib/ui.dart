import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'api.dart';
import 'data.dart';

const ink = Color(0xff153736);
const teal = Color(0xff106756);
const canvas = Color(0xfff5f7f3);
const line = Color(0xffd9e3dc);
const mint = Color(0xffc7f0da);
const orange = Color(0xff98511c);
const red = Color(0xffa13335);
const muted = Color(0xff4c655e);

String cap(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
String stamp(String s) =>
    DateFormat('d MMM, h:mm a').format(DateTime.parse(s).toLocal());
String doseTime(Json dose) =>
    DateFormat.jm().format(DateTime.parse(dose['scheduledAt']).toLocal());
String reading(Json v) => v['type'] == 'glucose'
    ? "${v['value']} mg/dL"
    : "${v['systolic']}/${v['diastolic']} mmHg";
String drugLabel(Json d) => [
  d['drugName'] ?? d['name'],
  d['dose'],
].where((v) => v != null && v != '').join(' · ');
void toast(BuildContext context, String message) {
  final host = ScaffoldMessenger.of(context);
  host.hideCurrentSnackBar();
  host.showSnackBar(SnackBar(content: Text(message)));
}

class PageList extends StatelessWidget {
  const PageList({
    super.key,
    required this.children,
    this.padTop = 20,
    this.controller,
  });
  final List<Widget> children;
  final double padTop;
  final ScrollController? controller;
  @override
  Widget build(BuildContext context) => ListView(
    controller: controller,
    physics: const AlwaysScrollableScrollPhysics(),
    padding: EdgeInsets.fromLTRB(18, padTop, 18, 36),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ],
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = 16});
  final Widget child;
  final double padding;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          side: const BorderSide(color: line),
          borderRadius: BorderRadius.circular(18),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: EdgeInsets.all(padding), child: child),
      ),
    ),
  );
}

class SummaryPanel extends StatelessWidget {
  const SummaryPanel({
    super.key,
    required this.label,
    required this.title,
    required this.detail,
    required this.icon,
    this.progress,
  });
  final String label, title, detail;
  final IconData icon;
  final double? progress;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: ink,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: mint, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: mint,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w700,
              height: 1.1,
              letterSpacing: -0.7,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            detail,
            style: const TextStyle(color: Color(0xffe0ebe3), height: 1.35),
          ),
          if (progress != null) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(
              value: progress,
              color: mint,
              backgroundColor: const Color(0xff42625b),
              minHeight: 6,
              borderRadius: BorderRadius.circular(6),
            ),
          ],
        ],
      ),
    ),
  );
}

class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(2, 22, 2, 10),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 19,
          color: ink,
          letterSpacing: -0.4,
        ),
      ),
    ),
  );
}

class Notice extends StatelessWidget {
  const Notice(
    this.message, {
    super.key,
    this.action,
    this.label = 'Retry',
    this.isError = false,
  });
  final String message, label;
  final VoidCallback? action;
  final bool isError;
  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message, style: TextStyle(color: isError ? red : muted)),
        if (action != null) TextButton(onPressed: action, child: Text(label)),
      ],
    ),
  );
}

class StatusTag extends StatelessWidget {
  const StatusTag(this.value, {super.key});
  final String value;
  @override
  Widget build(BuildContext context) {
    final color = switch (value) {
      'missed' || 'critical' => red,
      'pending' || 'warning' || 'skipped' => orange,
      'taken' || 'active' => teal,
      _ => muted,
    };
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        cap(value),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class SessionActions extends StatelessWidget {
  const SessionActions({super.key});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (Api.demo) const StatusTag('demo'),
      IconButton(
        icon: const Icon(Icons.logout_rounded),
        tooltip: 'Sign out',
        onPressed: () async {
          try {
            await Api.logout();
          } catch (e) {
            if (context.mounted) toast(context, '$e');
          }
        },
      ),
      const SizedBox(width: 4),
    ],
  );
}
