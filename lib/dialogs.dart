import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'models.dart';
import 'theme.dart';

Future<bool> confirm(BuildContext context, String title, String body, {String? action}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancelar', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action ?? tr('Eliminar', 'Delete'))),
        ],
      ),
    ) ??
    false;

/// Creates or edits a group. Returns (name, colour key) or null when cancelled.
Future<(String, String)?> editGroup(BuildContext context, {Group? group}) {
  final name = TextEditingController(text: group?.name);
  var color = group?.color ?? 'blue';
  return showDialog<(String, String)>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final p = c.palette;
        void submit() {
          if (name.text.trim().isEmpty) return;
          Navigator.pop(c, (name.text.trim(), color));
        }

        return AlertDialog(
          title: Text(group == null ? tr('Nuevo grupo', 'New group') : tr('Editar grupo', 'Edit group')),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: InputDecoration(labelText: tr('Nombre', 'Name'), hintText: tr('Cumpleaños', 'Birthday')),
                  onSubmitted: (_) => submit(),
                ),
                const SizedBox(height: 20),
                Text(tr('Color', 'Colour'), style: TextStyle(fontSize: 12, color: p.muted)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final MapEntry(:key, :value) in groupColors.entries)
                      IconButton(
                        tooltip: tr(value.$2, value.$3),
                        isSelected: key == color,
                        onPressed: () => setState(() => color = key),
                        style: IconButton.styleFrom(
                          fixedSize: const Size(36, 36),
                          backgroundColor: key == color ? p.raised : null,
                          side: BorderSide(color: key == color ? p.muted : Colors.transparent),
                        ),
                        icon: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(color: value.$1, shape: BoxShape.circle),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(tr('Cancelar', 'Cancel'))),
            FilledButton(onPressed: submit, child: Text(group == null ? tr('Crear', 'Create') : tr('Guardar', 'Save'))),
          ],
        );
      },
    ),
  );
}

/// Full task editor. Edits [task] in place; returns true when saved.
Future<bool> editTask(BuildContext context, Task task, {bool isNew = false}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _TaskEditor(task: task, isNew: isNew),
  );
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
    final picked = await showDatePicker(context: context, initialDate: day ?? now, firstDate: DateTime(now.year - 5), lastDate: DateTime(now.year + 10));
    if (picked != null) setState(() => day = picked);
  }

  @override
  Widget build(BuildContext context) {
    final d = day;
    return AlertDialog(
      title: Text(widget.isNew ? tr('Nueva tarea', 'New task') : tr('Editar tarea', 'Edit task')),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                autofocus: true,
                decoration: InputDecoration(labelText: tr('Título', 'Title')),
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: url,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: tr('Enlace, email o teléfono (opcional)', 'Link, email or phone (optional)'),
                  prefixIcon: const Icon(Icons.link, size: 18),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                minLines: 2,
                maxLines: 10,
                decoration: InputDecoration(labelText: tr('Nota (opcional)', 'Note (optional)'), alignLabelWithHint: true),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDay,
                      icon: const Icon(Icons.event_outlined, size: 18),
                      label: Text(d == null ? tr('Asignar a un día', 'Assign to a day') : dayLabel(d)),
                    ),
                  ),
                  if (d != null)
                    IconButton(tooltip: tr('Quitar día', 'Remove day'), onPressed: () => setState(() => day = null), icon: const Icon(Icons.close)),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(tr('Cancelar', 'Cancel'))),
        FilledButton(onPressed: _save, child: Text(widget.isNew ? tr('Añadir', 'Add') : tr('Guardar', 'Save'))),
      ],
    );
  }
}
