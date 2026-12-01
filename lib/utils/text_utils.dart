/// Converts HTML email bodies to plain text.
String htmlToText(String html) {
  var s = html;
  s = s.replaceAll(RegExp(r'<(script|style|head)[^>]*>[\s\S]*?</\1>', caseSensitive: false), ' ');
  s = s.replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');
  s = s.replaceAll(RegExp(r'</(p|div|li|tr|h[1-6])>', caseSensitive: false), '\n');
  s = s.replaceAll(RegExp(r'<[^>]+>'), '');
  const entities = {
    '&nbsp;': ' ',
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&#39;': "'",
    '&apos;': "'",
    '&rsquo;': "'",
    '&lsquo;': "'",
    '&rdquo;': '"',
    '&ldquo;': '"',
    '&ndash;': '-',
    '&mdash;': '-',
  };
  entities.forEach((k, v) => s = s.replaceAll(k, v));
  s = s.replaceAllMapped(RegExp(r'&#(\d+);'), (m) {
    final code = int.tryParse(m[1]!);
    return code == null ? '' : String.fromCharCode(code);
  });
  s = s.replaceAll(RegExp(r'[ \t]+'), ' ');
  s = s.replaceAll(RegExp(r'\n\s*\n\s*\n+'), '\n\n');
  return s.trim();
}

/// Removes quoted replies, signatures and long links so reading aloud
/// focuses on the new part of the message.
String toSpeakable(String body) {
  final lines = <String>[];
  for (final raw in body.split('\n')) {
    final line = raw.trim();
    if (line.startsWith('>')) continue;
    if (RegExp(r'^On .+ wrote:$').hasMatch(line)) break;
    if (line == '--' || line == '-- ') break;
    if (RegExp(r'^-+\s*Original Message\s*-+$', caseSensitive: false).hasMatch(line)) break;
    lines.add(line);
  }
  var s = lines.join('\n');
  s = s.replaceAll(RegExp(r'https?://\S+'), 'a link');
  s = s.replaceAll(RegExp(r'\n{2,}'), '.\n');
  s = s.replaceAll(RegExp(r'\s+'), ' ');
  return s.trim();
}

/// Turns spoken punctuation into real punctuation and tidies capitals.
String formatDictation(String spoken) {
  var s = ' ${spoken.trim()} ';
  const map = {
    r'\s+new paragraph\s+': '\n\n',
    r'\s+new line\s+': '\n',
    r'\s+(full stop|period)\s+': '. ',
    r'\s+comma\s+': ', ',
    r'\s+question mark\s+': '? ',
    r'\s+exclamation (mark|point)\s+': '! ',
    r'\s+colon\s+': ': ',
  };
  map.forEach((pattern, replacement) {
    s = s.replaceAll(RegExp(pattern, caseSensitive: false), replacement);
  });
  s = s.replaceAll(RegExp(r' +'), ' ').replaceAll(RegExp(r' *\n *'), '\n').trim();
  return capitalizeSentences(s);
}

String capitalizeSentences(String s) {
  if (s.isEmpty) return s;
  final out = StringBuffer();
  var capNext = true;
  for (final ch in s.split('')) {
    if (capNext && RegExp(r'[a-zA-Z]').hasMatch(ch)) {
      out.write(ch.toUpperCase());
      capNext = false;
    } else {
      out.write(ch);
    }
    if ('.!?\n'.contains(ch)) capNext = true;
  }
  var result = out.toString();
  result = result.replaceAll(RegExp(r'\bi\b'), 'I');
  return result;
}

/// Converts a spoken email address into a real one.
/// "rahul dot k at the rate gmail dot com" -> "rahul.k@gmail.com"
String? spokenToEmail(String spoken) {
  var s = ' ${spoken.toLowerCase().trim()} ';
  s = s.replaceAll(RegExp(r'\s+at the rate( of)?\s+'), '@');
  s = s.replaceAll(RegExp(r'\s+at\s+'), '@');
  s = s.replaceAll(RegExp(r'\s*\b(dot|period|point)\b\s*'), '.');
  s = s.replaceAll(RegExp(r'\s*\b(underscore|under score)\b\s*'), '_');
  s = s.replaceAll(RegExp(r'\s*\b(dash|hyphen)\b\s*'), '-');
  s = s.replaceAll(RegExp(r'\s+'), '');
  s = s.replaceAll(RegExp(r'\.$'), '');
  return isValidEmail(s) ? s : null;
}

bool isValidEmail(String s) =>
    RegExp(r'^[\w.+\-]+@[\w\-]+(\.[\w\-]+)+$').hasMatch(s.trim());

/// "today at 9:05 AM", "yesterday at 6:10 PM", "on 3 Nov"
String friendlyDate(DateTime d, {DateTime? now}) {
  now ??= DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final diff = today.difference(day).inDays;
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final time = '$hour:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  if (diff == 0) return 'today at $time';
  if (diff == 1) return 'yesterday at $time';
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final base = 'on ${d.day} ${months[d.month - 1]}';
  return d.year == now.year ? base : '$base ${d.year}';
}

/// Short label for the inbox list.
String shortDate(DateTime d, {DateTime? now}) {
  now ??= DateTime.now();
  if (d.year == now.year && d.month == now.month && d.day == now.day) {
    final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$hour:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${months[d.month - 1]}';
}
