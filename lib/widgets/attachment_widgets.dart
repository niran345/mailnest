import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../models/attachment.dart';
import '../screens/media_player_screen.dart';
import '../services/media_service.dart';
import 'voice_widgets.dart';

IconData attachmentIcon(AttachmentKind kind) => switch (kind) {
      AttachmentKind.video => Icons.videocam_rounded,
      AttachmentKind.audio => Icons.graphic_eq_rounded,
      AttachmentKind.image => Icons.image_rounded,
      AttachmentKind.file => Icons.attach_file_rounded,
    };

/// A card for one attachment: play video/audio, view a photo, or save a file.
class AttachmentCard extends StatelessWidget {
  final EmailAttachment attachment;
  final VoidCallback? onRemove;
  const AttachmentCard({super.key, required this.attachment, this.onRemove});

  Future<void> _open(BuildContext context) async {
    final a = attachment;
    if (a.isPlayable) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => MediaPlayerScreen(attachment: a)));
    } else if (a.kind == AttachmentKind.image) {
      await showDialog<void>(
        context: context,
        builder: (_) => Dialog(
          clipBehavior: Clip.antiAlias,
          child: InteractiveViewer(child: Image.memory(a.bytes, fit: BoxFit.contain)),
        ),
      );
    } else {
      final path = await MediaService.instance.saveCopy(a);
      if (context.mounted) showMessage(context, '${S.t('saved_to')} $path');
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = attachment;
    final scheme = Theme.of(context).colorScheme;
    final isImage = a.kind == AttachmentKind.image;
    return SizedBox(
      width: 150,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: () => _open(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 92,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (isImage)
                      Image.memory(a.bytes, fit: BoxFit.cover, cacheWidth: 300)
                    else
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: a.kind == AttachmentKind.video
                                ? [const Color(0xFF7C4DFF), const Color(0xFF3D5AFE)]
                                : [scheme.primaryContainer, scheme.tertiaryContainer],
                          ),
                        ),
                        child: Icon(
                          a.isPlayable ? Icons.play_circle_fill_rounded : attachmentIcon(a.kind),
                          size: 44,
                          color: a.kind == AttachmentKind.video ? Colors.white : scheme.onPrimaryContainer,
                        ),
                      ),
                    if (onRemove != null)
                      Positioned(
                        top: 2,
                        right: 2,
                        child: IconButton.filledTonal(
                          visualDensity: VisualDensity.compact,
                          tooltip: S.t('cancel'),
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: onRemove,
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Row(
                  children: [
                    Icon(attachmentIcon(a.kind), size: 16, color: scheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(a.filename, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelMedium),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
                child: Text(a.sizeLabel, style: Theme.of(context).textTheme.labelSmall),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AttachmentStrip extends StatelessWidget {
  final List<EmailAttachment> attachments;
  final void Function(int index)? onRemove;
  const AttachmentStrip({super.key, required this.attachments, this.onRemove});

  @override
  Widget build(BuildContext context) {
    if (attachments.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 168,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: attachments.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, i) => AttachmentCard(
          attachment: attachments[i],
          onRemove: onRemove == null ? null : () => onRemove!(i),
        ),
      ),
    );
  }
}

/// Bottom sheet that records a voice note. Returns the note, or null if cancelled.
Future<EmailAttachment?> showVoiceNoteRecorder(BuildContext context) async {
  final media = MediaService.instance;
  if (!await media.startVoiceNote()) {
    if (context.mounted) showMessage(context, 'Microphone permission is needed to record.');
    return null;
  }
  if (!context.mounted) return null;
  final stop = await showModalBottomSheet<bool>(
    context: context,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => const _RecorderSheet(),
  );
  if (stop == true) return media.stopVoiceNote();
  await media.cancelVoiceNote();
  return null;
}

class _RecorderSheet extends StatefulWidget {
  const _RecorderSheet();

  @override
  State<_RecorderSheet> createState() => _RecorderSheetState();
}

class _RecorderSheetState extends State<_RecorderSheet> {
  static const _max = Duration(minutes: 3);
  final _watch = Stopwatch()..start();
  double _level = 0;
  late final _levelSub = MediaService.instance.voiceLevel().listen((l) {
    if (mounted) setState(() => _level = l);
    if (_watch.elapsed >= _max && mounted) Navigator.of(context).pop(true);
  });

  @override
  void initState() {
    super.initState();
    _levelSub; // start listening
  }

  @override
  void dispose() {
    _levelSub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final e = _watch.elapsed;
    final time = '${e.inMinutes.toString().padLeft(2, '0')}:${e.inSeconds.remainder(60).toString().padLeft(2, '0')}';
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(S.t('recording'), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(time, style: Theme.of(context).textTheme.displaySmall),
            const SizedBox(height: 20),
            AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 90 + 50 * _level,
              height: 90 + 50 * _level,
              decoration: BoxDecoration(shape: BoxShape.circle, color: scheme.error.withOpacity(0.2)),
              alignment: Alignment.center,
              child: IconButton.filled(
                iconSize: 40,
                style: IconButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
                tooltip: S.t('tap_to_stop'),
                icon: const Icon(Icons.stop_rounded),
                onPressed: () => Navigator.of(context).pop(true),
              ),
            ),
            const SizedBox(height: 8),
            Text(S.t('tap_to_stop')),
            const SizedBox(height: 12),
            TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(S.t('cancel'))),
          ],
        ),
      ),
    );
  }
}
