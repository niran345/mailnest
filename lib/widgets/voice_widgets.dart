import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../services/voice_service.dart';

/// Big microphone button with a glowing ring that follows your voice.
/// Tap again while listening to stop.
class MicButton extends StatefulWidget {
  final VoidCallback onPressed;
  const MicButton({super.key, required this.onPressed});

  @override
  State<MicButton> createState() => _MicButtonState();
}

class _MicButtonState extends State<MicButton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final voice = VoiceService.instance;
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([voice.isListening, voice.soundLevel, _pulse]),
      builder: (context, _) {
        final listening = voice.isListening.value;
        final level = voice.soundLevel.value;
        final base = listening ? scheme.error : scheme.primary;
        return Semantics(
          button: true,
          label: listening ? S.t('listening') : S.t('mic_hint'),
          child: SizedBox(
            width: 132,
            height: 132,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (listening) ...[
                  // Slow pulse so the user knows the app is waiting for them.
                  Container(
                    width: 96 + 34 * _pulse.value,
                    height: 96 + 34 * _pulse.value,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: base.withOpacity(0.18 * (1 - _pulse.value)),
                    ),
                  ),
                  // Ring that grows with the speaker's voice.
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 90),
                    width: 96 + 30 * level,
                    height: 96 + 30 * level,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: base.withOpacity(0.25)),
                  ),
                ],
                Material(
                  shape: const CircleBorder(),
                  elevation: 6,
                  child: Ink(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [base, Color.lerp(base, Colors.black, 0.25)!],
                      ),
                    ),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: listening ? () => voice.stopListening() : widget.onPressed,
                      child: Icon(
                        listening ? Icons.stop_rounded : Icons.mic_rounded,
                        size: 42,
                        color: listening ? scheme.onError : scheme.onPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shows what the app heard while listening, and a stop button while speaking.
class VoiceStatusBar extends StatelessWidget {
  final String? idleHint;
  const VoiceStatusBar({super.key, this.idleHint});

  @override
  Widget build(BuildContext context) {
    final voice = VoiceService.instance;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHigh,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 140, 10),
          child: ListenableBuilder(
            listenable: Listenable.merge([voice.isListening, voice.isSpeaking, voice.heardText]),
            builder: (context, _) {
              final IconData icon;
              final String text;
              if (voice.isListening.value) {
                icon = Icons.hearing_rounded;
                text = voice.heardText.value.isEmpty ? S.t('listening') : voice.heardText.value;
              } else if (voice.isSpeaking.value) {
                icon = Icons.graphic_eq_rounded;
                text = S.t('speaking');
              } else {
                icon = Icons.tips_and_updates_outlined;
                text = voice.heardText.value.isEmpty
                    ? (idleHint ?? S.t('mic_hint'))
                    : '${S.t('heard')}: "${voice.heardText.value}"';
              }
              return Row(
                children: [
                  Icon(icon, color: scheme.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Text(
                        text,
                        key: ValueKey(text),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  ),
                  if (voice.isSpeaking.value)
                    IconButton(
                      tooltip: 'Stop',
                      icon: const Icon(Icons.stop_circle_outlined),
                      onPressed: voice.stopSpeaking,
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Circle avatar with a stable colour per sender.
class SenderAvatar extends StatelessWidget {
  final String name;
  final double radius;
  final Widget? badge;
  const SenderAvatar({super.key, required this.name, this.radius = 22, this.badge});

  static const _palette = [
    Color(0xFF5C6BC0), Color(0xFF26A69A), Color(0xFFEF6C00), Color(0xFFAB47BC),
    Color(0xFF42A5F5), Color(0xFFEC407A), Color(0xFF7CB342), Color(0xFF8D6E63),
  ];

  @override
  Widget build(BuildContext context) {
    final color = _palette[name.hashCode.abs() % _palette.length];
    final initial = name.trim().isEmpty ? '?' : name.trim()[0].toUpperCase();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: color,
          child: Text(initial, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: radius * 0.8)),
        ),
        if (badge != null) Positioned(right: -4, bottom: -4, child: badge!),
      ],
    );
  }
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
}
