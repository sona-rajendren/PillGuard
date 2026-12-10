import 'package:flutter/material.dart';

import '../api.dart';
import '../ui.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.startupMessage});
  final String? startupMessage;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController(),
      _email = TextEditingController(),
      _pass = TextEditingController(),
      _doc = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _register = false, _busy = false, _visible = false;
  String _role = 'patient';
  String? _error;

  @override
  void dispose() {
    for (final c in [_name, _email, _pass, _doc]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_register) {
        await Api.register({
          'name': _name.text.trim(),
          'email': _email.text.trim(),
          'password': _pass.text,
          'role': _role,
          if (_role == 'patient' && _doc.text.trim().isNotEmpty)
            'doctorEmail': _doc.text.trim(),
        });
      } else {
        await Api.login(_email.text.trim(), _pass.text);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _emailError(String? value) =>
      (value ?? '').trim().contains('@') ? null : 'Enter an email address.';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Row(
        children: [
          Icon(Icons.health_and_safety_rounded, color: teal),
          SizedBox(width: 8),
          Text('PillGuard'),
        ],
      ),
      actions: [
        IconButton(
          onPressed: _busy
              ? null
              : () => showDialog<void>(
                  context: context,
                  builder: (_) => const _ServerDialog(),
                ),
          tooltip: 'Server address',
          icon: const Icon(Icons.tune_rounded),
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SummaryPanel(
                  label: 'Medication & care',
                  title: _register
                      ? 'Join your care circle'
                      : 'Welcome to PillGuard',
                  detail: 'Keep track of doses, readings and the people supporting your care.',
                  icon: Icons.medication_outlined,
                ),
                Heading(_register ? 'Create an account' : 'Sign in'),
                if (widget.startupMessage != null)
                  Notice(widget.startupMessage!),
                Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_register) ...[
                        TextFormField(
                          controller: _name,
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                          ),
                          validator: (v) => (v ?? '').trim().length >= 2
                              ? null
                              : 'Enter your name.',
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          value: _role,
                          decoration: const InputDecoration(labelText: 'Role'),
                          items: ['patient', 'doctor', 'caregiver']
                              .map(
                                (r) => DropdownMenuItem(
                                  value: r,
                                  child: Text(cap(r)),
                                ),
                              )
                              .toList(),
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _role = v!),
                        ),
                        const SizedBox(height: 10),
                        if (_role == 'patient') ...[
                          TextFormField(
                            controller: _doc,
                            keyboardType: TextInputType.emailAddress,
                            decoration: const InputDecoration(
                              labelText: "Doctor’s email (optional)",
                            ),
                            validator: (v) => (v ?? '').trim().isEmpty
                                ? null
                                : _emailError(v),
                          ),
                          const SizedBox(height: 10),
                        ],
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        validator: _emailError,
                        autofillHints: const [AutofillHints.email],
                        decoration: const InputDecoration(labelText: 'Email'),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        controller: _pass,
                        obscureText: !_visible,
                        autofillHints: [
                          _register
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        validator: (v) =>
                            (v ?? '').isEmpty || (_register && v!.length < 6)
                            ? (_register
                                  ? 'Use at least 6 characters.'
                                  : 'Enter your password.')
                            : null,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Password',
                          suffixIcon: IconButton(
                            tooltip: _visible
                                ? 'Hide password'
                                : 'Show password',
                            icon: Icon(
                              _visible
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _visible = !_visible),
                          ),
                        ),
                      ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            _error!,
                            style: const TextStyle(color: red),
                          ),
                        ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: Text(
                          _busy
                              ? 'Connecting…'
                              : _register
                              ? 'Create account'
                              : 'Sign in',
                        ),
                      ),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _form.currentState?.reset();
                                _register = !_register;
                                _error = null;
                              }),
                        child: Text(
                          _register
                              ? 'Already registered? Sign in'
                              : 'Create an account',
                        ),
                      ),
                    ],
                  ),
                ),
                if (!_register)
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Explore a demo',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 17,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Choose a sample profile. Changes are shared across roles until you restart the app.',
                          style: TextStyle(color: muted),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            for (final role in [
                              'patient',
                              'doctor',
                              'caregiver',
                            ])
                              OutlinedButton(
                                onPressed: _busy
                                    ? null
                                    : () => Api.startDemo(role),
                                child: Text(cap(role)),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _ServerDialog extends StatefulWidget {
  const _ServerDialog();
  @override
  State<_ServerDialog> createState() => _ServerDialogState();
}

class _ServerDialogState extends State<_ServerDialog> {
  final _address = TextEditingController(text: Api.baseUrl);
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _address.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final value = Api.normalizeUrl(_address.text);
      if (!await Api.ping(value)) {
        if (mounted) {
          setState(
            () => _error = 'The health check failed. Check the address and that the server is running.',
          );
        }
        return;
      }
      await Api.setBaseUrl(value);
      if (mounted) {
        toast(context, 'Connected to $value');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Server address'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'On a phone, enter your computer’s Wi-Fi address and port, or use the HTTPS address of your server.',
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _address,
            enabled: !_busy,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'API address'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: red)),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'Testing…' : 'Test & save'),
      ),
    ],
  );
}
