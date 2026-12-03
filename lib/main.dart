import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/repository.dart';
import 'data/sqlcipher_repository.dart';
import 'scan/scanner.dart';
import 'state/app_state.dart';
import 'ui/home_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final repo = await SqlCipherRepository.open();
  runApp(BeihilfeLotseApp(repository: repo, scanner: MlKitTextScanner()));
}

class BeihilfeLotseApp extends StatefulWidget {
  const BeihilfeLotseApp({
    super.key,
    required this.repository,
    required this.scanner,
    this.clock,
  });

  final Repository repository;
  final TextScanner scanner;
  final DateTime Function()? clock;

  @override
  State<BeihilfeLotseApp> createState() => _BeihilfeLotseAppState();
}

class _BeihilfeLotseAppState extends State<BeihilfeLotseApp> {
  late final AppState _state = AppState(
    widget.repository,
    scanner: widget.scanner,
    clock: widget.clock,
  )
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
        title: 'Beihilfelotse',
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
