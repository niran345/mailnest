import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/strings.dart';
import '../models/email_item.dart';
import '../services/command_parser.dart';
import '../services/voice_service.dart';
import '../utils/text_utils.dart';
import '../widgets/voice_widgets.dart';
import 'compose_screen.dart';
import 'read_screen.dart';
import 'settings_screen.dart';

class InboxScreen extends StatefulWidget {
  final bool welcome;
  const InboxScreen({super.key, this.welcome = false});

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  final _state = AppState.instance;
  final _voice = VoiceService.instance;
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _state.refreshInbox();
      if (widget.welcome) await _voice.speak(S.t('sp_welcome'));
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _isOnTop => mounted && (ModalRoute.of(context)?.isCurrent ?? false);

  /// One listen -> act cycle. In hands-free mode it keeps going until the user
  /// says stop, leaves the screen, or stays silent twice.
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

  /// Returns true if hands-free mode should listen again afterwards.
  Future<bool> _handle(VoiceCommand cmd) async {
    final list = _state.visible;
    switch (cmd.type) {
      case CommandType.readInbox:
        _clearSearch();
        await _readListAloud();
      case CommandType.unread:
        _state.setFilter(unread: true);
        await _readListAloud();
      case CommandType.search:
        _search.text = cmd.query ?? '';
        _state.setFilter(text: cmd.query ?? '');
        await _readListAloud();
      case CommandType.clearSearch:
        _clearSearch();
        await _voice.speak(S.t('sp_count', {'n': _state.inbox.length}));
      case CommandType.openEmail:
        final n = cmd.number ?? 1;
        final index = n == -1 ? list.length - 1 : n - 1;
        if (index < 0 || index >= list.length) {
          await _voice.speak(S.t('sp_no_more'));
        } else {
          await _open(list, index, autoRead: true);
          return false;
        }
      case CommandType.next:
      case CommandType.repeat:
      case CommandType.play:
        if (list.isEmpty) {
          await _voice.speak(S.t('sp_none'));
        } else {
          await _open(list, 0, autoRead: true);
          return false;
        }
      case CommandType.compose:
        await _compose(spokenRecipient: cmd.recipient, start: ComposeStart.voice);
        return false;
      case CommandType.videoMail:
        await _compose(spokenRecipient: cmd.recipient, start: ComposeStart.video);
        return false;
      case CommandType.voiceNote:
        await _compose(spokenRecipient: cmd.recipient, start: ComposeStart.voiceNote);
        return false;
      case CommandType.refresh:
        await _state.refreshInbox();
        await _voice.speak(S.t('sp_count', {'n': _state.inbox.length}));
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

  void _clearSearch() {
    _search.clear();
    _state.clearFilter();
  }

  Future<void> _readListAloud() async {
    final list = _state.visible;
    if (list.isEmpty) {
      await _voice.speak(S.t('sp_none'));
      return;
    }
    final buf = StringBuffer('${S.t('sp_count', {'n': list.length})} ');
    final count = list.length < 5 ? list.length : 5;
    for (var i = 0; i < count; i++) {
      final e = list[i];
      buf.write('${S.t('sp_item', {'n': i + 1, 'name': e.senderLabel, 'subject': e.subject})} ');
    }
    buf.write(S.t('sp_open_hint'));
    await _voice.speak(buf.toString());
  }

  Future<void> _open(List<EmailItem> list, int index, {bool autoRead = false}) async {
    await _voice.stopAll();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReadScreen(emails: list, index: index, autoRead: autoRead || _state.settings.autoRead),
    ));
  }

