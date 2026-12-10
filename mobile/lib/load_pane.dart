import 'dart:async';

import 'package:flutter/material.dart';

import 'ui.dart';

/// Keeps the last successful result visible if a later refresh fails.
class LoadPane<T extends Object> extends StatefulWidget {
  const LoadPane({
    super.key,
    required this.load,
    required this.content,
    this.interval,
  });
  final Future<T> Function() load;
  final List<Widget> Function(T, Future<void> Function()) content;
  final Duration? interval;
  @override
  State<LoadPane<T>> createState() => _LoadPaneState<T>();
}

class _LoadPaneState<T extends Object> extends State<LoadPane<T>> {
  T? _data;
  String? _error;
  Future<void>? _inFlight;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _refresh();
    if (widget.interval != null) {
      _timer = Timer.periodic(widget.interval!, (_) {
        if (mounted &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed &&
            ModalRoute.of(context)?.isCurrent == true) {
          _refresh();
        }
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() =>
      _inFlight ??= _fetch().whenComplete(() => _inFlight = null);
  Future<void> _afterChange() async {
    final waiting = _inFlight;
    if (waiting != null) await waiting;
    if (mounted) await _refresh();
  }

  Future<void> _fetch() async {
    try {
      final data = await widget.load();
      if (mounted) {
        setState(() {
          _data = data;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_data == null && _error == null) {
      return const Center(child: CircularProgressIndicator());
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      child: PageList(
        children: [
          if (_error != null) Notice(_error!, action: _refresh, isError: true),
          if (_data != null) ...widget.content(_data!, _afterChange),
        ],
      ),
    );
  }
}
