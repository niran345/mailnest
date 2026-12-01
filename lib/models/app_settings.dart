class AppSettings {
  /// 0.5 is normal speed on both Android and iOS.
  final double speechRate;

  /// Read an email aloud automatically when it is opened.
  final bool autoRead;

  /// After the app speaks, it listens again automatically - no tapping needed.
  final bool handsFree;

  /// BCP-47 language tag such as "en-IN". Empty = device default.
  final String language;

  /// Optional Claude API key for AI polish and summaries.
  final String claudeApiKey;
  final String claudeModel;

  const AppSettings({
    this.speechRate = 0.5,
    this.autoRead = true,
    this.handsFree = true,
    this.language = '',
    this.claudeApiKey = '',
    this.claudeModel = 'claude-haiku-5-5',
  });

  AppSettings copyWith({
    double? speechRate,
    bool? autoRead,
    bool? handsFree,
    String? language,
    String? claudeApiKey,
    String? claudeModel,
  }) =>
      AppSettings(
        speechRate: speechRate ?? this.speechRate,
        autoRead: autoRead ?? this.autoRead,
        handsFree: handsFree ?? this.handsFree,
        language: language ?? this.language,
        claudeApiKey: claudeApiKey ?? this.claudeApiKey,
        claudeModel: claudeModel ?? this.claudeModel,
      );

  Map<String, dynamic> toJson() => {
        'speechRate': speechRate,
        'autoRead': autoRead,
        'handsFree': handsFree,
        'language': language,
        'claudeApiKey': claudeApiKey,
        'claudeModel': claudeModel,
      };

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        speechRate: (j['speechRate'] as num?)?.toDouble() ?? 0.5,
        autoRead: j['autoRead'] as bool? ?? true,
        handsFree: j['handsFree'] as bool? ?? true,
        language: j['language'] as String? ?? '',
        claudeApiKey: j['claudeApiKey'] as String? ?? '',
        claudeModel: j['claudeModel'] as String? ?? 'claude-haiku-5-5',
      );
}

/// Speech languages offered in Settings (dictation + read-aloud use the
/// phone's own speech engines). The app's screens are translated into the
/// languages in S.languages; others show English screens.
/// Voice commands work in English everywhere, and in any of these languages
/// when a Claude API key is added (AI understands the command).
const Map<String, String> kLanguages = {
  '': 'Device default',
  'en-IN': 'English (India)',
  'en-US': 'English (US)',
  'en-GB': 'English (UK)',
  'en-AU': 'English (Australia)',
  'hi-IN': 'हिन्दी  Hindi',
  'te-IN': 'తెలుగు  Telugu',
  'ta-IN': 'தமிழ்  Tamil',
  'kn-IN': 'ಕನ್ನಡ  Kannada',
  'ml-IN': 'മലയാളം  Malayalam',
  'mr-IN': 'मराठी  Marathi',
  'bn-IN': 'বাংলা  Bengali',
  'gu-IN': 'ગુજરાતી  Gujarati',
  'pa-IN': 'ਪੰਜਾਬੀ  Punjabi',
  'ur-PK': 'اردو  Urdu',
  'es-ES': 'Español  Spanish',
  'es-MX': 'Español (México)',
  'fr-FR': 'Français  French',
  'de-DE': 'Deutsch  German',
  'it-IT': 'Italiano  Italian',
  'pt-BR': 'Português (Brasil)',
  'pt-PT': 'Português (Portugal)',
  'ar-SA': 'العربية  Arabic',
  'ru-RU': 'Русский  Russian',
  'tr-TR': 'Türkçe  Turkish',
  'nl-NL': 'Nederlands  Dutch',
  'pl-PL': 'Polski  Polish',
  'id-ID': 'Bahasa Indonesia',
  'ms-MY': 'Bahasa Melayu',
  'th-TH': 'ไทย  Thai',
  'vi-VN': 'Tiếng Việt  Vietnamese',
  'zh-CN': '中文  Chinese',
  'ja-JP': '日本語  Japanese',
  'ko-KR': '한국어  Korean',
  'sw-KE': 'Kiswahili  Swahili',
};
