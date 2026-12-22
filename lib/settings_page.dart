import 'package:material_ui/material_ui.dart';

import 'about_page.dart';
import 'backup.dart';
import 'dialogs.dart';
import 'l10n.dart';
import 'store.dart';
import 'theme.dart';
import 'tutorial_page.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.store, required this.version});
  final AppStore store;
  final String version;

  Future<void> _clear(BuildContext context) async {
    if (!await confirm(
      context,
      tr('Borrar todos los datos', 'Delete all data'),
      tr(
        'Se eliminarán todos los grupos y tareas de este dispositivo. No se puede deshacer.',
        'All groups and tasks on this device will be deleted. This cannot be undone.',
      ),
      action: tr('Borrar todo', 'Delete all'),
    )) {
      return;
    }
    store.clearAll();
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('Datos borrados', 'Data deleted'))));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Configuración', 'Settings'))),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: [
                SettingsSection(tr('Apariencia', 'Appearance')),
                SettingsCard(children: [themeTile(store), languageTile(store)]),
                SettingsSection(tr('Tareas', 'Tasks')),
                SettingsCard(
                  children: [
                    openLinksTile(store),
                    ListTile(
                      leading: const Icon(Icons.snooze),
                      title: Text(tr('Posponer durante', 'Snooze for')),
                      subtitle: Text(tr('Tiempo por defecto al posponer una tarea', 'Default time when snoozing a task')),
                      trailing: DropdownButton<int>(
                        value: store.snoozeHours,
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final n in {1, 3, 0, 72, 168, store.snoozeHours})
                            DropdownMenuItem(
                              value: n,
                              child: Text(switch (n) {
                                0 => tr('Hasta mañana', 'Until tomorrow'),
                                1 => tr('1 hora', '1 hour'),
                                72 => tr('3 días', '3 days'),
                                168 => tr('1 semana', '1 week'),
                                _ => tr('$n horas', '$n hours'),
                              }),
                            ),
                        ],
                        onChanged: (v) {
                          store.snoozeHours = v!;
                          store.changed();
                        },
                      ),
                    ),
                    ListTile(
                      leading: const Icon(Icons.auto_delete_outlined),
                      title: Text(tr('Vaciar la papelera', 'Empty the trash')),
                      subtitle: Text(tr('Pasado este tiempo, las tareas se borran para siempre', 'After this time, tasks are deleted for good')),
                      trailing: DropdownButton<int>(
                        value: store.trashDays,
                        underline: const SizedBox.shrink(),
                        items: [
                          for (final n in {1, 7, 30, 90, 0, store.trashDays})
                            DropdownMenuItem(
                              value: n,
                              child: Text(switch (n) {
                                0 => tr('Nunca', 'Never'),
                                1 => tr('1 día', '1 day'),
                                _ => tr('$n días', '$n days'),
                              }),
                            ),
                        ],
                        onChanged: (v) {
                          store.trashDays = v!;
                          store.changed();
                          store.tick();
                        },
                      ),
                    ),
                    SwitchListTile(
                      secondary: const Icon(Icons.delete_outline),
                      title: Text(tr('Confirmar antes de eliminar', 'Confirm before deleting')),
                      subtitle: Text(tr('Siempre puedes deshacer desde el aviso inferior', 'You can always undo from the notice at the bottom')),
                      value: store.confirmDelete,
                      onChanged: (v) {
                        store.confirmDelete = v;
                        store.changed();
                      },
                    ),
                  ],
                ),
                SettingsSection(tr('Datos', 'Data')),
                SettingsCard(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.lock_outline),
                      title: Text(tr('100% local', '100% local')),
                      subtitle: Text(
                        '${tr('Tus datos solo se guardan en este dispositivo, en:', 'Your data is only stored on this device, at:')}\n${store.file.path}',
                      ),
                      isThreeLine: true,
                    ),
                    ListTile(
                      leading: const Icon(Icons.upload_file_outlined),
                      title: Text(tr('Exportar', 'Export')),
                      subtitle: Text(tr('Copia de seguridad .json o lista de texto .md', '.json backup or .md text checklist')),
                      onTap: () => exportData(context, store),
                    ),
                    ListTile(
                      leading: const Icon(Icons.download_outlined),
                      title: Text(tr('Importar', 'Import')),
                      subtitle: Text(tr('Añade o reemplaza desde una copia .json', 'Add or replace from a .json backup')),
                      onTap: () => importData(context, store),
                    ),
                    ListTile(
                      leading: Icon(Icons.delete_forever_outlined, color: p.negative),
                      title: Text(tr('Borrar todos los datos', 'Delete all data'), style: TextStyle(color: p.negative)),
                      onTap: () => _clear(context),
                    ),
                  ],
                ),
                SettingsSection(tr('Información', 'Information')),
                SettingsCard(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.school_outlined),
                      title: Text(tr('Tutorial', 'Tutorial')),
                      subtitle: Text(tr('Cómo sacarle partido en un minuto', 'Get the most out of it in a minute'), style: TextStyle(color: p.muted)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const TutorialPage())),
                    ),
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: Text(tr('Acerca de Quicktasktic', 'About Quicktasktic')),
                      subtitle: Text(
                        tr('Versión $version · desarrollador, legal y privacidad', 'Version $version · developer, legal and privacy'),
                        style: TextStyle(color: p.muted),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AboutPage(version: version))),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SettingsSection extends StatelessWidget {
  const SettingsSection(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
    child: Text(text, style: TextStyle(fontSize: 12, letterSpacing: 0.2, color: context.palette.muted)),
  );
}

