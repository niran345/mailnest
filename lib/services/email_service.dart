// enough_mail has its own MailAccount class; we use ours.
import 'package:enough_mail/enough_mail.dart' hide MailAccount;

import '../models/account.dart';
import '../models/attachment.dart';
import '../models/email_item.dart';

class EmailService {
  /// Logs in to both IMAP and SMTP so setup problems show up immediately.
  Future<void> testConnection(MailAccount account) async {
    final imap = await _connectImap(account);
    try {
      await imap.logout();
    } catch (_) {}
    final smtp = await _connectSmtp(account);
    try {
      await smtp.quit();
    } catch (_) {}
  }

  Future<List<EmailItem>> fetchInbox(MailAccount account, {int count = 25}) async {
    final client = await _connectImap(account);
    try {
      final box = await client.selectInbox();
      if (box.messagesExists == 0) return [];
      final result = await client.fetchRecentMessages(
        messageCount: count,
        // PEEK keeps messages unread on the server until the user reads them in their mail app.
        criteria: '(FLAGS BODY.PEEK[])',
      );
      final items = result.messages.map(EmailItem.fromMime).toList();
      items.sort((a, b) => b.date.compareTo(a.date));
      return items;
    } finally {
      try {
        await client.logout();
      } catch (_) {}
    }
  }

  Future<void> send(
    MailAccount account, {
    required List<String> to,
    required String subject,
    required String body,
    List<EmailAttachment> attachments = const [],
  }) async {
    final client = await _connectSmtp(account);
    try {
      final from = MailAddress(account.name.isEmpty ? null : account.name, account.email);
      final recipients = to.map((e) => MailAddress(null, e.trim())).toList();
      final MimeMessage message;
      if (attachments.isEmpty) {
        message = MessageBuilder.buildSimpleTextMessage(from, recipients, body, subject: subject);
      } else {
        final builder = MessageBuilder.prepareMultipartMixedMessage()
          ..from = [from]
          ..to = recipients
          ..subject = subject
          ..addTextPlain(body);
        for (final a in attachments) {
          builder.addBinary(a.bytes, MediaType.fromText(a.mimeType), filename: a.filename);
        }
        message = builder.buildMimeMessage();
      }
      await client.sendMessage(message);
    } finally {
      try {
        await client.quit();
      } catch (_) {}
    }
  }

  Future<ImapClient> _connectImap(MailAccount a) async {
    final client = ImapClient(isLogEnabled: false);
    await client.connectToServer(a.imapHost, a.imapPort, isSecure: a.imapPort != 143);
    await client.login(a.email, a.password);
    return client;
  }

  Future<SmtpClient> _connectSmtp(MailAccount a) async {
    final client = SmtpClient('mailnest.app', isLogEnabled: false);
    // Port 465 = implicit TLS. Ports 587/25 = plain connection upgraded with STARTTLS.
    final implicitTls = a.smtpPort == 465;
    await client.connectToServer(a.smtpHost, a.smtpPort, isSecure: implicitTls);
    await client.ehlo();
    if (!implicitTls) {
      await client.startTls();
      await client.ehlo();
    }
    final mechanism = client.serverInfo.supportsAuth(AuthMechanism.plain)
        ? AuthMechanism.plain
        : AuthMechanism.login;
    await client.authenticate(a.email, a.password, mechanism);
    return client;
  }
}
