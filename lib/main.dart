import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/database.dart';
import 'data/settings.dart';
import 'screens/count_screen.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final db = await AppDatabase.open();
  runApp(ContadoraApp(db: db, settings: await Settings.load(db)));
}

class ContadoraApp extends StatelessWidget {
  const ContadoraApp({super.key, required this.db, required this.settings});

  final AppDatabase db;
  final Settings settings;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: settings,
    builder: (context, _) => MaterialApp(
      title: 'fajo',
      debugShowCheckedModeBanner: false,
      theme: fajoTheme(Brightness.light),
      darkTheme: fajoTheme(Brightness.dark),
      themeMode: settings.themeMode,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        // "Grande" adds to the system size instead of replacing it.
        final system = media.textScaler.scale(14) / 14;
        return MediaQuery(
          data: settings.largeText
              ? media.copyWith(textScaler: TextScaler.linear(system * 1.3))
              : media,
          child: child!,
        );
      },
      home: CountScreen(db: db, settings: settings),
    ),
  );
}
