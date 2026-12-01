import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceException implements Exception {
  final String message;
  VoiceException(this.message);
  @override
  String toString() => message;
}

/// Speech-to-text and text-to-speech in one place.
/// Uses the phone's built-in engines, so it is free and works offline
/// on devices that have offline speech packs installed.
class VoiceService {
  VoiceService._();
  static final VoiceService instance = VoiceService._();

  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _sttReady = false;
  bool _ttsReady = false;
  bool _stopRequested = false;
  String _language = '';
  String _lastWords = '';
  Completer<String>? _listenCompleter;

  final ValueNotifier<bool> isListening = ValueNotifier(false);
  final ValueNotifier<bool> isSpeaking = ValueNotifier(false);
  final ValueNotifier<String> heardText = ValueNotifier('');

  /// Microphone loudness from 0 to 1 while listening (drives the mic animation).
  final ValueNotifier<double> soundLevel = ValueNotifier(0);

  Future<void> configure({required double rate, required String language}) async {
    if (!_ttsReady) {
      await _tts.awaitSpeakCompletion(true);
      if (Platform.isIOS) {
        try {
          await _tts.setSharedInstance(true);
          await _tts.setIosAudioCategory(
            IosTextToSpeechAudioCategory.playAndRecord,
            [
              IosTextToSpeechAudioCategoryOptions.defaultToSpeaker,
              IosTextToSpeechAudioCategoryOptions.allowBluetooth,
              IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
            ],
            IosTextToSpeechAudioMode.defaultMode,
          );
        } catch (_) {}
      }
      _tts.setCompletionHandler(() => isSpeaking.value = false);
      _tts.setCancelHandler(() => isSpeaking.value = false);
      _tts.setErrorHandler((_) => isSpeaking.value = false);
      _ttsReady = true;
    }
    await _tts.setSpeechRate(rate);
    _language = language;
    if (language.isNotEmpty) {
      try {
        await _tts.setLanguage(language);
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------- speaking

  Future<void> speak(String text) async {
    if (text.trim().isEmpty) return;
    if (!_ttsReady) await configure(rate: 0.5, language: '');
    await stopListening();
    _stopRequested = false;
    isSpeaking.value = true;
    for (final chunk in _chunks(text)) {
      if (_stopRequested) break;
      await _tts.speak(chunk);
    }
    isSpeaking.value = false;
  }

  Future<void> stopSpeaking() async {
    _stopRequested = true;
    try {
      await _tts.stop();
    } catch (_) {}
    isSpeaking.value = false;
  }

  /// Android's TTS engine rejects very long strings, so speak sentence groups.
  List<String> _chunks(String text, {int max = 1500}) {
    final sentences = text.split(RegExp(r'(?<=[.!?])\s+'));
    final chunks = <String>[];
    var current = StringBuffer();
    for (final s in sentences) {
      if (current.length + s.length > max && current.isNotEmpty) {
        chunks.add(current.toString());
        current = StringBuffer();
      }
      if (s.length > max) {
        for (var i = 0; i < s.length; i += max) {
          chunks.add(s.substring(i, i + max > s.length ? s.length : i + max));
        }
      } else {
        current.write('$s ');
      }
    }
    if (current.isNotEmpty) chunks.add(current.toString());
    return chunks;
  }

  // --------------------------------------------------------------- listening

  Future<bool> _initStt() async {
    if (_sttReady) return true;
    _sttReady = await _stt.initialize(
      onStatus: _onStatus,
      onError: (_) => _finishListening(),
    );
    return _sttReady;
  }

  /// Listens once and returns what was said ('' if nothing was heard).
  Future<String> listen({
    bool dictation = false,
    Duration listenFor = const Duration(seconds: 15),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    if (!await _initStt()) {
      throw VoiceException(
          'Speech recognition is not available. Allow microphone access, '
          'and on Android make sure the Google app (speech services) is installed.');
    }
    await stopSpeaking();
    if (_stt.isListening) await _stt.stop();
    // Small gap so the microphone doesn't pick up the end of our own speech.
    await Future<void>.delayed(const Duration(milliseconds: 250));

    _lastWords = '';
    heardText.value = '';
    final completer = Completer<String>();
    _listenCompleter = completer;
    isListening.value = true;
    // A short buzz tells the user the mic is open - helpful with eyes off the screen.
    HapticFeedback.mediumImpact();

    await _stt.listen(
      onResult: _onResult,
      onSoundLevelChange: (level) => soundLevel.value = ((level + 2) / 12).clamp(0.0, 1.0).toDouble(),
      listenFor: listenFor,
      pauseFor: pauseFor,
      localeId: _language.isEmpty ? null : _language.replaceAll('-', '_'),
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: dictation ? ListenMode.dictation : ListenMode.confirmation,
      ),
    );

    return completer.future.timeout(
      listenFor + const Duration(seconds: 5),
      onTimeout: () {
        _finishListening();
        return _lastWords.trim();
      },
    );
  }

  /// Speaks a prompt, then listens for the answer.
  Future<String> ask(
    String prompt, {
    bool dictation = false,
    Duration listenFor = const Duration(seconds: 15),
    Duration pauseFor = const Duration(seconds: 3),
  }) async {
    await speak(prompt);
    return listen(dictation: dictation, listenFor: listenFor, pauseFor: pauseFor);
  }

  Future<void> stopListening() async {
    if (_stt.isListening) {
      try {
        await _stt.stop();
      } catch (_) {}
    }
    _finishListening();
  }

  Future<void> stopAll() async {
    await stopSpeaking();
    await stopListening();
  }

  void _onResult(SpeechRecognitionResult result) {
    _lastWords = result.recognizedWords;
    heardText.value = _lastWords;
    if (result.finalResult) _finishListening();
  }

  void _onStatus(String status) {
    if (status == 'done') {
      _finishListening();
    } else if (status == 'notListening') {
      // The final result can arrive just after this status on some devices.
      final pending = _listenCompleter;
      Future<void>.delayed(const Duration(milliseconds: 700), () {
        if (identical(pending, _listenCompleter)) _finishListening();
      });
    }
  }

  void _finishListening() {
    isListening.value = false;
    soundLevel.value = 0;
    final c = _listenCompleter;
    if (c != null && !c.isCompleted) c.complete(_lastWords.trim());
    _listenCompleter = null;
  }
}
