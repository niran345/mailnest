# MailNest – Voice & Video Email App (Flutter source code)

Read, search, reply to and write email using only your voice, and send **video messages** and **voice notes**. One codebase builds for
**Android and iOS**. It works with Gmail, Yahoo, iCloud, Zoho and any other IMAP/SMTP mailbox.

---

## Features

**Video mail and voice notes**
- **Video message**: record a selfie video of up to 60 seconds and send it as an email. Works with any email address, and the receiver needs no app.
- **Voice note**: record an audio message of up to 3 minutes, with a live level meter
- **Photos**: take a photo or attach photos and videos from the gallery
- **Built-in player** for video and voice messages you receive: play/pause, ±10 s, **0.75× / 1× / 1.5× / 2× speed**, save to phone
- Inbox icons show which emails contain video or voice messages, and the app reads out "this email has a video, say play"
- "Reply with video" button, plus voice commands: "send a video message to Rahul", "voice note", "play"

**Hands-free voice control**
- **Hands-free mode**: tap the mic once and keep talking. After each answer the app listens again on its own.
- Commands: "read inbox", "unread emails", "emails from Amazon", "open 2", "next", "reply", "email Rahul", "stop", "go back"
- **Guided voice compose**: the app asks *who → subject → message*, reads your email back to you, and then you say *send / add more / video / voice note / cancel*
- Spoken punctuation ("comma", "full stop", "new line") and spoken addresses ("rahul dot k **at the rate** gmail dot com")
- Say a name to pick a recipient: "email Priya" matches people already in your inbox
- The phone vibrates when the mic opens, and a ring around the mic grows and shrinks with your voice

**Languages**
- **App screens and spoken prompts in 11 languages**: English, हिन्दी, తెలుగు, தமிழ், ಕನ್ನಡ, मराठी, বাংলা, Español, Français, العربية (right-to-left), Português
- **Dictation and read-aloud in 35+ languages and accents** through the phone's own speech engine, including Malayalam, Gujarati, Punjabi, Urdu, German, Italian, Russian, Turkish, Chinese, Japanese, Korean, Thai, Vietnamese, Indonesian and Swahili
- English voice commands work offline. With an AI key, **voice commands work in any language**, so a user can say "इनबॉक्स पढ़ो" or "abrir el correo dos"

