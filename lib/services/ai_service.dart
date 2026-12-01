import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/email_item.dart';
import '../l10n/strings.dart';
import 'command_parser.dart';

class AiException implements Exception {
  final String message;
  AiException(this.message);
  @override
  String toString() => message;
}

/// Optional AI features using the user's own Claude API key
/// (console.anthropic.com). The key is stored only on the phone.
class AiService {
  final String apiKey;
  final String model;

  AiService({required this.apiKey, required this.model});

  Future<String> _ask(String system, String prompt, {int maxTokens = 1024}) async {
    final http.Response res;
    try {
      res = await http
          .post(
            Uri.parse('https://api.anthropic.com/v1/messages'),
            headers: {
              'x-api-key': apiKey,
              'anthropic-version': '2023-06-01',
              'content-type': 'application/json',
            },
            body: jsonEncode({
              'model': model,
              'max_tokens': maxTokens,
              'system': system,
              'messages': [
                {'role': 'user', 'content': prompt},
              ],
            }),
          )
          .timeout(const Duration(seconds: 45));
    } catch (e) {
      throw AiException('Could not reach the AI service. Check your internet connection.');
    }
    if (res.statusCode == 401) throw AiException('The Claude API key is not valid. Check it in Settings.');
    if (res.statusCode != 200) throw AiException('The AI service returned an error (${res.statusCode}).');
    final data = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final content = (data['content'] as List<dynamic>? ?? const []);
    return content
        .whereType<Map<String, dynamic>>()
        .where((c) => c['type'] == 'text')
        .map((c) => c['text'] as String)
        .join()
        .trim();
  }

  /// Cleans up a dictated draft: grammar, punctuation, clear tone.
  Future<String> polish(String draft, {EmailItem? replyingTo}) {
    final context = replyingTo == null
        ? ''
        : 'This is a reply to an email from ${replyingTo.senderLabel} '
            'with subject "${replyingTo.subject}":\n"""\n${_trim(replyingTo.speakableBody, 2000)}\n"""\n\n';
    return _ask(
      'You turn dictated speech into a clear, friendly, well-punctuated email body. '
      'Keep the sender\'s meaning, language and facts. Fix grammar and remove filler words. '
      'Do not add a subject line, placeholders or facts that were not said. '
      'Return only the email body text.',
      '${context}Dictated draft:\n"""\n$draft\n"""',
    );
  }

  /// Two or three spoken sentences describing an email.
  Future<String> summarize(EmailItem email) => _ask(
        'Summarise emails for someone listening, not reading. Use two or three short, plain sentences. '
        'Mention any request, deadline or question the sender is asking. No lists, no markdown. '
        'Write the summary in the language with ISO code "${S.lang}".',
        'From: ${email.senderLabel}\nSubject: ${email.subject}\n\n${_trim(email.body, 8000)}',
        maxTokens: 300,
      );

  /// Three short, ready-to-send replies the user can pick by voice.
  Future<List<String>> smartReplies(EmailItem email) async {
    final text = await _ask(
      'Suggest three different short replies to the email, written as the recipient, '
      'in the same language as the email. One positive, one asking for detail or time, one polite decline or '
      'alternative - whichever fit. Each reply is one to three sentences, no greeting line or signature. '
      'Return ONLY a JSON array of three strings.',
      'From: ${email.senderLabel}\nSubject: ${email.subject}\n\n${_trim(email.speakableBody, 6000)}',
      maxTokens: 500,
    );
    try {
      final start = text.indexOf('[');
      final end = text.lastIndexOf(']');
      final list = jsonDecode(text.substring(start, end + 1)) as List<dynamic>;
      return list.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).take(3).toList();
    } catch (_) {
      return text
          .split('\n')
          .map((l) => l.replaceFirst(RegExp(r'^\s*(\d+[.)]|[-*])\s*'), '').trim())
          .where((l) => l.isNotEmpty)
          .take(3)
          .toList();
    }
  }

  /// Understands a spoken command in any language (Hindi, Tamil, Spanish...).
  Future<VoiceCommand> interpretCommand(String spoken) async {
    final names = CommandType.values.map((e) => e.name).join(', ');
    final text = await _ask(
      'You map what a user said to a voice-email app command. The user may speak any language. '
      'Commands: $names. readInbox=list emails; openEmail=open email by number (number, -1 = last); '
      'search=find emails (query = name or topic, translated to how it would appear in the email); '
      'compose=new email (recipient = name or address, if said); videoMail=record a video message; '
      'voiceNote=record a voice message; attachPhoto=attach a photo; play=play the video/audio in the email; '
      'addMore=add more text; yes/no=confirmation. '
      'Reply with ONLY JSON: {"command": "...", "number": null, "query": null, "recipient": null}',
      spoken,
      maxTokens: 100,
    );
    try {
      final start = text.indexOf('{');
      final end = text.lastIndexOf('}');
      final j = jsonDecode(text.substring(start, end + 1)) as Map<String, dynamic>;
      final type = CommandType.values.firstWhere(
        (e) => e.name == j['command'],
        orElse: () => CommandType.unknown,
      );
      return VoiceCommand(
        type,
        number: (j['number'] as num?)?.toInt(),
        query: j['query'] as String?,
        recipient: j['recipient'] as String?,
        raw: spoken,
      );
    } catch (_) {
      return VoiceCommand(CommandType.unknown, raw: spoken);
    }
  }

  /// A short subject line for a body that has none.
  Future<String> suggestSubject(String body) async {
    final s = await _ask(
      'Write a short email subject line (max 8 words) for the email body given. Return only the subject.',
      body,
      maxTokens: 40,
    );
    return s.replaceAll('"', '').trim();
  }

  static String _trim(String s, int max) => s.length <= max ? s : '${s.substring(0, max)}...';
}
