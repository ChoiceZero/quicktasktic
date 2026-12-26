import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'models.dart';
import 'store.dart';

void _snack(BuildContext context, String text) {
  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Asks for a format, then saves everything (or just [only]) to a file the user picks.
Future<void> exportData(BuildContext context, AppStore store, {Group? only}) async {
  final markdown = await showDialog<bool>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(only == null ? tr('Exportar', 'Export') : tr('Exportar «${only.name}»', 'Export "${only.name}"')),
      children: [
        ListTile(
          leading: const Icon(Icons.data_object),
          title: Text(tr('Copia de seguridad (.json)', 'Backup (.json)')),
          subtitle: Text(tr('Se puede volver a importar', 'Can be imported again')),
          onTap: () => Navigator.pop(c, false),
        ),
        ListTile(
          leading: const Icon(Icons.checklist),
          title: Text(tr('Lista de texto (.md)', 'Text checklist (.md)')),
          subtitle: Text(tr('Para leer o pegar en otra app', 'To read or paste into another app')),
          onTap: () => Navigator.pop(c, true),
        ),
      ],
    ),
  );
  if (markdown == null) return;
  final date = DateTime.now().toIso8601String().substring(0, 10);
  final slug = only == null ? 'quicktasktic' : 'quicktasktic-${only.name.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), '-')}';
  try {
    final uri = await FilePicker.saveFile(
      dialogTitle: tr('Guardar', 'Save'),
      fileName: '$slug-$date.${markdown ? 'md' : 'json'}',
      bytes: utf8.encode(markdown ? store.exportMarkdown(only: only) : store.exportJson(only: only)),
      mimeType: markdown ? 'text/markdown' : 'application/json',
    );
    if (uri != null && context.mounted) _snack(context, tr('Archivo guardado', 'File saved'));
  } catch (e) {
    if (context.mounted) _snack(context, tr('No se pudo guardar: $e', 'Could not save: $e'));
  }
}

/// Picks a .json backup and asks whether to add its groups or replace everything.
Future<void> importData(BuildContext context, AppStore store) async {
  try {
    final f = await FilePicker.pickFile(dialogTitle: tr('Importar', 'Import'), type: FileType.custom, allowedExtensions: ['json']);
    if (f == null || !context.mounted) return;
    final json = utf8.decode(await f.readAsBytes());
    if (!context.mounted) return;
    final replace = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tr('Importar copia', 'Import backup')),
        content: Text(
          tr(
            '«Añadir» suma los grupos de la copia a los tuyos. «Reemplazar» borra tus grupos y ajustes y deja solo los de la copia.',
            '"Add" puts the backup\'s groups next to yours. "Replace" deletes your groups and settings and keeps only the backup\'s.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Cancelar', 'Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Reemplazar', 'Replace'))),
          FilledButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Añadir', 'Add'))),
        ],
      ),
    );
    if (replace == null) return;
    store.importJson(json, replace: replace);
    if (context.mounted) _snack(context, tr('Copia importada', 'Backup imported'));
  } catch (e) {
    if (context.mounted) _snack(context, tr('Archivo no válido: $e', 'Invalid file: $e'));
  }
}
