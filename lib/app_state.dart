import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/foundation.dart';

import 'models/account.dart';
import 'models/app_settings.dart';
import 'models/attachment.dart';
import 'models/email_item.dart';
import 'l10n/strings.dart';
import 'services/ai_service.dart';
import 'services/command_parser.dart';
import 'services/email_service.dart';
import 'services/storage_service.dart';
import 'services/voice_service.dart';
import 'utils/text_utils.dart';

/// Shared app state. Screens listen to it with ListenableBuilder.
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  final StorageService _storage = StorageService();
  final EmailService mail = EmailService();

  MailAccount? account;
  AppSettings settings = const AppSettings();
  List<EmailItem> inbox = [];
  bool loading = false;
  String? error;

  /// Voice/typed search. Empty = show everything.
  String filter = '';
  bool unreadOnly = false;

  /// The inbox after search and unread filters - this is what the list shows.
  List<EmailItem> get visible {
    final words = filter.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return inbox.where((e) {
      if (unreadOnly && e.seen) return false;
      if (words.isEmpty) return true;
      final hay = '${e.fromName} ${e.fromEmail} ${e.subject}'.toLowerCase();
      return words.every(hay.contains);
    }).toList();
  }

  void setFilter({String? text, bool? unread}) {
    if (text != null) filter = text;
    if (unread != null) unreadOnly = unread;
    notifyListeners();
  }

  void clearFilter() => setFilter(text: '', unread: false);

  Future<void> load() async {
    account = await _storage.loadAccount();
    settings = await _storage.loadSettings();
    S.setLanguage(settings.language.isEmpty ? PlatformDispatcher.instance.locale.languageCode : settings.language);
    await VoiceService.instance.configure(rate: settings.speechRate, language: settings.language);
    notifyListeners();
  }

  Future<void> signIn(MailAccount a) async {
    await mail.testConnection(a);
    await _storage.saveAccount(a);
    account = a;
    inbox = [];
    notifyListeners();
  }

  Future<void> signOut() async {
    await _storage.deleteAccount();
    account = null;
    inbox = [];
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings s) async {
    settings = s;
    S.setLanguage(s.language.isEmpty ? PlatformDispatcher.instance.locale.languageCode : s.language);
    await _storage.saveSettings(s);
    await VoiceService.instance.configure(rate: s.speechRate, language: s.language);
    notifyListeners();
  }

  Future<void> refreshInbox() async {
    final a = account;
    if (a == null || loading) return;
    loading = true;
    error = null;
    notifyListeners();
    try {
      inbox = await mail.fetchInbox(a);
    } catch (e) {
      error = 'Could not load your inbox. Check your internet connection.\n($e)';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> send({
    required List<String> to,
    required String subject,
    required String body,
    List<EmailAttachment> attachments = const [],
  }) async {
    final a = account;
    if (a == null) throw StateError('Not signed in');
    await mail.send(a, to: to, subject: subject, body: body, attachments: attachments);
  }

  AiService? get ai {
    final key = settings.claudeApiKey.trim();
    if (key.isEmpty) return null;
    return AiService(apiKey: key, model: settings.claudeModel.trim().isEmpty ? 'claude-haiku-5-5' : settings.claudeModel.trim());
  }

  /// English keywords first (instant, offline). If that fails - or the user
  /// speaks another language - let the AI work out what they meant.
  Future<VoiceCommand> understand(String heard) async {
    final local = CommandParser.parse(heard);
    if (local.type != CommandType.unknown) return local;
    final assistant = ai;
    if (assistant == null) return local;
    try {
      final fromAi = await assistant.interpretCommand(heard);
      return fromAi.type == CommandType.unknown ? local : fromAi;
    } catch (_) {
      return local;
    }
  }

  /// Senders from the inbox, used to match spoken names ("email Rahul").
  Map<String, String> get contacts {
    final map = <String, String>{};
    for (final e in inbox) {
      if (e.fromEmail.isEmpty) continue;
      map.putIfAbsent(e.fromEmail.toLowerCase(), () => e.fromName);
    }
    return map;
  }

  /// Turns speech into an address: a spelled-out email, or a name of someone in the inbox.
  String? resolveRecipient(String spoken) {
    final text = spoken.trim();
    if (text.isEmpty) return null;
    if (isValidEmail(text)) return text.toLowerCase();
    final fromSpeech = spokenToEmail(text);
    if (fromSpeech != null) return fromSpeech;

    final words = text.toLowerCase().split(RegExp(r'\s+')).where((w) => w.length > 1).toList();
    if (words.isEmpty) return null;
    String? best;
    var bestScore = 0;
    contacts.forEach((email, name) {
      final hay = '${name.toLowerCase()} ${email.split('@').first.replaceAll(RegExp(r'[._\-]'), ' ')}';
      final score = words.where((w) => RegExp('\\b${RegExp.escape(w)}').hasMatch(hay)).length;
      if (score > bestScore) {
        bestScore = score;
        best = email;
      }
    });
    return best;
  }

  String nameFor(String email) {
    final n = contacts[email.toLowerCase()];
    return (n == null || n.isEmpty) ? email : n;
  }
}
