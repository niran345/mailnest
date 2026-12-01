import 'package:flutter_test/flutter_test.dart';
import 'package:mail_nest/l10n/strings.dart';
import 'package:mail_nest/services/command_parser.dart';
import 'package:mail_nest/utils/text_utils.dart';

void main() {
  group('CommandParser', () {
    CommandType t(String s) => CommandParser.parse(s).type;

    test('inbox commands', () {
      expect(t('read my inbox'), CommandType.readInbox);
      expect(t('check my email'), CommandType.readInbox);
      expect(t('unread emails'), CommandType.unread);
      expect(t('refresh'), CommandType.refresh);
      expect(t('show all'), CommandType.clearSearch);
    });

    test('open by number', () {
      expect(CommandParser.parse('open 3').number, 3);
      expect(CommandParser.parse('read the second email').number, 2);
      expect(CommandParser.parse('open email two').number, 2);
      expect(CommandParser.parse('open last').number, -1);
      expect(CommandParser.parse('option one').number, 1);
      expect(t('email 3'), CommandType.openEmail);
    });

    test('compose and reply', () {
      final c = CommandParser.parse('send an email to Rahul');
      expect(c.type, CommandType.compose);
      expect(c.recipient, 'rahul');
      expect(CommandParser.parse('email priya sharma').recipient, 'priya sharma');
      expect(t('new email'), CommandType.compose);
      expect(t('reply'), CommandType.reply);
      expect(t('suggest replies'), CommandType.smartReply);
    });

    test('video mail and voice notes', () {
      final v = CommandParser.parse('send a video message to Rahul');
      expect(v.type, CommandType.videoMail);
      expect(v.recipient, 'rahul');
      expect(t('record a voice note'), CommandType.voiceNote);
      expect(t('attach a photo'), CommandType.attachPhoto);
      expect(t('play'), CommandType.play);
    });

    test('search', () {
      final c = CommandParser.parse('emails from Amazon');
      expect(c.type, CommandType.search);
      expect(c.query, 'amazon');
      expect(CommandParser.parse('find invoice').query, 'invoice');
    });

    test('navigation and control', () {
      expect(t('next'), CommandType.next);
      expect(t('previous one'), CommandType.previous);
      expect(t('stop'), CommandType.stop);
      expect(t('go back'), CommandType.back);
      expect(t('send it'), CommandType.send);
      expect(t('cancel'), CommandType.cancel);
      expect(t('make it better'), CommandType.polish);
    });
  });

  group('translations', () {
    test('fills placeholders and falls back to English', () {
      S.setLanguage('hi-IN');
      expect(S.t('sp_count', {'n': 3}), contains('3'));
      expect(S.t('inbox'), isNot('Inbox'));
      S.setLanguage('xx');
      expect(S.t('inbox'), 'Inbox');
      S.setLanguage('en');
    });
  });

  group('text utils', () {
    test('spoken email addresses', () {
      expect(spokenToEmail('rahul dot k at gmail dot com'), 'rahul.k@gmail.com');
      expect(spokenToEmail('priya underscore 22 at the rate yahoo dot co dot in'), 'priya_22@yahoo.co.in');
      expect(spokenToEmail('hello there'), isNull);
    });

    test('dictation punctuation', () {
      expect(formatDictation('hi team comma the meeting is at 5 full stop see you there'),
          'Hi team, the meeting is at 5. See you there');
      expect(formatDictation('thanks new line ravi'), 'Thanks\nRavi');
    });

    test('speakable body drops quoted text and links', () {
      expect(toSpeakable('Sounds good.\nSee https://x.com/a\n\nOn Mon, Ravi wrote:\n> old'),
          'Sounds good. See a link');
    });
  });
}
