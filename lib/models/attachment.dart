import 'dart:typed_data';

enum AttachmentKind { video, audio, image, file }

class EmailAttachment {
  final String filename;
  final String mimeType;
  final Uint8List bytes;

  const EmailAttachment({required this.filename, required this.mimeType, required this.bytes});

  AttachmentKind get kind {
    if (mimeType.startsWith('video/')) return AttachmentKind.video;
    if (mimeType.startsWith('audio/')) return AttachmentKind.audio;
    if (mimeType.startsWith('image/')) return AttachmentKind.image;
    return AttachmentKind.file;
  }

  bool get isPlayable => kind == AttachmentKind.video || kind == AttachmentKind.audio;

  String get sizeLabel {
    final kb = bytes.length / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(0)} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }

  /// Guesses a MIME type from a file name (used for recorded or picked media).
  static String mimeFor(String filename) {
    final ext = filename.split('.').last.toLowerCase();
    const map = {
      'mp4': 'video/mp4',
      'mov': 'video/quicktime',
      'm4v': 'video/x-m4v',
      '3gp': 'video/3gpp',
      'webm': 'video/webm',
      'm4a': 'audio/mp4',
      'aac': 'audio/aac',
      'mp3': 'audio/mpeg',
      'wav': 'audio/wav',
      'ogg': 'audio/ogg',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'heic': 'image/heic',
      'gif': 'image/gif',
      'webp': 'image/webp',
      'pdf': 'application/pdf',
    };
    return map[ext] ?? 'application/octet-stream';
  }
}

/// Most mail providers reject messages larger than about 25 MB.
const int kMaxAttachmentBytes = 24 * 1024 * 1024;
