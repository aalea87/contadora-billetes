import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/database.dart';
import 'screens/count_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ContadoraApp(db: await AppDatabase.open()));
}

class ContadoraApp extends StatelessWidget {
  const ContadoraApp({super.key, required this.db});

  final AppDatabase db;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Contadora de billetes',
    theme: ThemeData(colorSchemeSeed: Colors.green),
    locale: const Locale('es'),
    supportedLocales: const [Locale('es')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: CountScreen(db: db),
  );
}
