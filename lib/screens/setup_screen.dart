import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/strings.dart';
import '../models/account.dart';
import '../services/voice_service.dart';
import 'inbox_screen.dart';

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  MailProvider _provider = kProviders.first;
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _imapHost = TextEditingController();
  final _imapPort = TextEditingController();
  final _smtpHost = TextEditingController();
  final _smtpPort = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _applyProvider(kProviders.first);
  }

  @override
  void dispose() {
    for (final c in [_name, _email, _password, _imapHost, _imapPort, _smtpHost, _smtpPort]) {
      c.dispose();
    }
    super.dispose();
  }

  void _applyProvider(MailProvider p) {
    _provider = p;
    _imapHost.text = p.imapHost;
    _imapPort.text = '${p.imapPort}';
    _smtpHost.text = p.smtpHost;
    _smtpPort.text = '${p.smtpPort}';
  }

  Future<void> _signIn() async {
    final email = _email.text.trim();
    final password = _password.text.replaceAll(' ', ''); // Google shows app passwords with spaces.
    final imapPort = int.tryParse(_imapPort.text.trim());
    final smtpPort = int.tryParse(_smtpPort.text.trim());
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Enter your email address and app password.');
      return;
    }
    if (_imapHost.text.trim().isEmpty || _smtpHost.text.trim().isEmpty || imapPort == null || smtpPort == null) {
      setState(() => _error = 'Fill in the server settings under "Advanced server settings".');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppState.instance.signIn(MailAccount(
        name: _name.text.trim(),
        email: email,
        password: password,
        imapHost: _imapHost.text.trim(),
        imapPort: imapPort,
        smtpHost: _smtpHost.text.trim(),
        smtpPort: smtpPort,
      ));
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const InboxScreen(welcome: true)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error =
          'Could not sign in. Check the email address, app password and server settings.\n\nDetails: $e');
      VoiceService.instance.speak('Sign in failed. Please check your app password.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('MailNest')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Icon(Icons.record_voice_over_rounded, size: 64, color: theme.colorScheme.primary),
            const SizedBox(height: 12),
            Text(S.t('welcome'),
                textAlign: TextAlign.center, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 24),
            DropdownButtonFormField<MailProvider>(
              value: _provider,
              decoration: InputDecoration(labelText: S.t('provider'), border: const OutlineInputBorder()),
              items: [for (final p in kProviders) DropdownMenuItem(value: p, child: Text(p.label))],
              onChanged: (p) {
                if (p != null) setState(() => _applyProvider(p));
              },
            ),
            const SizedBox(height: 8),
            Text(_provider.help, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: S.t('your_name'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: InputDecoration(labelText: S.t('email_address'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: _obscure,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: S.t('app_password'),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ExpansionTile(
              title: Text(S.t('advanced')),
              initiallyExpanded: _provider.id == 'custom',
              childrenPadding: const EdgeInsets.only(bottom: 8),
              children: [
                _serverRow('IMAP server', _imapHost, _imapPort),
                const SizedBox(height: 12),
                _serverRow('SMTP server', _smtpHost, _smtpPort),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 20),
            SizedBox(
              height: 56,
              child: FilledButton.icon(
                onPressed: _busy ? null : _signIn,
                icon: _busy
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Icon(Icons.login_rounded),
                label: Text(_busy ? S.t('connecting') : S.t('sign_in'), style: const TextStyle(fontSize: 18)),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              S.t('password_note'),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _serverRow(String label, TextEditingController host, TextEditingController port) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            controller: host,
            autocorrect: false,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: TextField(
            controller: port,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Port', border: OutlineInputBorder()),
          ),
        ),
      ],
    );
  }
}
