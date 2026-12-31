import 'package:flutter/services.dart';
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
Future<(String, String)?> editGroup(BuildContext context, {Group? group, Group? parent}) {
  final name = TextEditingController(text: group?.name);
  var color = group?.color ?? parent?.color ?? 'blue';
  var missing = false;
  return showDialog<(String, String)>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final p = c.palette;
        void submit() {
          if (name.text.trim().isEmpty) return setState(() => missing = true);
          Navigator.pop(c, (name.text.trim(), color));
        }

        return AlertDialog(
          title: Text(
            group != null
                ? tr('Editar grupo', 'Edit group')
                : parent == null
                ? tr('Nuevo grupo', 'New group')
                : tr('Nuevo subgrupo de «${parent.name}»', 'New subgroup of "${parent.name}"'),
          ),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: tr('Nombre', 'Name'),
                    hintText: tr('Cumpleaños', 'Birthday'),
                    errorText: missing ? tr('Escribe un nombre', 'Enter a name') : null,
                  ),
                  onChanged: (_) => setState(() => missing = false),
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
Future<bool> editTask(BuildContext context, Task task, {required DateTime Function() defaultWake, bool isNew = false}) async {
  final saved = await showDialog<bool>(
    context: context,
    // A stray click outside would throw away a long note; Escape still cancels.
    barrierDismissible: false,
    builder: (c) => CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.pop(c, false)},
      child: _TaskEditor(task: task, isNew: isNew, defaultWake: defaultWake),
    ),
  );
  return saved ?? false;
}

class _TaskEditor extends StatefulWidget {
  const _TaskEditor({required this.task, required this.isNew, required this.defaultWake});
  final Task task;
  final bool isNew;
  final DateTime Function() defaultWake;

  @override
  State<_TaskEditor> createState() => _TaskEditorState();
}

class _TaskEditorState extends State<_TaskEditor> {
  late final title = TextEditingController(text: widget.task.title);
  late final url = TextEditingController(text: widget.task.url);
  late final place = TextEditingController(text: widget.task.place);
  late final note = HighlightingController(text: widget.task.note, linkColor: context.palette.accentFor(LinkKind.web));
  late DateTime? day = widget.task.day;
  late int progress = widget.task.progress;
  late Priority? priority = widget.task.priority;
  late bool optional = widget.task.optional;
  late bool snoozed = widget.task.snoozed;
  late DateTime? wakeAt = widget.task.wakeAt;

  /// Untouched snooze controls are not written back: the task may have woken meanwhile.
  var snoozeEdited = false;

  /// Tried to save with neither a title nor a link.
  var missing = false;

  void _save() {
    final link = normalizeUrl(url.text);
    var t = title.text.trim();
    if (t.isEmpty && link != null) t = prettyUrl(link);
    if (t.isEmpty) return setState(() => missing = true);
    widget.task
      ..title = t
      ..url = link
      ..note = note.text.trim()
      ..place = place.text.trim().isEmpty ? null : place.text.trim()
      ..progress = progress
      ..day = day
      ..priority = priority
      ..optional = optional;
    if (snoozeEdited) {
      widget.task
        ..snoozed = snoozed
        ..wakeAt = snoozed ? wakeAt : null;
    }
    Navigator.pop(context, true);
  }

  Future<void> _pickDay() async {
    final now = DateTime.now();
    final from = day ?? now, first = DateTime(now.year - 5), last = DateTime(now.year + 10);
    final picked = await showDatePicker(
      context: context,
      initialDate: from,
      // The picker rejects a current day outside its range.
      firstDate: from.isBefore(first) ? from : first,
      lastDate: from.isAfter(last) ? from : last,
    );
    if (picked != null) setState(() => day = picked);
  }

  Future<void> _pickWake() async {
    final now = DateTime.now();
    final from = wakeAt ?? widget.defaultWake();
    final last = DateTime(now.year + 10);
    final date = await showDatePicker(
      context: context,
      initialDate: from.isBefore(now) ? now : from,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: from.isAfter(last) ? from : last,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(from));
    if (time != null) _setSnooze(true, DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  void _setSnooze(bool on, DateTime? at) => setState(() {
    snoozeEdited = true;
    snoozed = on;
    wakeAt = at;
  });

  @override
  Widget build(BuildContext context) {
    final d = day;
    final w = wakeAt;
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
                decoration: InputDecoration(
                  labelText: tr('Título', 'Title'),
                  errorText: missing ? tr('Escribe un título o un enlace', 'Enter a title or a link') : null,
                ),
                onChanged: (_) => setState(() => missing = false),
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
                controller: place,
                decoration: InputDecoration(labelText: tr('Lugar (opcional)', 'Location (optional)'), prefixIcon: const Icon(Icons.place_outlined, size: 18)),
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
                  Icon(Icons.flag_outlined, size: 18, color: context.palette.muted),
                  const SizedBox(width: 8),
                  Text(tr('Prioridad', 'Priority')),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                // Tapping the chosen one again removes the priority.
                child: SegmentedButton<Priority>(
                  segments: [for (final v in Priority.values) ButtonSegment(value: v, label: Text(priorityLabel(v), softWrap: false))],
                  selected: {?priority},
                  emptySelectionAllowed: true,
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => priority = s.firstOrNull),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(tr('Opcional', 'Optional')),
                value: optional,
                onChanged: (v) => setState(() => optional = v!),
              ),
              Row(
                children: [
                  Icon(Icons.timelapse, size: 18, color: context.palette.muted),
                  const SizedBox(width: 8),
                  Text(tr('Progreso', 'Progress')),
                  Expanded(
                    child: Slider(
                      value: progress.toDouble(),
                      max: 100,
                      divisions: 20,
                      label: '$progress%',
                      onChanged: (v) => setState(() => progress = v.round()),
                    ),
                  ),
                  SizedBox(
                    width: 40,
                    child: Text(
                      '$progress%',
                      textAlign: TextAlign.end,
                      style: TextStyle(fontFamily: mono, fontSize: 12, color: context.palette.muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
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
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                secondary: const Icon(Icons.snooze),
                title: Text(tr('Posponer', 'Snooze')),
                value: snoozed,
                onChanged: (v) => _setSnooze(v, v ? widget.defaultWake() : null),
              ),
              if (snoozed) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Volver a mostrar automáticamente', 'Show again automatically')),
                  value: w != null,
                  onChanged: (v) => _setSnooze(true, v ? widget.defaultWake() : null),
                ),
                if (w != null)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _pickWake,
                      icon: const Icon(Icons.schedule, size: 18),
                      label: Text('${dayLabel(w)} ${TimeOfDay.fromDateTime(w).format(context)}'),
                    ),
                  ),
              ],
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
