
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../l10n/strings.dart';
import '../models/attachment.dart';
import '../services/media_service.dart';
import '../widgets/voice_widgets.dart';

/// Plays a video message or voice note, with speed control and save.
class MediaPlayerScreen extends StatefulWidget {
  final EmailAttachment attachment;
  const MediaPlayerScreen({super.key, required this.attachment});

  @override
  State<MediaPlayerScreen> createState() => _MediaPlayerScreenState();
}

class _MediaPlayerScreenState extends State<MediaPlayerScreen> {
  VideoPlayerController? _controller;
  String? _error;
  double _speed = 1.0;

  bool get _isVideo => widget.attachment.kind == AttachmentKind.video;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final file = await MediaService.instance.toTempFile(widget.attachment);
      final c = VideoPlayerController.file(file);
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      c.addListener(() {
        if (mounted) setState(() {});
      });
      setState(() => _controller = c);
      await c.play();
    } catch (e) {
      if (mounted) setState(() => _error = 'This file cannot be played on this phone.\n$e');
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  String _fmt(Duration d) =>
      '${d.inMinutes.remainder(60).toString().padLeft(2, '0')}:${d.inSeconds.remainder(60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: _isVideo ? Colors.black : null,
      appBar: AppBar(
        backgroundColor: _isVideo ? Colors.black : null,
        foregroundColor: _isVideo ? Colors.white : null,
        title: Text(_isVideo ? S.t('video_mail') : S.t('voice_note')),
        actions: [
          IconButton(
            tooltip: S.t('save'),
            icon: const Icon(Icons.download_rounded),
            onPressed: () async {
              final path = await MediaService.instance.saveCopy(widget.attachment);
              if (context.mounted) showMessage(context, '${S.t('saved_to')} $path');
            },
          ),
        ],
      ),
      body: SafeArea(
        child: _error != null
            ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center)))
            : c == null
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    children: [
                      Expanded(
                        child: Center(
                          child: _isVideo
                              ? AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c))
                              : Container(
                                  width: 200,
                                  height: 200,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: LinearGradient(colors: [scheme.primary, scheme.tertiary]),
                                  ),
                                  child: Icon(Icons.graphic_eq_rounded, size: 96, color: scheme.onPrimary),
                                ),
                        ),
                      ),
                      _controls(c),
                    ],
                  ),
      ),
    );
  }

  Widget _controls(VideoPlayerController c) {
    final v = c.value;
    final fg = _isVideo ? Colors.white : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
      child: Column(
        children: [
          VideoProgressIndicator(c, allowScrubbing: true, padding: const EdgeInsets.symmetric(vertical: 10)),
          Row(
            children: [
              Text(_fmt(v.position), style: TextStyle(color: fg)),
              const Spacer(),
              Text(_fmt(v.duration), style: TextStyle(color: fg)),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                iconSize: 36,
                color: fg,
                tooltip: '-10s',
                icon: const Icon(Icons.replay_10_rounded),
                onPressed: () => c.seekTo(v.position - const Duration(seconds: 10)),
              ),
              const SizedBox(width: 12),
              IconButton.filled(
                iconSize: 48,
                tooltip: S.t('play'),
                icon: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded),
                onPressed: () {
                  if (v.isPlaying) {
                    c.pause();
                  } else {
                    if (v.position >= v.duration) c.seekTo(Duration.zero);
                    c.play();
                  }
                },
              ),
              const SizedBox(width: 12),
              IconButton(
                iconSize: 36,
                color: fg,
                tooltip: '+10s',
                icon: const Icon(Icons.forward_10_rounded),
                onPressed: () => c.seekTo(v.position + const Duration(seconds: 10)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SegmentedButton<double>(
            segments: const [
              ButtonSegment(value: 0.75, label: Text('0.75×')),
              ButtonSegment(value: 1.0, label: Text('1×')),
              ButtonSegment(value: 1.5, label: Text('1.5×')),
              ButtonSegment(value: 2.0, label: Text('2×')),
            ],
            selected: {_speed},
            onSelectionChanged: (s) {
              setState(() => _speed = s.first);
              c.setPlaybackSpeed(_speed);
            },
          ),
        ],
      ),
    );
  }
}
