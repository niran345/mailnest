import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/strings.dart';
import '../models/app_settings.dart';
import '../services/voice_service.dart';
import 'setup_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _state = AppState.instance;
  late final _apiKey = TextEditingController(text: _state.settings.claudeApiKey);
  late final _model = TextEditingController(text: _state.settings.claudeModel);
  late double _rate = _state.settings.speechRate;
  bool _obscureKey = true;

  @override
  void dispose() {
    _apiKey.dispose();
    _model.dispose();
    super.dispose();
  }

  Future<void> _save(AppSettings s) => _state.updateSettings(s);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = _state.settings;
    return Scaffold(
      appBar: AppBar(title: Text(S.t('settings'))),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          _header('Voice'),
          ListTile(
            title: Text(S.t('speed')),
            subtitle: Slider(
              value: _rate,
              min: 0.2,
              max: 0.8,
              divisions: 12,
              label: _rate < 0.45 ? 'Slow' : (_rate > 0.55 ? 'Fast' : 'Normal'),
              onChanged: (v) => setState(() => _rate = v),
              onChangeEnd: (v) => _save(s.copyWith(speechRate: v)),
            ),
            trailing: IconButton(
              tooltip: 'Test voice',
              icon: const Icon(Icons.play_arrow_rounded),
              onPressed: () => VoiceService.instance.speak('This is how MailNest will read your emails.'),
            ),
          ),
          ListTile(
            title: Text(S.t('language')),
            subtitle: const Text('Screens · dictation · read-aloud'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: DropdownButtonFormField<String>(
              value: kLanguages.containsKey(s.language) ? s.language : '',
              isExpanded: true,
              decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
              items: [
                for (final e in kLanguages.entries) DropdownMenuItem(value: e.key, child: Text(e.value)),
              ],
              onChanged: (v) async {
                await _save(s.copyWith(language: v ?? ''));
                if (mounted) setState(() {});
              },
            ),
          ),
          SwitchListTile(
            title: Text(S.t('hands_free')),
            subtitle: Text(S.t('hands_free_desc')),
            value: s.handsFree,
            onChanged: (v) async {
              await _save(s.copyWith(handsFree: v));
              if (mounted) setState(() {});
            },
          ),
          SwitchListTile(
            title: Text(S.t('auto_read')),
            value: s.autoRead,
            onChanged: (v) async {
              await _save(s.copyWith(autoRead: v));
              if (mounted) setState(() {});
            },
          ),
          const Divider(),
          _header('AI assistant (optional)'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Add a Claude API key from console.anthropic.com to turn on AI polish for your '
              'dictated emails, smart replies, and spoken summaries of long emails. The key stays on this phone.',
              style: theme.textTheme.bodyMedium,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _apiKey,
              obscureText: _obscureKey,
              autocorrect: false,
              decoration: InputDecoration(
                labelText: 'Claude API key',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(_obscureKey ? Icons.visibility : Icons.visibility_off),
                  onPressed: () => setState(() => _obscureKey = !_obscureKey),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: TextField(
              controller: _model,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Model', border: OutlineInputBorder()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: FilledButton(
              onPressed: () async {
                await _save(s.copyWith(claudeApiKey: _apiKey.text.trim(), claudeModel: _model.text.trim()));
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('AI settings saved')));
              },
              child: const Text('Save AI settings'),
            ),
          ),
          const Divider(),
          _header('Account'),
          ListTile(
            leading: const Icon(Icons.account_circle_rounded),
            title: Text(_state.account?.email ?? ''),
            subtitle: Text(_state.account?.imapHost ?? ''),
          ),
          ListTile(
            leading: Icon(Icons.logout_rounded, color: theme.colorScheme.error),
            title: Text(S.t('sign_out'), style: TextStyle(color: theme.colorScheme.error)),
            onTap: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Sign out?'),
                  content: const Text('Your saved password will be removed from this phone.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sign out')),
                  ],
                ),
              );
              if (ok != true) return;
              await _state.signOut();
              if (!context.mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const SetupScreen()),
                (_) => false,
              );
            },
          ),
          const SizedBox(height: 24),
          Center(child: Text('MailNest 1.0.0', style: theme.textTheme.bodySmall)),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _header(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}
