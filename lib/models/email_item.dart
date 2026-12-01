import 'package:enough_mail/enough_mail.dart';

import '../utils/text_utils.dart';
import 'attachment.dart';

class EmailItem {
  final int? uid;
  final String fromName;
  final String fromEmail;
  final String subject;
  final String body;
  final DateTime date;
  final bool seen;
  final List<EmailAttachment> attachments;

  const EmailItem({
    this.uid,
    required this.fromName,
    required this.fromEmail,
    required this.subject,
    required this.body,
    required this.date,
    required this.seen,
    this.attachments = const [],
  });

  factory EmailItem.fromMime(MimeMessage m) {
    final from = (m.from != null && m.from!.isNotEmpty) ? m.from!.first : null;
    var body = m.decodeTextPlainPart() ?? '';
    if (body.trim().isEmpty) {
      final html = m.decodeTextHtmlPart();
      if (html != null) body = htmlToText(html);
    }
    final subject = m.decodeSubject();
    return EmailItem(
      uid: m.uid,
      fromName: from?.personalName?.trim() ?? '',
      fromEmail: from?.email ?? '',
      subject: (subject == null || subject.trim().isEmpty) ? '(no subject)' : subject.trim(),
      body: body.trim(),
      date: (m.decodeDate() ?? DateTime.now()).toLocal(),
      seen: m.isSeen,
      attachments: _attachments(m),
    );
  }

  static List<EmailAttachment> _attachments(MimeMessage m) {
    final result = <EmailAttachment>[];
    final seenIds = <String>{};
    final infos = [
      ...m.findContentInfo(disposition: ContentDisposition.attachment),
      ...m.findContentInfo(disposition: ContentDisposition.inline),
    ];
    for (final info in infos) {
      if (!seenIds.add(info.fetchId)) continue;
      final mime = info.contentType?.mediaType.text ?? 'application/octet-stream';
      if (mime.startsWith('text/')) continue; // the body itself
      final part = m.getPart(info.fetchId);
      final bytes = part?.decodeContentBinary();
      if (bytes == null || bytes.isEmpty) continue;
      result.add(EmailAttachment(
        filename: info.fileName ?? 'attachment',
        mimeType: mime,
        bytes: bytes,
      ));
    }
    return result;
  }

  bool get hasVideo => attachments.any((a) => a.kind == AttachmentKind.video);
  bool get hasAudio => attachments.any((a) => a.kind == AttachmentKind.audio);

  String get senderLabel => fromName.isNotEmpty ? fromName : fromEmail;

  /// Text that sounds natural when read aloud.
  String get speakableBody => toSpeakable(body);
}