class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: context.palette.card,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: context.palette.hairline),
    ),
    clipBehavior: Clip.antiAlias,
    child: Column(children: children),
  );
}

// Shared with the first-run setup page.

Widget themeTile(AppStore store) => ListTile(
  leading: const Icon(Icons.palette_outlined),
  title: Text(tr('Tema', 'Theme')),
  subtitle: Padding(
    padding: const EdgeInsets.only(top: 8),
    child: SegmentedButton<ThemeMode>(
      segments: [
        ButtonSegment(value: ThemeMode.system, label: Text(tr('Sistema', 'System')), icon: const Icon(Icons.brightness_auto_outlined, size: 18)),
        ButtonSegment(value: ThemeMode.light, label: Text(tr('Claro', 'Light')), icon: const Icon(Icons.light_mode_outlined, size: 18)),
        ButtonSegment(value: ThemeMode.dark, label: Text(tr('Oscuro', 'Dark')), icon: const Icon(Icons.dark_mode_outlined, size: 18)),
      ],
      selected: {store.themeMode},
      onSelectionChanged: (s) {
        store.themeMode = s.first;
        store.changed();
      },
    ),
  ),
);

Widget languageTile(AppStore store) => ListTile(
  leading: const Icon(Icons.translate),
  title: Text(tr('Idioma', 'Language')),
  subtitle: Padding(
    padding: const EdgeInsets.only(top: 8),
    child: SegmentedButton<String>(
      segments: [
        ButtonSegment(value: 'system', label: Text(tr('Sistema', 'System'))),
        for (final MapEntry(:key, :value) in languages.entries) ButtonSegment(value: key, label: Text(value)),
      ],
      selected: {store.language},
      onSelectionChanged: (s) {
        store.language = s.first;
        store.changed();
      },
    ),
  ),
);

Widget openLinksTile(AppStore store) => SwitchListTile(
  secondary: const Icon(Icons.open_in_new),
  title: Text(tr('Abrir enlaces al pulsar la tarjeta', 'Open links when tapping the card')),
  subtitle: Text(tr('Si está desactivado, pulsar copia el enlace', 'When off, tapping copies the link')),
  value: store.openLinksOnTap,
  onChanged: (v) {
    store.openLinksOnTap = v;
    store.changed();
  },
);
