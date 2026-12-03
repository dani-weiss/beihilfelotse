import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/repository.dart';
import 'data/sqlcipher_repository.dart';
import 'state/app_state.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = await SqlCipherRepository.open();
  runApp(BeihilfeKompassApp(repository: repo));
}

class BeihilfeKompassApp extends StatefulWidget {
  const BeihilfeKompassApp({
    super.key,
    required this.repository,
    this.clock,
  });

  final Repository repository;
  final DateTime Function()? clock;

  @override
  State<BeihilfeKompassApp> createState() => _BeihilfeKompassAppState();
}

class _BeihilfeKompassAppState extends State<BeihilfeKompassApp> {
  late final AppState _state = AppState(widget.repository, clock: widget.clock)
    ..load();

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF1F6F8B);
    return AppScope(
      state: _state,
      child: MaterialApp(
        title: 'Beihilfe-Kompass',
        debugShowCheckedModeBanner: false,
        locale: const Locale('de', 'DE'),
        supportedLocales: const [Locale('de', 'DE')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: seed),
          useMaterial3: true,
        ),
        darkTheme: ThemeData(
          colorScheme:
              ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
          useMaterial3: true,
        ),
        home: const HomePage(),
      ),
    );
  }
}
