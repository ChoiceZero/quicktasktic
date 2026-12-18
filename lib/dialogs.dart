import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'theme.dart';

Future<bool> confirm(BuildContext context, String title, String body, {String action = 'Eliminar'}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

/// Creates or edits a group. Returns (name, icon key) or null when cancelled.
Future<(String, String)?> editGroup(BuildContext context, {Group? group}) {
  final name = TextEditingController(text: group?.name);
  var icon = group?.icon ?? 'folder';
  return showDialog<(String, String)>(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, setState) {
      final p = c.palette;
      void submit() {
        if (name.text.trim().isEmpty) return;
        Navigator.pop(c, (name.text.trim(), icon));
      }

      return AlertDialog(
        title: Text(group == null ? 'Nuevo grupo' : 'Editar grupo'),
        content: SizedBox(
          width: 360,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Nombre', hintText: 'Cumpleaños'),
              onSubmitted: (_) => submit(),
            ),
            const SizedBox(height: 20),
            Text('Icono', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.muted)),
            const SizedBox(height: 8),
            Wrap(spacing: 4, runSpacing: 4, children: [
              for (final MapEntry(:key, :value) in groupIcons.entries)
                IconButton(
                  tooltip: value.$2,
                  isSelected: key == icon,
                  onPressed: () => setState(() => icon = key),
                  style: IconButton.styleFrom(
                    fixedSize: const Size(40, 40),
                    backgroundColor: key == icon ? p.raised : null,
                    foregroundColor: key == icon ? brand : p.secondary,
                    side: key == icon ? BorderSide(color: p.hairline) : null,
                  ),
                  icon: Icon(value.$1, size: 18),
                ),
            ]),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(onPressed: submit, child: Text(group == null ? 'Crear' : 'Guardar')),
        ],
      );
    }),
  );
}

/// Full task editor. Edits [task] in place; returns true when saved.
Future<bool> editTask(BuildContext context, Task task, {bool isNew = false}) async {
  final saved = await showDialog<bool>(context: context, builder: (_) => _TaskEditor(task: task, isNew: isNew));
  return saved ?? false;
}

class _TaskEditor extends StatefulWidget {
  const _TaskEditor({required this.task, required this.isNew});
  final Task task;
  final bool isNew;

  @override
  State<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<_TaskEditor> {
  late final title = TextEditingController(text: widget.task.title);
  late final url = TextEditingController(text: widget.task.url);
  late final note = TextEditingController(text: widget.task.note);
  late DateTime? day = widget.task.day;

  void _save() {
    final link = normalizeUrl(url.text);
    var t = title.text.trim();
    if (t.isEmpty && link != null) t = prettyUrl(link);
    if (t.isEmpty) return;
    widget.task
      ..title = t
      ..url = link
      ..note = note.text.trim()
      ..day = day;
    Navigator.pop(context, true);
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: day ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) setState(() => day = picked);
  }

  @override
  Widget build(BuildContext context) {
    final d = day;
    return AlertDialog(
      title: Text(widget.isNew ? 'Nueva tarea' : 'Editar tarea'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              controller: title,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Título'),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: url,
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'Enlace (opcional)', prefixIcon: Icon(Icons.link, size: 18)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: note,
              minLines: 2,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Nota (opcional)', alignLabelWithHint: true),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDay,
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: Text(d == null ? 'Asignar a un día' : dayLabel(d)),
                ),
              ),
              if (d != null)
                IconButton(tooltip: 'Quitar día', onPressed: () => setState(() => day = null), icon: const Icon(Icons.close)),
            ]),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
        FilledButton(onPressed: _save, child: Text(widget.isNew ? 'Añadir' : 'Guardar')),
      ],
    );
  }
}
