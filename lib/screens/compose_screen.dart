import 'package:flutter/material.dart';

import '../app_state.dart';
import '../l10n/strings.dart';
import '../models/attachment.dart';
import '../models/email_item.dart';
import '../services/ai_service.dart';
import '../services/command_parser.dart';
import '../services/media_service.dart';
import '../services/voice_service.dart';
import '../utils/text_utils.dart';
import '../widgets/attachment_widgets.dart';
import '../widgets/voice_widgets.dart';

/// What to do straight after the screen opens.
enum ComposeStart { none, voice, video, voiceNote }

class ComposeScreen extends StatefulWidget {
  final EmailItem? replyTo;
  final String? initialTo;

  /// Pre-filled message, e.g. a smart reply the user picked.
  final String? initialBody;
  final ComposeStart start;

  const ComposeScreen({
    super.key,
    this.replyTo,
    this.initialTo,
    this.initialBody,
    this.start = ComposeStart.none,
  });

  @override
  State<ComposeScreen> createState() => _ComposeScreenState();
}

class _ComposeScreenState extends State<ComposeScreen> {
  final _state = AppState.instance;
  final _voice = VoiceService.instance;
  final _media = MediaService.instance;
  final _to = TextEditingController();
  final _subject = TextEditingController();
  final _body = TextEditingController();
  final List<EmailAttachment> _attachments = [];
  bool _guiding = false;
  bool _sending = false;
  bool _polishing = false;

  static const _longListen = Duration(minutes: 2);
  static const _longPause = Duration(seconds: 4);

