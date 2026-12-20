import 'package:material_ui/material_ui.dart';

import 'home.dart' show AppLogo;
import 'l10n.dart';
import 'settings_page.dart';
import 'store.dart';
import 'theme.dart';
import 'tutorial_page.dart';

/// First-run page: the few choices worth making up front. Everything stays in Settings.
class SetupPage extends StatelessWidget {
  const SetupPage({super.key, required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 32, 16, 32),
              children: [
                const Align(alignment: Alignment.centerLeft, child: AppLogo(size: 48)),
                const SizedBox(height: 20),
                Text(tr('Te damos la bienvenida a Quicktasktic', 'Welcome to Quicktasktic'), style: Theme.of(context).textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(
                  tr(
                    'Elige cómo quieres empezar. Podrás cambiarlo cuando quieras en Configuración.',
                    'Pick how you want to start. You can change it any time in Settings.',
                  ),
                  style: TextStyle(color: context.palette.muted),
                ),
                const SizedBox(height: 8),
                SettingsSection(tr('Apariencia', 'Appearance')),
                SettingsCard(children: [languageTile(store), themeTile(store)]),
                SettingsSection(tr('Tareas', 'Tasks')),
                SettingsCard(children: [openLinksTile(store)]),
                const SizedBox(height: 28),
                FilledButton(onPressed: () => Navigator.pop(context), child: Text(tr('Empezar', 'Get started'))),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const TutorialPage())),
                  child: Text(tr('Ver el tutorial', 'Take the tutorial')),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
