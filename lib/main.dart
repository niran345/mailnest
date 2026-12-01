import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'app_state.dart';
import 'l10n/strings.dart';
import 'screens/inbox_screen.dart';
import 'screens/setup_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppState.instance.load();
  runApp(const MailNestApp());
}

class MailNestApp extends StatelessWidget {
  const MailNestApp({super.key});

  /// Change this one colour to re-brand the whole app.
  static const Color brand = Color(0xFF3D5AFE);

  ThemeData _theme(Brightness brightness) {
    final base = ThemeData(colorSchemeSeed: brand, useMaterial3: true, brightness: brightness);
    return base.copyWith(
      appBarTheme: base.appBarTheme.copyWith(centerTitle: false),
      cardTheme: base.cardTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      inputDecorationTheme: base.inputDecorationTheme.copyWith(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilds when the language is changed in Settings (including right-to-left for Arabic).
    return ListenableBuilder(
      listenable: AppState.instance,
      builder: (context, _) => MaterialApp(
        title: 'MailNest',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        locale: Locale(S.lang),
        supportedLocales: [for (final code in S.languages) Locale(code)],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: AppState.instance.account == null ? const SetupScreen() : const InboxScreen(),
      ),
    );
  }
}
