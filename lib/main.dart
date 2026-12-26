import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'home.dart';
import 'l10n.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['Geist', 'Geist Mono'], await rootBundle.loadString('assets/fonts/Geist-OFL.txt'));
  });
  final dir = await getApplicationSupportDirectory();
  final store = AppStore(File('${dir.path}${Platform.pathSeparator}quicktasktic.json'));
  await store.load();
  final info = await PackageInfo.fromPlatform();
  runApp(QuicktaskticApp(store: store, version: info.version));
}

class QuicktaskticApp extends StatelessWidget {
  const QuicktaskticApp({super.key, required this.store, required this.version});
  final AppStore store;
  final String version;

  // Built once: a new ThemeData on every store change would animate and rebuild the whole app.
  static final _light = buildTheme(Brightness.light);
  static final _dark = buildTheme(Brightness.dark);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      lang = resolveLang(store.language);
      return MaterialApp(
        title: 'Quicktasktic',
        debugShowCheckedModeBanner: false,
        theme: _light,
        darkTheme: _dark,
        themeMode: store.themeMode,
        locale: Locale(lang),
        supportedLocales: [for (final l in languages.keys) Locale(l)],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // Rebuilt on language change so every inline tr() string updates.
        home: HomePage(key: ValueKey(lang), store: store, version: version),
      );
    },
  );
}
