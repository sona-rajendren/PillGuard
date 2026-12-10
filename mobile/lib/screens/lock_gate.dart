import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';

import '../api.dart';

class LockGate extends StatefulWidget {
  const LockGate({super.key, required this.child});
  final Widget child;
  static bool pickingPhoto = false;
  @override
  State<LockGate> createState() => _LockGateState();
}

class _LockGateState extends State<LockGate> with WidgetsBindingObserver {
  final _auth = LocalAuthentication();
  bool _open = false, _busy = false, _hasOpened = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _unlock();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !_busy && !LockGate.pickingPhoto) {
      setState(() => _open = false);
    } else if (state == AppLifecycleState.resumed && !_open) {
      _unlock();
    }
  }

  Future<void> _unlock() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final supported = await _auth.isDeviceSupported();
      final ok =
          !supported ||
          await _auth.authenticate(
            localizedReason: 'Unlock PillGuard to open your care record',
            options: const AuthenticationOptions(stickyAuth: true),
          );
      if (mounted) {
        setState(() {
          _open = ok;
          _hasOpened = _hasOpened || ok;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Device authentication is unavailable. Check your screen-lock settings and retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      if (_hasOpened)
        Offstage(
          offstage: !_open,
          child: TickerMode(enabled: _open, child: widget.child),
        ),
      if (!_open)
        Positioned.fill(
          child: Material(
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.lock_outline_rounded, size: 52),
                      const SizedBox(height: 16),
                      const Text(
                        'PillGuard is locked',
                        style: TextStyle(fontSize: 24),
                      ),
                      if (_message != null)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(_message!, textAlign: TextAlign.center),
                        ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _busy ? null : _unlock,
                        child: const Text('Unlock'),
                      ),
                      const TextButton(
                        onPressed: Api.logout,
                        child: Text('Sign out'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