**AI assistant (optional, uses the buyer's own Claude API key)**
- **Smart replies**: three ready-made replies; say "2" to use one
- **AI polish**: turns rough dictation into a clean, well-written email and suggests a subject line
- **Spoken summaries** of long emails, in the user's language

**Design**
- Material 3 with light and dark mode and a one-colour re-brand
- Collapsing gradient header with a greeting, quick-action tiles (New email · Video message · Voice note), colour avatars, unread dots and media icons
- Large tap targets, screen-reader labels, and a live "what I heard" bar

**Privacy**
- Passwords and API keys are stored only in the phone's secure keystore (Android Keystore / iOS Keychain)
- No backend server and no tracking; the app talks directly to your mail provider

---

## Requirements

| | |
|---|---|
| Android | **Android 7.0 or newer** (covers almost every Android phone in use). Speech uses the Google app / Speech Services. |
| iPhone | **iOS 13 or newer** |
| To build | Flutter 3.22+ (stable). Or skip installing anything and use the free cloud build below. |

---

## Get the installable app with no setup (free cloud build)

The project includes a GitHub Actions workflow (`.github/workflows/build-apps.yml`) that builds the apps for you:

1. Create a free GitHub account and a new **private** repository.
2. Upload the contents of this folder to it. The GitHub website's "Upload files" button works; drag in the whole folder.
3. Open the **Actions** tab. The "Build apps" run starts by itself, or click **Run workflow**.
4. After about 10–15 minutes, download from **Artifacts**:
   - **MailNest-Android-APK**: copy it to any Android phone and tap to install (allow "install unknown apps")
   - **MailNest-Android-AAB**: upload this to the Google Play Console to publish
   - **MailNest-iOS-unsigned**: an iPhone build to sign with your Apple Developer account (Xcode, Codemagic or similar) for TestFlight or the App Store. Apple only allows signed apps on iPhones.

> For Google Play, replace the debug signing key with your own upload key first. Flutter's guide "Build and release an Android app" covers this.

## Build on your own computer (about 10 minutes)

```bash
cd mail_nest
dart run tool/setup.dart com.yourcompany   # creates Android/iOS folders + permissions
flutter pub get
flutter run                                # on a real phone (emulators often lack mic/camera)
```

Release builds:
```bash
flutter build apk --release          # Android APK to share directly
flutter build appbundle --release    # Android App Bundle for Google Play
flutter build ipa --release          # iOS (on a Mac with Xcode and your Apple team set)
```
On iOS, if `pod install` reports a platform error, run `dart run tool/setup.dart` again after the first build.
It sets `platform :ios, '13.0'` in `ios/Podfile`. To run the unit tests: `flutter test`.

---

## Signing in: use an app password

Mail providers block normal passwords in third-party apps. Each user creates a one-time **app password**:

| Provider | Where to create it |
|---|---|
| Gmail | Turn on 2-Step Verification, then go to **myaccount.google.com/apppasswords** |
| Yahoo | Account Security → **Generate app password** |
| iCloud | **account.apple.com** → Sign-In and Security → App-Specific Passwords |
| Zoho | Settings → Security → App Passwords (also turn on IMAP access) |
| Others | Choose "Other (IMAP / SMTP)" and enter the server details from your provider or web host |

**Outlook.com / Hotmail:** Microsoft only allows OAuth sign-in for personal accounts, and this version
uses app passwords. Outlook support needs an OAuth login, which is the next item on the roadmap.

---

## Voice commands

| Say | What happens |
|---|---|
| "read inbox" / "check my email" | Reads the newest 5 emails |
| "unread emails" | Filters to unread emails and reads them |
| "emails from Amazon" / "find invoice" | Voice search |
| "show all" | Clears the search |
| "open 2" / "open last" | Opens an email and reads it |
| "next" / "previous" / "repeat" | Moves between emails |
| "reply" | Starts a guided voice reply |
| "suggest replies" → "option 1" | AI smart reply |
| "summarize" | Spoken AI summary |
| "video message to Rahul" / "voice note" | Records and attaches media, then guided compose |
| "play" | Plays the video or voice message in the open email |
| "reply with video" | Opens the camera to record a video reply |
| "new email" / "email Rahul" | Starts guided voice compose |
| "send" / "add more" / "polish" / "cancel" | Answers at the review step of compose |
| "refresh" / "help" / "stop" / "go back" | Refreshes, lists commands, stops, or goes back |

Commands are in English offline. With an AI key, users can give commands in their own language.
Dictation and read-aloud use the language chosen in Settings.

---

## Turning on the AI features

1. Create an API key at **console.anthropic.com** (pay-as-you-go; each action costs a fraction of a cent).
2. In the app, open **Settings → AI assistant**, paste the key and tap **Save AI settings**.
3. The default model is `claude-haiku-5-5` (fast and low-cost). You can change it in the same screen.

Without a key, the app still has full voice email. The AI buttons stay hidden or show "add key in Settings".

---

## Project structure

```
lib/
  main.dart                  App entry, theme
  app_state.dart             Shared state: account, inbox, search, contacts
  models/                    Account + provider presets, settings, email model
  services/
    email_service.dart       IMAP (read) and SMTP (send) via enough_mail
    voice_service.dart       Speech-to-text + text-to-speech, haptics
    command_parser.dart      Turns speech into commands
    ai_service.dart          Claude API: polish, smart replies, summaries
    storage_service.dart     Secure on-device storage
  l10n/strings.dart          All app text in 11 languages (add a column to add a language)
  services/media_service.dart Video/photo capture, voice-note recording, playback files
  screens/                   Setup, Inbox, Read, Compose, Media player, Settings
  widgets/                   Animated mic, status bar, avatars, attachment cards, recorder
  utils/text_utils.dart      HTML→text, spoken punctuation, spoken email addresses
tool/setup.dart              One-time platform setup script
test/voice_logic_test.dart   Unit tests for commands and text handling
```

## Customising

- **App name:** change `MailNest` in `lib/main.dart` and `tool/setup.dart`, then run the setup script again
- **Languages:** add a code to `S.languages` and one more entry to each row in `lib/l10n/strings.dart`
- **Colours:** change `brand` in `lib/main.dart`; the whole theme is generated from it
- **Icon:** add the `flutter_launcher_icons` package, or replace the images in `android/app/src/main/res/mipmap-*` and the iOS `Assets.xcassets`
- **New voice commands:** add a `CommandType` in `command_parser.dart` and handle it in the screen
- **Email providers:** add a `MailProvider` to `kProviders` in `lib/models/account.dart`

## Troubleshooting

| Problem | Fix |
|---|---|
| "Speech recognition is not available" | Allow microphone permission. On Android, install or update the **Google** app. |
| Sign-in fails | Use an **app password**, not your normal password. Check that IMAP is turned on with your provider. |
| The mic hears the app's own voice | Use headphones, or lower the volume a little. |
| No voice on iOS | Turn off silent mode and turn up the media volume. |
| AI says the key is invalid | Copy the key again from console.anthropic.com without spaces. |
| Video won't send | Most providers limit an email to about 25 MB. Keep video messages under about a minute. |
| Inbox is slow to load | Emails with large videos take longer to download. The app loads the newest 25. |

## Packages used

`enough_mail` (IMAP/SMTP), `speech_to_text`, `flutter_tts`, `flutter_secure_storage`, `http`,
`image_picker`, `video_player`, `record`, `path_provider`. All are open source with MIT/BSD-style licences.

## Support

Lifetime support is included. Contact the seller through Gumroad with your purchase email
and a description or screenshot of the problem.