  Future<void> _compose({String? spokenRecipient, ComposeStart start = ComposeStart.none}) async {
    await _voice.stopAll();
    if (!mounted) return;
    final to = spokenRecipient == null ? null : _state.resolveRecipient(spokenRecipient);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ComposeScreen(initialTo: to, start: start),
    ));
  }

  String _greeting() {
    final h = DateTime.now().hour;
    final name = (_state.account?.name ?? '').split(' ').first;
    final hello = h < 12 ? 'Good morning' : (h < 17 ? 'Good afternoon' : 'Good evening');
    if (!S.isEnglish) return name.isEmpty ? '👋' : '👋 $name';
    return name.isEmpty ? hello : '$hello, $name';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      floatingActionButton: MicButton(onPressed: _onMic),
      bottomNavigationBar: const VoiceStatusBar(),
      body: ListenableBuilder(
        listenable: _state,
        builder: (context, _) {
          final list = _state.visible;
          return RefreshIndicator(
            onRefresh: _state.refreshInbox,
            child: CustomScrollView(
              slivers: [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 168,
                  flexibleSpace: FlexibleSpaceBar(
                    titlePadding: const EdgeInsetsDirectional.only(start: 20, bottom: 14),
                    title: Text(S.t('inbox'), style: TextStyle(color: scheme.onPrimaryContainer, fontWeight: FontWeight.w700)),
                    background: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [scheme.primaryContainer, scheme.tertiaryContainer],
                        ),
                      ),
                      child: SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 64, 20, 0),
                          child: Text(_greeting(),
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(color: scheme.onPrimaryContainer)),
                        ),
                      ),
                    ),
                  ),
                  actions: [
                    IconButton(tooltip: S.t('read_aloud'), icon: const Icon(Icons.campaign_rounded), onPressed: _readListAloud),
                    IconButton(
                      tooltip: S.t('settings'),
                      icon: const Icon(Icons.settings_rounded),
                      onPressed: () async {
                        await _voice.stopAll();
                        if (!context.mounted) return;
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const SettingsScreen()));
                        if (mounted) setState(() {}); // language may have changed
                      },
                    ),
                  ],
                ),
                SliverToBoxAdapter(child: _quickActions()),
                SliverToBoxAdapter(child: _searchBar()),
                if (_state.loading && _state.inbox.isEmpty)
                  const SliverFillRemaining(hasScrollBody: false, child: Center(child: CircularProgressIndicator()))
                else if (_state.error != null && _state.inbox.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _Message(
                      icon: Icons.cloud_off_rounded,
                      text: _state.error!,
                      action: FilledButton(onPressed: _state.refreshInbox, child: Text(S.t('try_again'))),
                    ),
                  )
                else if (list.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: _Message(
                      icon: Icons.inbox_rounded,
                      text: _state.filter.isEmpty && !_state.unreadOnly ? S.t('no_emails') : S.t('no_match'),
                      action: const SizedBox.shrink(),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: list.length,
                    itemBuilder: (context, i) => _EmailTile(
                      email: list[i],
                      number: i + 1,
                      onTap: () => _open(list, i),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 140)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _quickActions() {
    Widget action(IconData icon, String label, ComposeStart start, Color color) => Expanded(
          child: Card(
            elevation: 0,
            color: color.withOpacity(0.14),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _compose(start: start),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Column(
                  children: [
                    Icon(icon, color: color, size: 28),
                    const SizedBox(height: 6),
                    Text(label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge),
                  ],
                ),
              ),
            ),
          ),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      child: Row(
        children: [
          action(Icons.edit_rounded, S.t('new_email'), ComposeStart.none, const Color(0xFF3D5AFE)),
          action(Icons.videocam_rounded, S.t('video_mail'), ComposeStart.video, const Color(0xFF7C4DFF)),
          action(Icons.mic_rounded, S.t('voice_note'), ComposeStart.voiceNote, const Color(0xFF00897B)),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SearchBar(
            controller: _search,
            hintText: S.t('search_hint'),
            leading: const Icon(Icons.search_rounded),
            elevation: const WidgetStatePropertyAll(0),
            onChanged: (v) => _state.setFilter(text: v),
            trailing: [
              if (_search.text.isNotEmpty)
                IconButton(icon: const Icon(Icons.close_rounded), onPressed: _clearSearch),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: Text(S.t('unread_only')),
                selected: _state.unreadOnly,
                onSelected: (v) => _state.setFilter(unread: v),
              ),
              ActionChip(
                avatar: const Icon(Icons.help_outline_rounded, size: 18),
                label: Text(S.t('what_can_i_say')),
                onPressed: () => _voice.speak(S.t('sp_help')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmailTile extends StatelessWidget {
  final EmailItem email;
  final int number;
  final VoidCallback onTap;
  const _EmailTile({required this.email, required this.number, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final weight = email.seen ? FontWeight.normal : FontWeight.w700;
    final preview = email.speakableBody;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SenderAvatar(
              name: email.senderLabel,
              badge: CircleAvatar(
                radius: 10,
                backgroundColor: scheme.surface,
                child: Text('$number', style: theme.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.bold)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(email.senderLabel, maxLines: 1, overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(fontWeight: weight)),
                      ),
                      if (email.hasVideo) Icon(Icons.videocam_rounded, size: 18, color: scheme.primary),
                      if (email.hasAudio) Icon(Icons.graphic_eq_rounded, size: 18, color: scheme.primary),
                      if (email.attachments.isNotEmpty && !email.hasVideo && !email.hasAudio)
                        Icon(Icons.attach_file_rounded, size: 16, color: scheme.outline),
                      const SizedBox(width: 6),
                      Text(shortDate(email.date), style: theme.textTheme.labelSmall),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(email.subject, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: weight)),
                  if (preview.isNotEmpty)
                    Text(preview, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                ],
              ),
            ),
            if (!email.seen)
              Padding(
                padding: const EdgeInsets.only(left: 8, top: 6),
                child: CircleAvatar(radius: 4, backgroundColor: scheme.primary),
              ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget action;
  const _Message({required this.icon, required this.text, required this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            action,
          ],
        ),
      ),
    );
  }
}
