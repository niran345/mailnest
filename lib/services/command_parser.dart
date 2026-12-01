enum CommandType {
  readInbox,
  openEmail,
  next,
  previous,
  repeat,
  reply,
  compose,
  summarize,
  refresh,
  stop,
  back,
  help,
  send,
  cancel,
  addMore,
  polish,
  yes,
  no,
  search,
  clearSearch,
  unread,
  smartReply,
  videoMail,
  voiceNote,
  attachPhoto,
  play,
  unknown,
}

class VoiceCommand {
  final CommandType type;

  /// 1-based email number for [CommandType.openEmail]; -1 means "last".
  final int? number;

  /// For compose: whatever followed "to", e.g. "email Rahul" -> "rahul".
  final String? recipient;

  /// For search: "emails from Rahul" -> "rahul".
  final String? query;

  final String raw;

  const VoiceCommand(this.type, {this.number, this.recipient, this.query, this.raw = ''});
}

/// Turns free speech into app commands. English keywords, forgiving phrasing.
class CommandParser {
  static const Map<String, int> _numbers = {
    '1': 1, 'one': 1, 'first': 1, '1st': 1, 'latest': 1, 'newest': 1,
    '2': 2, 'two': 2, 'second': 2, '2nd': 2,
    '3': 3, 'three': 3, 'third': 3, '3rd': 3,
    '4': 4, 'four': 4, 'fourth': 4, '4th': 4,
    '5': 5, 'five': 5, 'fifth': 5, '5th': 5,
    '6': 6, 'six': 6, 'sixth': 6, '6th': 6,
    '7': 7, 'seven': 7, 'seventh': 7, '7th': 7,
    '8': 8, 'eight': 8, 'eighth': 8, '8th': 8,
    '9': 9, 'nine': 9, 'ninth': 9, '9th': 9,
    '10': 10, 'ten': 10, 'tenth': 10, '10th': 10,
    'last': -1, 'oldest': -1,
  };

  // Recognisers often hear "two" as "to/too" and "four" as "for" after these words.
  static const Map<String, int> _homophones = {'to': 2, 'too': 2, 'for': 4};
  static const Set<String> _numberLead = {'number', 'email', 'mail', 'message', 'open', 'option'};