  @override
  void initState() {
    super.initState();
    final r = widget.replyTo;
    if (r != null) {
      _to.text = r.fromEmail;
      _subject.text = r.subject.toLowerCase().startsWith('re:') ? r.subject : 'Re: ${r.subject}';
    } else if (widget.initialTo != null) {
      _to.text = widget.initialTo!;
    }
    if (widget.initialBody != null) _body.text = widget.initialBody!;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      switch (widget.start) {
        case ComposeStart.voice:
          await _guidedFlow();
        case ComposeStart.video:
          if (await _addVideo(record: true)) await _guidedFlow();
        case ComposeStart.voiceNote:
          if (await _addVoiceNote()) await _guidedFlow();
        case ComposeStart.none:
          break;
      }
    });
  }

  @override
  void dispose() {
    _guiding = false;
    _voice.stopAll();
    _to.dispose();
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  List<String> get _recipients =>
      _to.text.split(RegExp(r'[,;\s]+')).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();

  String _recipientNames() => _recipients.map(_state.nameFor).join(', ');

  bool _stillGuiding() => mounted && _guiding;

  // ------------------------------------------------------------ attachments

  bool _accept(EmailAttachment? a) {
    if (a == null || !mounted) return false;
    final total = _attachments.fold<int>(0, (sum, x) => sum + x.bytes.length) + a.bytes.length;
    if (total > kMaxAttachmentBytes) {
      showMessage(context, S.t('too_large'));
      _voice.speak(S.t('too_large'));
      return false;
    }
    setState(() => _attachments.add(a));
    return true;
  }

  Future<bool> _addVideo({required bool record}) async {
    await _voice.stopAll();
    final a = record ? await _media.recordVideo() : await _media.pickVideo();
    final ok = _accept(a);
    if (ok) await _voice.speak(S.t('sp_attached', {'what': S.t('video_mail')}));
    return ok;
  }

  Future<bool> _addVoiceNote() async {
    await _voice.stopAll();
    if (!mounted) return false;
    final a = await showVoiceNoteRecorder(context);
    final ok = _accept(a);
    if (ok) await _voice.speak(S.t('sp_attached', {'what': S.t('voice_note')}));
    return ok;
  }

  Future<bool> _addPhoto({required bool camera}) async {
    await _voice.stopAll();
    final a = camera ? await _media.takePhoto() : await _media.pickPhoto();
    final ok = _accept(a);
    if (ok) await _voice.speak(S.t('sp_attached', {'what': S.t('photo')}));
    return ok;
  }

  // ------------------------------------------------------------ voice flow

  Future<void> _guidedFlow() async {
    if (_guiding) return;
    setState(() => _guiding = true);
    try {
      if (_recipients.isEmpty) {
        for (var attempt = 0; attempt < 3 && _recipients.isEmpty; attempt++) {
          final heard = await _voice.ask(attempt == 0 ? S.t('sp_who') : S.t('sp_retry_addr'));
          if (!_stillGuiding()) return;
          if (_isCancel(heard)) return _cancelled();
          final address = _state.resolveRecipient(heard);
          if (address != null) setState(() => _to.text = address);
        }
        if (_recipients.isEmpty) {
          await _voice.speak(S.t('sp_no_addr'));
          return;
        }
      }

      if (_subject.text.trim().isEmpty) {
        final heard = await _voice.ask(S.t('sp_subject'));
        if (!_stillGuiding()) return;
        if (_isCancel(heard)) return _cancelled();
        if (heard.isNotEmpty && !RegExp(r'\bskip\b', caseSensitive: false).hasMatch(heard)) {
          setState(() => _subject.text = capitalizeSentences(heard));
        }
      }

      // A video or voice note can be the whole message, so the text is optional then.
      if (_body.text.trim().isEmpty && _attachments.isEmpty) {
        final body = await _voice.ask(S.t('sp_body'), dictation: true, listenFor: _longListen, pauseFor: _longPause);
        if (!_stillGuiding()) return;
        if (_isCancel(body)) return _cancelled();
        _appendBody(body);
      }

      await _confirmLoop();
    } on VoiceException catch (e) {
      if (mounted) showMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _guiding = false);
    }
  }

  Future<void> _confirmLoop() async {
    for (var round = 0; round < 8; round++) {
      if (!_stillGuiding()) return;
      final summary = _body.text.trim().isEmpty
          ? _attachments.map((a) => a.filename).join(', ')
          : _body.text;
      final answer = await _voice.ask(
        '${S.t('sp_review', {'name': _recipientNames(), 'body': summary})} ${S.t('sp_confirm')}',
      );
      if (!_stillGuiding()) return;
      final cmd = await _state.understand(answer);
      if (!_stillGuiding()) return;
      switch (cmd.type) {
        case CommandType.send:
        case CommandType.yes:
          await _send();
          return;
        case CommandType.polish:
          if (_state.ai != null) {
            await _polish(speakResult: false);
          } else {
            await _voice.speak(S.t('sp_ai_needed'));
          }
        case CommandType.videoMail:
          await _addVideo(record: true);
        case CommandType.voiceNote:
          await _addVoiceNote();
        case CommandType.attachPhoto:
          await _addPhoto(camera: true);
        case CommandType.addMore:
          final more = await _voice.ask(S.t('sp_go_ahead'), dictation: true, listenFor: _longListen, pauseFor: _longPause);
          if (!_stillGuiding()) return;
          _appendBody(more);
        case CommandType.cancel:
        case CommandType.stop:
        case CommandType.no:
          return _cancelled();
        default:
          await _voice.speak(S.t('sp_unknown'));
      }
    }
  }

  Future<void> _cancelled() => _voice.speak(S.t('sp_cancelled'));

  bool _isCancel(String heard) {
    final t = CommandParser.parse(heard).type;
    return t == CommandType.cancel || t == CommandType.stop;
  }

  void _appendBody(String spoken) {
    final text = formatDictation(spoken);
    if (text.isEmpty) return;
    setState(() {
      final current = _body.text.trimRight();
      _body.text = current.isEmpty ? text : '$current ${text.trimLeft()}';
    });
  }

  /// Mic button next to a single field.
  Future<void> _dictateInto(TextEditingController field) async {
    try {
      final isBody = identical(field, _body);
      final heard = await _voice.listen(
        dictation: isBody,
        listenFor: isBody ? _longListen : const Duration(seconds: 15),
        pauseFor: isBody ? _longPause : const Duration(seconds: 3),
      );
      if (!mounted || heard.isEmpty) return;
      if (identical(field, _to)) {
        final address = _state.resolveRecipient(heard);
        if (address == null) {
          showMessage(context, '"$heard" ?');
          return;
        }
        setState(() => _to.text = _recipients.isEmpty ? address : '${_to.text.trim()}, $address');
      } else if (isBody) {
        _appendBody(heard);
      } else {
        setState(() => field.text = capitalizeSentences(heard));
      }
    } on VoiceException catch (e) {
      if (mounted) showMessage(context, e.message);
    }
  }

  // --------------------------------------------------------------- actions

  Future<void> _polish({bool speakResult = true}) async {
    final ai = _state.ai;
    if (ai == null) {
      showMessage(context, S.t('sp_ai_needed'));
      return;
    }
    if (_body.text.trim().isEmpty) return;
    setState(() => _polishing = true);
    try {
      final improved = await ai.polish(_body.text, replyingTo: widget.replyTo);
      if (!mounted) return;
      setState(() => _body.text = improved);
      if (_subject.text.trim().isEmpty) {
        final subject = await ai.suggestSubject(improved);
        if (mounted) setState(() => _subject.text = subject);
      }
      if (speakResult) await _voice.speak(improved);
    } on AiException catch (e) {
      if (mounted) showMessage(context, e.message);
      await _voice.speak(e.message);
    } finally {
      if (mounted) setState(() => _polishing = false);
    }
  }

  Future<void> _send() async {
    final to = _recipients;
    final invalid = to.where((e) => !isValidEmail(e)).toList();
    if (to.isEmpty || invalid.isNotEmpty) {
      final msg = to.isEmpty ? S.t('sp_who') : '${invalid.first} ?';
      showMessage(context, msg);
      await _voice.speak(to.isEmpty ? S.t('sp_who') : S.t('sp_no_addr'));
      return;
    }
    if (_body.text.trim().isEmpty && _attachments.isEmpty) {
      showMessage(context, S.t('sp_body'));
      return;
    }
    setState(() => _sending = true);
    try {
      var subject = _subject.text.trim();
      if (subject.isEmpty) {
        subject = _attachments.any((a) => a.kind == AttachmentKind.video)
            ? S.t('video_mail')
            : _attachments.any((a) => a.kind == AttachmentKind.audio)
                ? S.t('voice_note')
                : '(no subject)';
      }
      await _state.send(to: to, subject: subject, body: _body.text.trim(), attachments: List.of(_attachments));
      if (!mounted) return;
      _guiding = false;
      showMessage(context, S.t('email_sent'));
      Navigator.of(context).pop();
      await _voice.speak(S.t('sp_sent'));
    } catch (e) {
      if (!mounted) return;
      showMessage(context, '${S.t('sp_failed')}\n$e');
      await _voice.speak(S.t('sp_failed'));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // -------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final hasAi = _state.ai != null;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.replyTo == null ? S.t('new_email') : S.t('reply')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: FilledButton.icon(
              onPressed: _sending ? null : _send,
              icon: _sending
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.send_rounded),
              label: Text(S.t('send')),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const VoiceStatusBar(),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field(_to, S.t('to'), keyboard: TextInputType.emailAddress, icon: Icons.person_outline_rounded),
          const SizedBox(height: 12),
          _field(_subject, S.t('subject'), icon: Icons.short_text_rounded),
          const SizedBox(height: 12),
          _field(_body, S.t('message'), minLines: 7),
          const SizedBox(height: 12),

          // Attach row: video message is the headline feature, so it comes first.
          Card(
            elevation: 0,
            color: scheme.surfaceContainerHighest.withOpacity(0.5),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                alignment: WrapAlignment.spaceEvenly,
                children: [
                  _attachButton(Icons.videocam_rounded, S.t('video_mail'), () => _addVideo(record: true), highlight: true),
                  _attachButton(Icons.mic_rounded, S.t('voice_note'), _addVoiceNote),
                  _attachButton(Icons.photo_camera_rounded, S.t('photo'), () => _addPhoto(camera: true)),
                  PopupMenuButton<String>(
                    tooltip: S.t('gallery'),
                    onSelected: (v) => v == 'video' ? _addVideo(record: false) : _addPhoto(camera: false),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'video', child: ListTile(leading: const Icon(Icons.video_library_rounded), title: Text('${S.t('video_mail')} · ${S.t('gallery')}'))),
                      PopupMenuItem(value: 'photo', child: ListTile(leading: const Icon(Icons.photo_library_rounded), title: Text('${S.t('photo')} · ${S.t('gallery')}'))),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.photo_library_outlined),
                        const SizedBox(width: 6),
                        Text(S.t('gallery')),
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_attachments.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(S.t('attachments'), style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 8),
            AttachmentStrip(
              attachments: _attachments,
              onRemove: (i) => setState(() => _attachments.removeAt(i)),
            ),
          ],
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _guiding
                  ? FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: scheme.error),
                      onPressed: () {
                        setState(() => _guiding = false);
                        _voice.stopAll();
                      },
                      icon: const Icon(Icons.stop_rounded),
                      label: Text(S.t('stop_voice')),
                    )
                  : FilledButton.tonalIcon(
                      onPressed: _guidedFlow,
                      icon: const Icon(Icons.record_voice_over_rounded),
                      label: Text(S.t('write_by_voice')),
                    ),
              if (hasAi)
                OutlinedButton.icon(
                  onPressed: _polishing ? null : () => _polish(),
                  icon: _polishing
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome_rounded),
                  label: Text(S.t('ai_polish')),
                ),
              OutlinedButton.icon(
                onPressed: () => _voice.speak('${_recipientNames()}. ${_subject.text}. ${_body.text}'),
                icon: const Icon(Icons.volume_up_rounded),
                label: Text(S.t('read_back')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _attachButton(IconData icon, String label, VoidCallback onTap, {bool highlight = false}) {
    final scheme = Theme.of(context).colorScheme;
    return TextButton.icon(
      style: highlight
          ? TextButton.styleFrom(backgroundColor: scheme.primaryContainer, foregroundColor: scheme.onPrimaryContainer)
          : null,
      onPressed: onTap,
      icon: Icon(icon),
      label: Text(label),
    );
  }

  Widget _field(TextEditingController c, String label,
      {int minLines = 1, TextInputType? keyboard, IconData? icon}) {
    return TextField(
      controller: c,
      minLines: minLines,
      maxLines: minLines == 1 ? 1 : null,
      keyboardType: keyboard ?? (minLines > 1 ? TextInputType.multiline : TextInputType.text),
      textCapitalization: keyboard == null ? TextCapitalization.sentences : TextCapitalization.none,
      autocorrect: keyboard == null,
      decoration: InputDecoration(
        labelText: label,
        alignLabelWithHint: minLines > 1,
        prefixIcon: icon == null ? null : Icon(icon),
        filled: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
        suffixIcon: IconButton(
          tooltip: label,
          icon: const Icon(Icons.mic_none_rounded),
          onPressed: () => _dictateInto(c),
        ),
      ),
    );
  }
}
