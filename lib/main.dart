import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'home.dart';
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: store,
        builder: (context, _) => MaterialApp(
          title: 'Quicktasktic',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(Brightness.light),
          darkTheme: buildTheme(Brightness.dark),
          themeMode: store.themeMode,
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: HomePage(store: store, version: version),
        ),
      );
}