  static VoiceCommand parse(String input) {
    final raw = input.trim();
    final s = raw.toLowerCase().replaceAll(RegExp(r"[^\w\s']"), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (s.isEmpty) return VoiceCommand(CommandType.unknown, raw: raw);

    bool has(String pattern) => RegExp('\\b($pattern)\\b').hasMatch(s);

    if (has('stop|quiet|silence|pause|shut up')) return VoiceCommand(CommandType.stop, raw: raw);
    if (has('help|what can i say|commands')) return VoiceCommand(CommandType.help, raw: raw);
    if (has('cancel|discard|never mind|nevermind')) return VoiceCommand(CommandType.cancel, raw: raw);

    // Compose / reply come before "send" so "send an email to Rahul" composes.
    if (has('video|record video|video message|video mail|video reply')) {
      final to = RegExp(r'\bto (.+)$').firstMatch(s)?.group(1);
      return VoiceCommand(CommandType.videoMail, recipient: to?.trim(), raw: raw);
    }
    if (has('voice note|voice message|audio message|record audio|record my voice')) {
      final to = RegExp(r'\bto (.+)$').firstMatch(s)?.group(1);
      return VoiceCommand(CommandType.voiceNote, recipient: to?.trim(), raw: raw);
    }
    if (has('photo|picture|camera|image')) return VoiceCommand(CommandType.attachPhoto, raw: raw);
    if (RegExp(r'^(play|play it|play the (video|audio|message|attachment)|watch|watch it)$').hasMatch(s)) {
      return VoiceCommand(CommandType.play, raw: raw);
    }
    if (has('smart repl\\w*|quick repl\\w*|suggest\\w*|ideas')) return VoiceCommand(CommandType.smartReply, raw: raw);
    if (has('reply|respond|answer')) return VoiceCommand(CommandType.reply, raw: raw);

    if (has('show all|all emails|all mail|clear search|everything')) {
      return VoiceCommand(CommandType.clearSearch, raw: raw);
    }
    if (has('unread|new ones|not read')) return VoiceCommand(CommandType.unread, raw: raw);
    final search = RegExp(r'\b(?:emails?|mails?|messages?) (?:from|about|by) (.+)$').firstMatch(s) ??
        RegExp(r'^(?:find|search(?: for)?|look for|show(?: me)?)\s+(?:emails? |mails? |messages? )?(?:from |about )?(.+)$').firstMatch(s);
    if (search != null) {
      return VoiceCommand(CommandType.search, query: search.group(1)!.trim(), raw: raw);
    }
    var direct = RegExp(r'^(?:please )?(?:send |write |compose )?(?:an |a |new )?(?:email|mail|message)(?: to)? (.+)$')
        .firstMatch(s);
    // "email 3" means open email number 3, not "send an email to 3".
    if (direct != null && _numbers.containsKey(direct.group(1)!.trim())) direct = null;
    if (has('compose|new email|new mail|new message|write') || direct != null) {
      final recipient = direct?.group(1) ?? RegExp(r'\bto (.+)$').firstMatch(s)?.group(1);
      return VoiceCommand(CommandType.compose, recipient: recipient?.trim(), raw: raw);
    }

    if (has('send it|send|yes send|send now')) return VoiceCommand(CommandType.send, raw: raw);
    if (has('polish|improve|make it better|rewrite|fix it|correct it')) {
      return VoiceCommand(CommandType.polish, raw: raw);
    }
    if (has('add more|add|continue|more|edit|change')) return VoiceCommand(CommandType.addMore, raw: raw);
    if (has('summarize|summarise|summary|short version|tldr')) {
      return VoiceCommand(CommandType.summarize, raw: raw);
    }
    if (has('refresh|sync|check for new|reload|update')) return VoiceCommand(CommandType.refresh, raw: raw);

    final number = _findNumber(s);
    if (number != null && has('open|read|play|email|mail|message|number|show')) {
      return VoiceCommand(CommandType.openEmail, number: number, raw: raw);
    }
    if (has('read|check|list|what s new|whats new|any new|go through') &&
        has("inbox|emails|mails|messages|mail|email|new|my")) {
      return VoiceCommand(CommandType.readInbox, raw: raw);
    }
    if (has('next|skip|forward')) return VoiceCommand(CommandType.next, raw: raw);
    if (has('previous|before|earlier|go back one')) return VoiceCommand(CommandType.previous, raw: raw);
    if (has('repeat|again|read it|read this|read')) return VoiceCommand(CommandType.repeat, raw: raw);
    if (has('back|close|go back|exit|home|inbox')) return VoiceCommand(CommandType.back, raw: raw);
    if (has('yes|yeah|yep|sure|ok|okay|correct|confirm')) return VoiceCommand(CommandType.yes, raw: raw);
    if (has('no|nope|not')) return VoiceCommand(CommandType.no, raw: raw);
    if (number != null) return VoiceCommand(CommandType.openEmail, number: number, raw: raw);

    return VoiceCommand(CommandType.unknown, raw: raw);
  }

  static int? _findNumber(String s) {
    final words = s.split(' ');
    for (var i = 0; i < words.length; i++) {
      final w = words[i];
      if (_numbers.containsKey(w)) return _numbers[w];
      if (_homophones.containsKey(w) && i > 0 && _numberLead.contains(words[i - 1])) {
        // "email to Rahul" is not "email 2" - only accept when it ends the phrase.
        if (i == words.length - 1) return _homophones[w];
      }
    }
    return null;
  }

  static const String helpText =
      'You can say: read inbox. Unread emails. Emails from Rahul. Open 1, or open last. '
      'Next. Previous. Repeat. Reply. Suggest replies. New email, or email Rahul. '
      'Video message. Voice note. Play. Summarize. Refresh. Show all. Stop. Or go back.';
}
