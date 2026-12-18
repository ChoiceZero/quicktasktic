import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'about_page.dart';
import 'dialogs.dart';
import 'store.dart';
import 'theme.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key, required this.store, required this.version});
  final AppStore store;
  final String version;

  void _snack(BuildContext context, String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _export(BuildContext context) async {
    final date = DateTime.now().toIso8601String().substring(0, 10);
    try {
      final uri = await FilePicker.saveFile(
        dialogTitle: 'Guardar copia',
        fileName: 'quicktasktic-$date.json',
        bytes: utf8.encode(store.exportJson()),
        mimeType: 'application/json',
      );
      if (uri != null && context.mounted) _snack(context, 'Copia guardada');
    } catch (e) {
      if (context.mounted) _snack(context, 'No se pudo guardar: $e');
    }
  }

  Future<void> _import(BuildContext context) async {
    try {
      final f = await FilePicker.pickFile(dialogTitle: 'Importar copia', type: FileType.custom, allowedExtensions: ['json']);
      if (f == null || !context.mounted) return;
      final json = utf8.decode(await f.readAsBytes());
      if (!context.mounted) return;
      if (!await confirm(context, 'Importar copia', 'Se reemplazarán todos tus grupos y tareas por los de la copia.', action: 'Importar')) return;
      store.importJson(json);
      if (context.mounted) _snack(context, 'Copia importada');
    } catch (e) {
      if (context.mounted) _snack(context, 'Archivo no válido: $e');
    }
  }

  Future<void> _clear(BuildContext context) async {
    if (!await confirm(context, 'Borrar todos los datos', 'Se eliminarán todos los grupos y tareas de este dispositivo. No se puede deshacer.', action: 'Borrar todo')) return;
    store.clearAll();
    if (context.mounted) _snack(context, 'Datos borrados');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      appBar: AppBar(title: const Text('Configuración')),
      body: ListenableBuilder(
        listenable: store,
        builder: (context, _) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
              const _Section('Apariencia'),
              _Card(children: [
                ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: const Text('Tema'),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(value: ThemeMode.system, label: Text('Sistema'), icon: Icon(Icons.brightness_auto_outlined, size: 18)),
                        ButtonSegment(value: ThemeMode.light, label: Text('Claro'), icon: Icon(Icons.light_mode_outlined, size: 18)),
                        ButtonSegment(value: ThemeMode.dark, label: Text('Oscuro'), icon: Icon(Icons.dark_mode_outlined, size: 18)),
                      ],
                      selected: {store.themeMode},
                      onSelectionChanged: (s) {
                        store.themeMode = s.first;
                        store.changed();
                      },
                    ),
                  ),
                ),
              ]),
              const _Section('Tareas'),
              _Card(children: [
                SwitchListTile(
                  secondary: const Icon(Icons.open_in_new),
                  title: const Text('Abrir enlaces al pulsar la tarjeta'),
                  subtitle: const Text('Si está desactivado, pulsar abre el editor'),
                  value: store.openLinksOnTap,
                  onChanged: (v) {
                    store.openLinksOnTap = v;
                    store.changed();
                  },
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.delete_outline),
                  title: const Text('Confirmar antes de eliminar'),
                  subtitle: const Text('Siempre puedes deshacer desde el aviso inferior'),
                  value: store.confirmDelete,
                  onChanged: (v) {
                    store.confirmDelete = v;
                    store.changed();
                  },
                ),
              ]),
              const _Section('Datos'),
              _Card(children: [
                ListTile(
                  leading: const Icon(Icons.lock_outline),
                  title: const Text('100% local'),
                  subtitle: Text('Tus datos solo se guardan en este dispositivo, en:\n${store.file.path}'),
                  isThreeLine: true,
                ),
                ListTile(
                  leading: const Icon(Icons.upload_file_outlined),
                  title: const Text('Exportar copia de seguridad'),
                  subtitle: const Text('Guarda un archivo .json con todos tus grupos'),
                  onTap: () => _export(context),
                ),
                ListTile(
                  leading: const Icon(Icons.download_outlined),
                  title: const Text('Importar copia de seguridad'),
                  onTap: () => _import(context),
                ),
                ListTile(
                  leading: Icon(Icons.delete_forever_outlined, color: p.negative),
                  title: Text('Borrar todos los datos', style: TextStyle(color: p.negative)),
                  onTap: () => _clear(context),
                ),
              ]),
              const _Section('Información'),
              _Card(children: [
                ListTile(
                  leading: const Icon(Icons.info_outline),
                  title: const Text('Acerca de Quicktasktic'),
                  subtitle: Text('Versión $version · desarrollador, legal y privacidad', style: TextStyle(color: p.muted)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AboutPage(version: version))),
                ),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
        child: Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: context.palette.secondary)),
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
        color: context.palette.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: context.palette.hairline)),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      );
}
