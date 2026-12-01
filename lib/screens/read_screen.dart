import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/strings.dart';
import '../models/attachment.dart';
import '../models/email_item.dart';
import '../services/ai_service.dart';
import '../services/command_parser.dart';
import '../services/voice_service.dart';
import '../utils/text_utils.dart';
import '../widgets/attachment_widgets.dart';
import '../widgets/voice_widgets.dart';
import 'compose_screen.dart';
import 'media_player_screen.dart';

class ReadScreen extends StatefulWidget {
  /// The list the user opened this email from (whole inbox or search results).
  final List<EmailItem> emails;
  final int index;
  final bool autoRead;
  const ReadScreen({super.key, required this.emails, required this.index, this.autoRead = false});

  @override
  State<ReadScreen> createState() => _ReadScreenState();
}

class _ReadScreenState extends State<ReadScreen> {
  final _state = AppState.instance;
  final _voice = VoiceService.instance;
  late int _index = widget.index;
  bool _summarizing = false;
  bool _suggesting = false;
  String? _summary;
  List<String> _replies = const [];

  EmailItem get _email => widget.emails[_index];
  int get _total => widget.emails.length;
  bool get _isOnTop => mounted && (ModalRoute.of(context)?.isCurrent ?? false);

  @override
  void initState() {
    super.initState();
    if (widget.autoRead) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await _readAloud();
        if (_state.settings.handsFree && _isOnTop) await _onMic();
      });
    }
  }

  @override
  void dispose() {
    _voice.stopAll();
    super.dispose();
  }

  Future<void> _readAloud() async {
    final e = _email;
    final body = e.speakableBody;
    final media = (e.hasVideo || e.hasAudio) ? ' ${S.t('sp_has_media')}' : '';
    await _voice.speak('${S.t('sp_header', {'n': _index + 1, 'name': e.senderLabel, 'subject': e.subject})} '
        '${body.isEmpty ? '' : '$body.'}$media ${S.t('sp_end')}');
  }

  Future<void> _goTo(int newIndex) async {
    if (newIndex < 0 || newIndex >= _total) {
      await _voice.speak(S.t('sp_no_more'));
      return;
    }
    await _voice.stopAll();
    setState(() {
      _index = newIndex;
      _summary = null;
      _replies = const [];
    });
    await _readAloud();
  }

  Future<void> _playFirstMedia() async {
    final media = _email.attachments.where((a) => a.isPlayable).toList();
    if (media.isEmpty) {
      await _voice.speak(S.t('sp_none'));
      return;
    }
    await _voice.stopAll();
    if (!mounted) return;
    // Prefer video over audio when an email has both.
    media.sort((a, b) => (a.kind == AttachmentKind.video ? 0 : 1).compareTo(b.kind == AttachmentKind.video ? 0 : 1));
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MediaPlayerScreen(attachment: media.first)));
  }

  Future<void> _summarize() async {
    final ai = _state.ai;
    if (ai == null) {
      await _voice.speak(S.t('sp_ai_needed'));
      return;
    }
    setState(() => _summarizing = true);
    try {
      final s = await ai.summarize(_email);
      if (!mounted) return;
      setState(() => _summary = s);
      await _voice.speak(s);
    } on AiException catch (e) {
      if (mounted) showMessage(context, e.message);
      await _voice.speak(e.message);
    } finally {
      if (mounted) setState(() => _summarizing = false);
    }
  }

  /// Gets three AI replies, reads them out and lets the user pick one by number.
  /// Returns true if the user went on to the compose screen.
  Future<bool> _smartReplies({bool byVoice = false}) async {
    final ai = _state.ai;
    if (ai == null) {
      await _voice.speak(S.t('sp_ai_needed'));
      return false;
    }
    setState(() => _suggesting = true);
    try {
      final replies = await ai.smartReplies(_email);
      if (!mounted) return false;
      setState(() => _replies = replies);
      if (replies.isEmpty || !byVoice) return false;
      final spoken = StringBuffer();
      for (var i = 0; i < replies.length; i++) {
        spoken.write('${i + 1}: ${replies[i]} ');
      }
      final answer = await _voice.ask('$spoken. 1, 2, 3?');
      if (!mounted) return false;
      final n = (await _state.understand(answer)).number;
      if (n != null && n >= 1 && n <= replies.length) {
        await _reply(body: replies[n - 1], start: ComposeStart.voice);
        return true;
      }
      return false;
    } on AiException catch (e) {
      if (mounted) showMessage(context, e.message);
      await _voice.speak(e.message);
      return false;
    } finally {
      if (mounted) setState(() => _suggesting = false);
    }
  }

  Future<void> _reply({String? body, ComposeStart start = ComposeStart.none}) async {
    await _voice.stopAll();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ComposeScreen(replyTo: _email, initialBody: body, start: start),
    ));
  }

  Future<void> _onMic() async {
    var silent = 0;
    while (_isOnTop) {
      String heard;
      try {
        heard = await _voice.listen();
      } on VoiceException catch (e) {
        if (mounted) showMessage(context, e.message);
        return;
      }
      if (!_isOnTop) return;
      if (heard.isEmpty) {
        if (++silent >= 2 || !_state.settings.handsFree) return;
        continue;
      }
      silent = 0;
      final keepGoing = await _handle(await _state.understand(heard));
      if (!keepGoing || !_state.settings.handsFree) return;
    }
  }

  Future<bool> _handle(VoiceCommand cmd) async {
    switch (cmd.type) {
      case CommandType.next:
        await _goTo(_index + 1);
      case CommandType.previous:
        await _goTo(_index - 1);
      case CommandType.repeat:
        await _readAloud();
      case CommandType.openEmail:
        final n = cmd.number!;
        await _goTo(n == -1 ? _total - 1 : n - 1);
      case CommandType.play:
        await _playFirstMedia();
        return false;
      case CommandType.reply:
        await _reply(start: ComposeStart.voice);
        return false;
      case CommandType.videoMail:
        await _reply(start: ComposeStart.video);
        return false;
      case CommandType.voiceNote:
        await _reply(start: ComposeStart.voiceNote);
        return false;
      case CommandType.smartReply:
        if (await _smartReplies(byVoice: true)) return false;
      case CommandType.summarize:
        await _summarize();
      case CommandType.compose:
        await _voice.stopAll();
        if (!mounted) return false;
        final to = cmd.recipient == null ? null : _state.resolveRecipient(cmd.recipient!);
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ComposeScreen(initialTo: to, start: ComposeStart.voice),
        ));
        return false;
      case CommandType.back:
      case CommandType.readInbox:
      case CommandType.unread:
      case CommandType.search:
      case CommandType.clearSearch:
        await _voice.stopAll();
        if (mounted) Navigator.of(context).pop();
        return false;
      case CommandType.stop:
      case CommandType.cancel:
        await _voice.stopAll();
        return false;
      case CommandType.help:
        await _voice.speak(S.t('sp_help'));
      default:
        await _voice.speak(S.t('sp_unknown'));
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final e = _email;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasAi = _state.ai != null;
    return Scaffold(
      appBar: AppBar(
        title: Text('${_index + 1} / $_total'),
        actions: [
          IconButton(tooltip: '↑', icon: const Icon(Icons.keyboard_arrow_up_rounded), onPressed: () => _goTo(_index - 1)),
          IconButton(tooltip: '↓', icon: const Icon(Icons.keyboard_arrow_down_rounded), onPressed: () => _goTo(_index + 1)),
        ],
      ),
      floatingActionButton: MicButton(onPressed: _onMic),
      bottomNavigationBar: const VoiceStatusBar(),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 160),
        children: [
          Text(e.subject, style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 14),
          Row(
            children: [
              SenderAvatar(name: e.senderLabel, radius: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.senderLabel, style: theme.textTheme.titleMedium),
                    Text(
                      e.fromName.isNotEmpty ? e.fromEmail : friendlyDate(e.date),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Text(shortDate(e.date), style: theme.textTheme.labelMedium),
            ],
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilledButton.icon(onPressed: _readAloud, icon: const Icon(Icons.volume_up_rounded), label: Text(S.t('read_aloud'))),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(onPressed: () => _reply(), icon: const Icon(Icons.reply_rounded), label: Text(S.t('reply'))),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () => _reply(start: ComposeStart.video),
                  icon: const Icon(Icons.videocam_rounded),
                  label: Text(S.t('reply_video')),
                ),
                if (hasAi) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _suggesting ? null : () => _smartReplies(),
                    icon: _suggesting ? const _Spinner() : const Icon(Icons.quickreply_rounded),
                    label: Text(S.t('smart_replies')),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: _summarizing ? null : _summarize,
                    icon: _summarizing ? const _Spinner() : const Icon(Icons.auto_awesome_rounded),
                    label: Text(S.t('summary')),
                  ),
                ],
              ],
            ),
          ),
          if (_summary != null) ...[
            const SizedBox(height: 16),
            Card(
              color: scheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.auto_awesome_rounded, color: scheme.onSecondaryContainer),
                    const SizedBox(width: 12),
                    Expanded(child: Text(_summary!, style: theme.textTheme.bodyLarge)),
                  ],
                ),
              ),
            ),
          ],
          if (_replies.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(S.t('tap_reply'), style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            for (var i = 0; i < _replies.length; i++)
              Card(
                child: ListTile(
                  leading: CircleAvatar(radius: 14, child: Text('${i + 1}')),
                  title: Text(_replies[i]),
                  trailing: const Icon(Icons.arrow_forward_rounded),
                  onTap: () => _reply(body: _replies[i]),
                ),
              ),
          ],
          if (e.attachments.isNotEmpty) ...[
            const SizedBox(height: 20),
            Text(S.t('attachments'), style: theme.textTheme.titleSmall),
            const SizedBox(height: 8),
            AttachmentStrip(attachments: e.attachments),
          ],
          const Divider(height: 32),
          SelectableText(e.body.isEmpty ? '—' : e.body, style: theme.textTheme.bodyLarge?.copyWith(height: 1.55)),
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
}
