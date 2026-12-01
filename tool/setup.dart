// One-time project setup. Run from the project folder:
//
//   dart run tool/setup.dart com.yourcompany
//
// It creates the Android and iOS folders (if missing) and adds the
// microphone / speech permissions MailNest needs. Safe to run again.
import 'dart:io';

Future<void> main(List<String> args) async {
  if (!File('pubspec.yaml').existsSync()) {
    stderr.writeln('Run this from the mail_nest project folder (where pubspec.yaml is).');
    exit(1);
  }
  final org = args.isNotEmpty ? args.first : 'com.mailnest';

  if (!Directory('android').existsSync() || !Directory('ios').existsSync()) {
    stdout.writeln('Creating Android and iOS project files (org: $org)...');
    final result = await Process.run(
      'flutter',
      ['create', '--org', org, '--project-name', 'mail_nest', '--platforms', 'android,ios', '.'],
      runInShell: true,
    );
    stdout.write(result.stdout);
    stderr.write(result.stderr);
    if (result.exitCode != 0) {
      stderr.writeln('flutter create failed. Is Flutter installed and on your PATH?');
      exit(result.exitCode);
    }
  }

  _removeTemplateTest();
  _patchAndroidManifest();
  _patchAndroidMinSdk();
  _patchInfoPlist();
  _patchPodfile();
  stdout.writeln('\nDone. Next: flutter pub get, then flutter run');
}

/// `flutter create` adds a counter-app test that does not apply to MailNest.
void _removeTemplateTest() {
  final file = File('test/widget_test.dart');
  if (file.existsSync() && file.readAsStringSync().contains('MyApp')) {
    file.deleteSync();
    stdout.writeln('Removed template test/widget_test.dart.');
  }
}

void _patchAndroidManifest() {
  final file = File('android/app/src/main/AndroidManifest.xml');
  if (!file.existsSync()) {
    stderr.writeln('AndroidManifest.xml not found - skipped.');
    return;
  }
  var s = file.readAsStringSync();

  const permissions = [
    'android.permission.INTERNET',
    'android.permission.RECORD_AUDIO',
    'android.permission.BLUETOOTH',
    'android.permission.BLUETOOTH_ADMIN',
    'android.permission.BLUETOOTH_CONNECT',
  ];
  final missing = permissions
      .where((p) => !s.contains('"$p"'))
      .map((p) => '    <uses-permission android:name="$p"/>')
      .join('\n');
  if (missing.isNotEmpty) {
    s = s.replaceFirstMapped(RegExp(r'<manifest[^>]*>'), (m) => '${m[0]}\n$missing');
  }

  // Android 11+ only lets apps see speech and TTS engines that are declared here.
  const queries = '        <intent>\n'
      '            <action android:name="android.speech.RecognitionService"/>\n'
      '        </intent>\n'
      '        <intent>\n'
      '            <action android:name="android.intent.action.TTS_SERVICE"/>\n'
      '        </intent>';
  if (!s.contains('android.speech.RecognitionService')) {
    if (s.contains('<queries>')) {
      s = s.replaceFirst('<queries>', '<queries>\n$queries');
    } else {
      s = s.replaceFirst('</manifest>', '    <queries>\n$queries\n    </queries>\n</manifest>');
    }
  }

  s = s.replaceFirst(RegExp(r'android:label="[^"]*"'), 'android:label="MailNest"');
  file.writeAsStringSync(s);
  stdout.writeln('Android permissions added.');
}

/// Android 7.0 (API 24) is the minimum needed by the recording and video
/// packages, and covers almost every Android phone still in use.
void _patchAndroidMinSdk() {
  for (final path in ['android/app/build.gradle.kts', 'android/app/build.gradle']) {
    final file = File(path);
    if (!file.existsSync()) continue;
    var s = file.readAsStringSync();
    s = s
        .replaceAll(RegExp(r'minSdk\s*=\s*flutter\.minSdkVersion'), 'minSdk = 24')
        .replaceAll(RegExp(r'minSdkVersion\s+flutter\.minSdkVersion'), 'minSdkVersion 24');
    // Android's release lint step can crash on some plugin sources; it is not needed to build.
    if (!s.contains('checkReleaseBuilds')) {
      final lintBlock = path.endsWith('.kts')
          ? '    lint {\n        checkReleaseBuilds = false\n    }\n'
          : '    lintOptions {\n        checkReleaseBuilds false\n    }\n';
      s = s.replaceFirst(RegExp(r'android\s*\{\n'), 'android {\n$lintBlock');
    }
    file.writeAsStringSync(s);
    stdout.writeln('Android minimum version set to 7.0 (API 24) in $path.');
  }
}

void _patchInfoPlist() {
  final file = File('ios/Runner/Info.plist');
  if (!file.existsSync()) {
    stderr.writeln('Info.plist not found - skipped.');
    return;
  }
  var s = file.readAsStringSync();
  const keys = {
    'NSMicrophoneUsageDescription':
        'MailNest uses the microphone for voice commands, dictation, voice notes and video messages.',
    'NSSpeechRecognitionUsageDescription':
        'MailNest turns your speech into text to write emails and understand voice commands.',
    'NSCameraUsageDescription': 'MailNest uses the camera to record video messages and take photos.',
    'NSPhotoLibraryUsageDescription': 'MailNest lets you attach photos and videos from your library.',
  };
  keys.forEach((key, text) {
    if (s.contains(key)) return;
    final at = s.lastIndexOf('</dict>');
    s = '${s.substring(0, at)}\t<key>$key</key>\n\t<string>$text</string>\n${s.substring(at)}';
  });
  s = s.replaceFirstMapped(
    RegExp(r'(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)'),
    (m) => '${m[1]}MailNest${m[2]}',
  );
  file.writeAsStringSync(s);
  stdout.writeln('iOS permissions added.');
}

void _patchPodfile() {
  // The Podfile only exists after the first iOS build. Run this script again after it.
  final file = File('ios/Podfile');
  if (!file.existsSync()) return;
  final s = file.readAsStringSync();
  final patched = s.replaceFirst(RegExp(r"^#\s*platform :ios, '[\d.]+'", multiLine: true), "platform :ios, '15.0'");
  if (patched != s) {
    file.writeAsStringSync(patched);
    stdout.writeln('iOS minimum version set to 15.0 in Podfile.');
  }
}
